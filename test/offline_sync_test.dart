import 'dart:convert';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:categories_api_app/core/network/dio_client.dart';
import 'package:categories_api_app/core/network/network_service.dart';
import 'package:categories_api_app/core/storage/token_storage_service.dart';
import 'package:categories_api_app/features/categories/data/category_model.dart';
import 'package:categories_api_app/features/categories/data/category_repository.dart';
import 'package:categories_api_app/features/categories/data/local/category_local_source.dart';

class _InMemoryLocalSource implements CategoryLocalSource {
  final Map<int, CategoryModel> _store = {};

  @override
  String get engineName => 'InMemory (Test)';

  @override
  Future<void> init() async {}

  @override
  Future<void> clearAll() async => _store.clear();

  @override
  Future<void> close() async {}

  @override
  Future<void> deleteCategoryById(int id) async {
    _store.remove(id);
  }

  @override
  Future<List<CategoryModel>> getAllCategories({
    bool includePendingDelete = false,
  }) async {
    return _store.values
        .where(
          (item) =>
              includePendingDelete ||
              item.syncStatus != SyncStatus.pendingDelete,
        )
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  @override
  Future<CategoryModel?> getCategoryById(int id) async => _store[id];

  @override
  Future<List<CategoryModel>> getPendingCategories() async {
    return _store.values.where((item) => item.isPending).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
  }

  @override
  Future<void> upsertCategories(List<CategoryModel> categories) async {
    for (final c in categories) {
      _store[c.id] = c;
    }
  }

  @override
  Future<void> upsertCategory(CategoryModel category) async {
    _store[category.id] = category;
  }
}

class _FakeTokenStorage extends GetxService implements TokenStorageService {
  @override
  String? get accessToken => 'fake-token';

  @override
  Future<void> clearAuthData() async {}

  @override
  bool get hasToken => true;

  @override
  Future<TokenStorageService> init() async => this;

  @override
  String? get refreshToken => '';

  @override
  Future<void> saveAuthData({
    required String accessToken,
    required String refreshToken,
    required String userEmail,
  }) async {}

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}

  @override
  String? get userEmail => 'test@example.com';
}

class _FakeNetworkService extends NetworkService {
  _FakeNetworkService() : super(connectivity: Connectivity());

  @override
  Future<bool> checkConnection() async => isOnline.value;
}

class _MockAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _MockAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

ResponseBody _jsonResponse(Object? body, int statusCode) {
  final bytes = utf8.encode(jsonEncode(body));
  return ResponseBody.fromBytes(
    bytes,
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  group('Offline-First CategoryRepository', () {
    late _InMemoryLocalSource localSource;
    late _FakeNetworkService networkService;
    late DioClient dioClient;
    late CategoryRepository repository;

    setUp(() {
      localSource = _InMemoryLocalSource();
      networkService = _FakeNetworkService();
      dioClient = DioClient().init(_FakeTokenStorage());
      repository = CategoryRepository(dioClient, localSource, networkService);
    });

    test('saves offline mutations locally with pending SyncStatus', () async {
      networkService.isOnline.value = false;

      final synced = await repository.createCategory('Electronics');
      expect(synced, isFalse);

      var items = await repository.getLocalCategories();
      expect(items.length, 1);
      expect(items.first.name, 'Electronics');
      expect(items.first.syncStatus, SyncStatus.pendingCreate);
      expect(items.first.id, lessThan(0));

      // Updating a pendingCreate item keeps it as pendingCreate
      await repository.updateCategory(id: items.first.id, name: 'Tech');
      items = await repository.getLocalCategories();
      expect(items.first.name, 'Tech');
      expect(items.first.syncStatus, SyncStatus.pendingCreate);
    });

    test('two-phase sync pushes pending items then pulls and merges server state',
        () async {
      networkService.isOnline.value = false;

      // Seed one synced item and one pendingCreate item
      await localSource.upsertCategory(
        CategoryModel(
          id: 1,
          name: 'Books',
          syncStatus: SyncStatus.synced,
        ),
      );
      await repository.createCategory('Games');
      await repository.updateCategory(id: 1, name: 'Books & Media');

      final calls = <String>[];
      dioClient.dio.httpClientAdapter = _MockAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.method == 'POST' && options.path == '/api/Categories') {
          return _jsonResponse({'id': 10, 'name': 'Games'}, 201);
        }
        if (options.method == 'PUT' && options.path == '/api/Categories/1') {
          return _jsonResponse({'id': 1, 'name': 'Books & Media'}, 200);
        }
        if (options.method == 'GET' && options.path == '/api/Categories') {
          return _jsonResponse([
            {'id': 1, 'name': 'Books & Media'},
            {'id': 10, 'name': 'Games'},
            {'id': 20, 'name': 'Music'},
          ], 200);
        }
        return _jsonResponse({}, 404);
      });

      networkService.isOnline.value = true;
      final result = await repository.sync();

      expect(result.pushedCount, 2);
      expect(result.pulledCount, 3);
      expect(result.hasErrors, isFalse);
      expect(calls.last, 'GET /api/Categories');

      final all = await repository.getLocalCategories();
      expect(all.map((e) => e.id).toList(), [1, 10, 20]);
      expect(all.every((e) => e.syncStatus == SyncStatus.synced), isTrue);
    });

    test('rolls back create and update on 4xx server errors', () async {
      await localSource.upsertCategory(
        CategoryModel(id: 5, name: 'Original', syncStatus: SyncStatus.synced),
      );

      dioClient.dio.httpClientAdapter = _MockAdapter((options) async {
        return _jsonResponse({'title': 'Validation error'}, 400);
      });

      networkService.isOnline.value = true;

      // 4xx on create removes local pendingCreate
      await expectLater(
        () => repository.createCategory('Invalid'),
        throwsException,
      );
      var items = await repository.getLocalCategories();
      expect(items.length, 1);

      // 4xx on update restores previousName and synced status
      await expectLater(
        () => repository.updateCategory(id: 5, name: 'Bad Name'),
        throwsException,
      );
      items = await repository.getLocalCategories();
      expect(items.first.name, 'Original');
      expect(items.first.syncStatus, SyncStatus.synced);
    });

    test('dual delete supports device-only removal vs server deletion',
        () async {
      await localSource.upsertCategories([
        CategoryModel(id: 1, name: 'KeepOnServer', syncStatus: SyncStatus.synced),
        CategoryModel(id: 2, name: 'DeleteEverywhere', syncStatus: SyncStatus.synced),
      ]);

      networkService.isOnline.value = false;

      // Device-only delete removes locally without marking pendingDelete
      await repository.deleteCategory(1, deleteFromServer: false);
      expect(await localSource.getCategoryById(1), isNull);

      // Permanent delete marks pendingDelete while offline
      await repository.deleteCategory(2, deleteFromServer: true);
      final pending = await localSource.getCategoryById(2);
      expect(pending, isNotNull);
      expect(pending!.syncStatus, SyncStatus.pendingDelete);
      expect(await repository.getPendingDeleteCount(), 1);
      expect((await repository.getLocalCategories()).isEmpty, isTrue);
    });
  });
}
