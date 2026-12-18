import 'package:hive_flutter/hive_flutter.dart';

import '../../category_model.dart';
import '../category_local_source.dart';

class HiveCategoryLocalSource implements CategoryLocalSource {
  static const String _boxName = 'categories_box';

  Box<Map<dynamic, dynamic>>? _box;

  @override
  String get engineName => 'Hive (NoSQL)';

  Box<Map<dynamic, dynamic>> get _requireBox {
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError('HiveCategoryLocalSource has not been initialized.');
    }
    return box;
  }

  @override
  Future<void> init() async {
    await Hive.initFlutter();
    if (Hive.isBoxOpen(_boxName)) {
      _box = Hive.box<Map<dynamic, dynamic>>(_boxName);
    } else {
      _box = await Hive.openBox<Map<dynamic, dynamic>>(_boxName);
    }
  }

  @override
  Future<List<CategoryModel>> getAllCategories({
    bool includePendingDelete = false,
  }) async {
    final items = _requireBox.values
        .map(CategoryModel.fromLocalMap)
        .where(
          (item) =>
              includePendingDelete ||
              item.syncStatus != SyncStatus.pendingDelete,
        )
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return items;
  }

  @override
  Future<CategoryModel?> getCategoryById(int id) async {
    final raw = _requireBox.get(id.toString());
    if (raw == null) return null;
    return CategoryModel.fromLocalMap(raw);
  }

  @override
  Future<List<CategoryModel>> getPendingCategories() async {
    final items = _requireBox.values
        .map(CategoryModel.fromLocalMap)
        .where((item) => item.isPending)
        .toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return items;
  }

  @override
  Future<void> upsertCategory(CategoryModel category) async {
    await _requireBox.put(category.id.toString(), category.toLocalMap());
  }

  @override
  Future<void> upsertCategories(List<CategoryModel> categories) async {
    if (categories.isEmpty) return;
    final entries = <String, Map<String, dynamic>>{
      for (final category in categories)
        category.id.toString(): category.toLocalMap(),
    };
    await _requireBox.putAll(entries);
  }

  @override
  Future<void> deleteCategoryById(int id) async {
    await _requireBox.delete(id.toString());
  }

  @override
  Future<void> clearAll() async {
    await _requireBox.clear();
  }

  @override
  Future<void> close() async {
    if (_box != null && _box!.isOpen) {
      await _box!.close();
    }
  }
}
