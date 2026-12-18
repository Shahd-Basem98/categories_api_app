import 'dart:async';

import 'package:dio/dio.dart';

import '../../../core/network/api_error_handler.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/network_service.dart';
import 'category_model.dart';
import 'local/category_local_source.dart';

class SyncResult {
  final int pushedCount;
  final int pulledCount;
  final int rolledBackCount;
  final List<String> errors;
  final bool skippedOffline;

  const SyncResult({
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.rolledBackCount = 0,
    this.errors = const [],
    this.skippedOffline = false,
  });

  bool get hasErrors => errors.isNotEmpty;
}

class CategoryRepository {
  final DioClient _dioClient;
  final CategoryLocalSource _localSource;
  final NetworkService _networkService;

  Completer<SyncResult>? _activeSyncCompleter;
  int _lastTempId = 0;

  CategoryRepository(
    this._dioClient,
    this._localSource,
    this._networkService,
  );

  String get storageEngineName => _localSource.engineName;

  Future<List<CategoryModel>> getLocalCategories({
    bool includePendingDelete = false,
  }) {
    return _localSource.getAllCategories(
      includePendingDelete: includePendingDelete,
    );
  }

  Future<int> getPendingDeleteCount() async {
    final all = await _localSource.getAllCategories(includePendingDelete: true);
    return all.where((e) => e.syncStatus == SyncStatus.pendingDelete).length;
  }

  Future<int> _generateTempId() async {
    var candidate = -DateTime.now().microsecondsSinceEpoch;
    if (candidate >= _lastTempId) {
      candidate = _lastTempId - 1;
    }
    while (await _localSource.getCategoryById(candidate) != null) {
      candidate--;
    }
    _lastTempId = candidate;
    return candidate;
  }

  bool _isClient4xxError(DioException e) {
    final statusCode = e.response?.statusCode;
    return statusCode != null && statusCode >= 400 && statusCode < 500;
  }

  /// Offline-first create: saves locally as [SyncStatus.pendingCreate] first,
  /// then pushes immediately if online. Rolls back on 4xx server errors.
  Future<bool> createCategory(String name) async {
    final trimmed = name.trim();
    final tempId = await _generateTempId();
    final pendingItem = CategoryModel(
      id: tempId,
      name: trimmed,
      syncStatus: SyncStatus.pendingCreate,
      updatedAt: DateTime.now(),
    );

    await _localSource.upsertCategory(pendingItem);

    if (!_networkService.isOnline.value) {
      return false;
    }

    try {
      await _pushCreate(pendingItem);
      // Pull & merge to stay consistent when response lacks full server payload
      await _pullAndMerge();
      return true;
    } on DioException catch (e) {
      if (_isClient4xxError(e)) {
        // Rollback local pendingCreate on 4xx rejection
        await _localSource.deleteCategoryById(tempId);
        throw Exception(ApiErrorHandler.handle(e));
      }
      // Network/5xx failure: keep locally as pendingCreate
      return false;
    }
  }

  /// Offline-first update: saves locally as [SyncStatus.pendingUpdate] (or keeps
  /// [SyncStatus.pendingCreate] for unsynced items), then pushes if online.
  /// Rolls back to previous name on 4xx server errors.
  Future<bool> updateCategory({
    required int id,
    required String name,
  }) async {
    final trimmed = name.trim();
    final existing = await _localSource.getCategoryById(id);
    if (existing == null) {
      throw Exception('القسم غير موجود محلياً.');
    }

    final isLocalOnly = existing.syncStatus == SyncStatus.pendingCreate;
    final originalSyncedName = existing.previousName ?? existing.name;

    final updatedItem = existing.copyWith(
      name: trimmed,
      syncStatus:
          isLocalOnly ? SyncStatus.pendingCreate : SyncStatus.pendingUpdate,
      updatedAt: DateTime.now(),
      previousName: isLocalOnly ? null : originalSyncedName,
    );

    await _localSource.upsertCategory(updatedItem);

    if (!_networkService.isOnline.value) {
      return false;
    }

    try {
      if (isLocalOnly) {
        await _pushCreate(updatedItem);
        await _pullAndMerge();
      } else {
        await _pushUpdate(updatedItem);
      }
      return true;
    } on DioException catch (e) {
      if (_isClient4xxError(e)) {
        await _rollbackUpdate(updatedItem, e.response?.statusCode);
        throw Exception(ApiErrorHandler.handle(e));
      }
      return false;
    }
  }

  /// Dual delete:
  /// - [deleteFromServer] == false: removes only from local storage.
  /// - [deleteFromServer] == true: marks [SyncStatus.pendingDelete] locally,
  ///   then deletes from server if online (rolling back on non-404 4xx errors).
  Future<bool> deleteCategory(
    int id, {
    required bool deleteFromServer,
  }) async {
    final existing = await _localSource.getCategoryById(id);
    if (existing == null) return true;

    if (!deleteFromServer) {
      await _localSource.deleteCategoryById(id);
      return true;
    }

    if (existing.syncStatus == SyncStatus.pendingCreate) {
      await _localSource.deleteCategoryById(id);
      return true;
    }

    final pendingDeleteItem = existing.copyWith(
      syncStatus: SyncStatus.pendingDelete,
      updatedAt: DateTime.now(),
    );
    await _localSource.upsertCategory(pendingDeleteItem);

    if (!_networkService.isOnline.value) {
      return false;
    }

    try {
      await _pushDelete(pendingDeleteItem);
      return true;
    } on DioException catch (e) {
      if (_isClient4xxError(e)) {
        if (e.response?.statusCode == 404) {
          await _localSource.deleteCategoryById(id);
          return true;
        }
        // Rollback deletion
        await _localSource.upsertCategory(
          existing.copyWith(
            syncStatus: SyncStatus.synced,
            updatedAt: DateTime.now(),
          ),
        );
        throw Exception(ApiErrorHandler.handle(e));
      }
      return false;
    }
  }

  /// Two-phase sync:
  /// Phase 1: Push all pending local operations (Create / Update / Delete)
  /// Phase 2: Pull from server and merge without overwriting remaining pending items
  Future<SyncResult> sync() async {
    if (_activeSyncCompleter != null) {
      return _activeSyncCompleter!.future;
    }

    final completer = Completer<SyncResult>();
    _activeSyncCompleter = completer;

    try {
      final online = await _networkService.checkConnection();
      if (!online) {
        const result = SyncResult(skippedOffline: true);
        completer.complete(result);
        return result;
      }

      int pushed = 0;
      int rolledBack = 0;
      final errors = <String>[];

      // Phase 1: Push Pending
      final pendingItems = await _localSource.getPendingCategories();
      for (final item in pendingItems) {
        try {
          switch (item.syncStatus) {
            case SyncStatus.pendingCreate:
              await _pushCreate(item);
              pushed++;
            case SyncStatus.pendingUpdate:
              await _pushUpdate(item);
              pushed++;
            case SyncStatus.pendingDelete:
              await _pushDelete(item);
              pushed++;
            case SyncStatus.synced:
              break;
          }
        } on DioException catch (e) {
          final message = ApiErrorHandler.handle(e);
          errors.add('${item.name}: $message');
          if (_isClient4xxError(e)) {
            rolledBack++;
            await _rollbackItem(item, e.response?.statusCode);
          }
        } catch (e) {
          errors.add('${item.name}: ${e.toString().replaceFirst('Exception: ', '')}');
        }
      }

      // Phase 2: Pull & Merge
      int pulled = 0;
      try {
        pulled = await _pullAndMerge();
      } on DioException catch (e) {
        errors.add(ApiErrorHandler.handle(e));
      } catch (e) {
        errors.add(e.toString().replaceFirst('Exception: ', ''));
      }

      final result = SyncResult(
        pushedCount: pushed,
        pulledCount: pulled,
        rolledBackCount: rolledBack,
        errors: errors,
      );
      completer.complete(result);
      return result;
    } finally {
      _activeSyncCompleter = null;
    }
  }

  Future<void> _pushCreate(CategoryModel item) async {
    final response = await _dioClient.dio.post(
      '/api/Categories',
      data: {'name': item.name.trim()},
    );

    await _localSource.deleteCategoryById(item.id);

    final data = response.data;
    if (data is Map) {
      final created = CategoryModel.fromJson(Map<String, dynamic>.from(data));
      if (created.id > 0) {
        await _localSource.upsertCategory(
          created.copyWith(
            syncStatus: SyncStatus.synced,
            clearPreviousName: true,
          ),
        );
      }
    }
  }

  Future<void> _pushUpdate(CategoryModel item) async {
    await _dioClient.dio.put(
      '/api/Categories/${item.id}',
      data: {
        'id': item.id,
        'name': item.name.trim(),
      },
    );

    await _localSource.upsertCategory(
      item.copyWith(
        syncStatus: SyncStatus.synced,
        updatedAt: DateTime.now(),
        clearPreviousName: true,
      ),
    );
  }

  Future<void> _pushDelete(CategoryModel item) async {
    await _dioClient.dio.delete('/api/Categories/${item.id}');
    await _localSource.deleteCategoryById(item.id);
  }

  Future<void> _rollbackItem(CategoryModel item, int? statusCode) async {
    switch (item.syncStatus) {
      case SyncStatus.pendingCreate:
        await _localSource.deleteCategoryById(item.id);
      case SyncStatus.pendingUpdate:
        await _rollbackUpdate(item, statusCode);
      case SyncStatus.pendingDelete:
        if (statusCode == 404) {
          await _localSource.deleteCategoryById(item.id);
        } else {
          await _localSource.upsertCategory(
            item.copyWith(
              syncStatus: SyncStatus.synced,
              updatedAt: DateTime.now(),
            ),
          );
        }
      case SyncStatus.synced:
        break;
    }
  }

  Future<void> _rollbackUpdate(CategoryModel item, int? statusCode) async {
    if (statusCode == 404) {
      await _localSource.deleteCategoryById(item.id);
      return;
    }

    await _localSource.upsertCategory(
      item.copyWith(
        name: item.previousName ?? item.name,
        syncStatus: SyncStatus.synced,
        updatedAt: DateTime.now(),
        clearPreviousName: true,
      ),
    );
  }

  Future<int> _pullAndMerge() async {
    final response = await _dioClient.dio.get('/api/Categories');
    final data = response.data;
    if (data is! List) return 0;

    final serverCategories = data
        .map(
          (e) => CategoryModel.fromJson(Map<String, dynamic>.from(e as Map))
              .copyWith(
            syncStatus: SyncStatus.synced,
            clearPreviousName: true,
          ),
        )
        .toList();

    final localCategories = await _localSource.getAllCategories(
      includePendingDelete: true,
    );
    final localById = <int, CategoryModel>{
      for (final item in localCategories) item.id: item,
    };
    final serverIds = serverCategories.map((e) => e.id).toSet();

    final toUpsert = <CategoryModel>[];
    for (final serverItem in serverCategories) {
      final existing = localById[serverItem.id];
      if (existing != null && existing.isPending) {
        // Keep local pending mutation untouched until pushed
        continue;
      }
      toUpsert.add(serverItem);
    }

    await _localSource.upsertCategories(toUpsert);

    for (final localItem in localCategories) {
      if (!localItem.isPending && !serverIds.contains(localItem.id)) {
        await _localSource.deleteCategoryById(localItem.id);
      }
    }

    return serverCategories.length;
  }
}
