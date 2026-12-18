import 'package:get/get.dart';

import '../../../core/network/network_service.dart';
import '../data/category_model.dart';
import '../data/category_repository.dart';

class CategoryController extends GetxController {
  final CategoryRepository _repository;
  final NetworkService _network;

  CategoryController(this._repository, this._network);

  final RxList<CategoryModel> categories = <CategoryModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool isSyncing = false.obs;
  final RxString errorMessage = ''.obs;
  final RxInt pendingDeleteCount = 0.obs;
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();

  Worker? _networkWorker;

  String get storageEngineName => _repository.storageEngineName;
  bool get isOnline => _network.isOnline.value;

  int get totalCount => categories.length;
  int get syncedCount =>
      categories.where((c) => c.syncStatus == SyncStatus.synced).length;
  int get pendingCreateCount =>
      categories.where((c) => c.syncStatus == SyncStatus.pendingCreate).length;
  int get pendingUpdateCount =>
      categories.where((c) => c.syncStatus == SyncStatus.pendingUpdate).length;
  int get pendingCount =>
      categories.where((c) => c.isPending).length + pendingDeleteCount.value;

  @override
  void onInit() {
    super.onInit();
    _networkWorker = ever<bool>(_network.isOnline, (online) {
      if (online) {
        syncCategories(silent: true);
      }
    });
    fetchCategories();
  }

  Future<void> _refreshFromLocal() async {
    final localItems = await _repository.getLocalCategories();
    final deletePending = await _repository.getPendingDeleteCount();
    categories.assignAll(localItems);
    pendingDeleteCount.value = deletePending;
  }

  Future<void> fetchCategories() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';
      await _refreshFromLocal();

      if (_network.isOnline.value) {
        await syncCategories(silent: true);
      }
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> syncCategories({bool silent = false}) async {
    if (isSyncing.value) return;

    try {
      isSyncing.value = true;
      final result = await _repository.sync();
      await _refreshFromLocal();

      if (result.skippedOffline) {
        if (!silent) {
          Get.snackbar(
            'غير متصل',
            'لا يوجد اتصال بالسيرفر حالياً، البيانات محفوظة محلياً.',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
        return;
      }

      if (!result.hasErrors) {
        lastSyncedAt.value = DateTime.now();
        if (!silent) {
          Get.snackbar(
            'تمت المزامنة',
            result.pushedCount > 0
                ? 'تم رفع ${result.pushedCount} عملية وتحديث ${result.pulledCount} قسم.'
                : 'تم تحديث البيانات من السيرفر (${result.pulledCount} قسم).',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      } else {
        final summary = result.errors.join('\n');
        Get.snackbar(
          result.rolledBackCount > 0
              ? 'تم التراجع عن تغييرات مرفوضة'
              : 'ملاحظات المزامنة',
          summary,
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 4),
        );
      }
    } finally {
      isSyncing.value = false;
    }
  }

  Future<bool> addCategory(String name) async {
    if (name.trim().isEmpty) return false;
    try {
      isSubmitting.value = true;
      final syncedImmediately = await _repository.createCategory(name);
      await _refreshFromLocal();
      if (syncedImmediately) {
        lastSyncedAt.value = DateTime.now();
      }
      Get.snackbar(
        syncedImmediately ? 'تمت الإضافة' : 'حفظ محلي (Offline)',
        syncedImmediately
            ? 'تمت إضافة القسم ومزامنته مع السيرفر.'
            : 'تم حفظ القسم محلياً وسيتم رفعه عند عودة الاتصال.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } catch (e) {
      await _refreshFromLocal();
      Get.snackbar(
        'تم التراجع (خطأ من السيرفر)',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> editCategory(int id, String newName) async {
    if (newName.trim().isEmpty) return false;
    try {
      isSubmitting.value = true;
      final syncedImmediately =
          await _repository.updateCategory(id: id, name: newName);
      await _refreshFromLocal();
      if (syncedImmediately) {
        lastSyncedAt.value = DateTime.now();
      }
      Get.snackbar(
        syncedImmediately ? 'تم التعديل' : 'تعديل محلي (Offline)',
        syncedImmediately
            ? 'تم تعديل القسم ومزامنته مع السيرفر.'
            : 'تم حفظ التعديل محلياً وسيتم رفعه عند عودة الاتصال.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return true;
    } catch (e) {
      await _refreshFromLocal();
      Get.snackbar(
        'تم التراجع عن التعديل',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> removeCategory(
    int id, {
    required bool deleteFromServer,
  }) async {
    try {
      isSubmitting.value = true;
      final syncedImmediately = await _repository.deleteCategory(
        id,
        deleteFromServer: deleteFromServer,
      );
      await _refreshFromLocal();

      if (!deleteFromServer) {
        Get.snackbar(
          'إزالة محلية',
          'تمت إزالة القسم من الهاتف فقط.',
          snackPosition: SnackPosition.BOTTOM,
        );
      } else if (syncedImmediately) {
        lastSyncedAt.value = DateTime.now();
        Get.snackbar(
          'حذف نهائي',
          'تم حذف القسم من الهاتف والسيرفر.',
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        Get.snackbar(
          'حذف قيد المزامنة',
          'تم إخفاء القسم محلياً وسيتم حذفه من السيرفر عند عودة الاتصال.',
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      await _refreshFromLocal();
      Get.snackbar(
        'تم التراجع عن الحذف',
        e.toString().replaceFirst('Exception: ', ''),
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isSubmitting.value = false;
    }
  }

  @override
  void onClose() {
    _networkWorker?.dispose();
    super.onClose();
  }
}
