import '../category_model.dart';

/// Abstract contract for dual local storage engines (Drift / Hive).
abstract class CategoryLocalSource {
  String get engineName;

  Future<void> init();

  Future<List<CategoryModel>> getAllCategories({
    bool includePendingDelete = false,
  });

  Future<CategoryModel?> getCategoryById(int id);

  Future<List<CategoryModel>> getPendingCategories();

  Future<void> upsertCategory(CategoryModel category);

  Future<void> upsertCategories(List<CategoryModel> categories);

  Future<void> deleteCategoryById(int id);

  Future<void> clearAll();

  Future<void> close();
}
