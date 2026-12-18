import 'package:get/get.dart';
import '../data/category_model.dart';
import '../data/category_repository.dart';

class CategoryController extends GetxController {
  final CategoryRepository _repository;

  CategoryController(this._repository);

  final RxList<CategoryModel> categories = <CategoryModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxString errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchCategories();
  }

  Future<void> fetchCategories() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      final result = await _repository.getCategories();
      categories.assignAll(result);
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> addCategory(String name) async {
    if (name.trim().isEmpty) return false;
    try {
      isSubmitting.value = true;
      await _repository.createCategory(name);
      await fetchCategories();
      Get.snackbar('تمت الإضافة', 'تم إضافة القسم بنجاح',
          snackPosition: SnackPosition.BOTTOM);
      return true;
    } catch (e) {
      Get.snackbar('خطأ', e.toString().replaceFirst('Exception: ', ''),
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> editCategory(int id, String newName) async {
    if (newName.trim().isEmpty) return false;
    try {
      isSubmitting.value = true;
      await _repository.updateCategory(id: id, name: newName);
      await fetchCategories();
      Get.snackbar('تم التعديل', 'تم تعديل اسم القسم بنجاح',
          snackPosition: SnackPosition.BOTTOM);
      return true;
    } catch (e) {
      Get.snackbar('خطأ', e.toString().replaceFirst('Exception: ', ''),
          snackPosition: SnackPosition.BOTTOM);
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> removeCategory(int id) async {
    try {
      isSubmitting.value = true;
      await _repository.deleteCategory(id);
      categories.removeWhere((item) => item.id == id);
      Get.snackbar('تم الحذف', 'تم حذف القسم بنجاح',
          snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('خطأ', e.toString().replaceFirst('Exception: ', ''),
          snackPosition: SnackPosition.BOTTOM);
    } finally {
      isSubmitting.value = false;
    }
  }
}