import '../../category_model.dart';
import '../category_local_source.dart';
import 'app_database.dart';

class DriftCategoryLocalSource implements CategoryLocalSource {
  final AppDatabase _db;

  DriftCategoryLocalSource(this._db);

  @override
  String get engineName => 'Drift (SQLite)';

  @override
  Future<void> init() async {
    await _db.ensureInitialized();
  }

  @override
  Future<List<CategoryModel>> getAllCategories({
    bool includePendingDelete = false,
  }) {
    return _db.fetchCategories(includePendingDelete: includePendingDelete);
  }

  @override
  Future<CategoryModel?> getCategoryById(int id) {
    return _db.fetchCategoryById(id);
  }

  @override
  Future<List<CategoryModel>> getPendingCategories() {
    return _db.fetchPendingCategories();
  }

  @override
  Future<void> upsertCategory(CategoryModel category) {
    return _db.upsertCategoryRow(category);
  }

  @override
  Future<void> upsertCategories(List<CategoryModel> categories) {
    return _db.upsertCategoryRows(categories);
  }

  @override
  Future<void> deleteCategoryById(int id) {
    return _db.deleteCategoryRow(id);
  }

  @override
  Future<void> clearAll() {
    return _db.clearCategoriesTable();
  }

  @override
  Future<void> close() {
    return _db.close();
  }
}
