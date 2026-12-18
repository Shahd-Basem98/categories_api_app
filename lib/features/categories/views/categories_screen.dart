import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../auth/controllers/auth_controller.dart';
import '../controllers/category_controller.dart';
import '../data/category_model.dart';

class CategoriesScreen extends GetView<CategoryController> {
  const CategoriesScreen({super.key});

  void _showCategoryDialog({CategoryModel? category}) {
    final textController = TextEditingController(text: category?.name ?? '');
    final isEdit = category != null;

    Get.defaultDialog(
      title: isEdit ? 'تعديل القسم' : 'إضافة قسم جديد',
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: TextField(
          controller: textController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'اسم القسم',
            border: OutlineInputBorder(),
          ),
        ),
      ),
      textCancel: 'إلغاء',
      textConfirm: isEdit ? 'حفظ' : 'إضافة',
      confirmTextColor: Colors.white,
      onConfirm: () async {
        final name = textController.text.trim();
        if (name.isEmpty) return;
        final success = isEdit
            ? await controller.editCategory(category.id, name)
            : await controller.addCategory(name);
        if (success) Get.back();
      },
    );
  }

  void _confirmDelete(CategoryModel category) {
    Get.defaultDialog(
      title: 'حذف القسم',
      middleText: 'هل أنت متأكد من حذف "${category.name}"؟',
      textCancel: 'إلغاء',
      textConfirm: 'حذف',
      buttonColor: Colors.red,
      confirmTextColor: Colors.white,
      onConfirm: () async {
        Get.back();
        await controller.removeCategory(category.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأقسام'),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout),
            onPressed: authController.logout,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCategoryDialog(),
        child: const Icon(Icons.add),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.errorMessage.isNotEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, size: 55, color: Colors.red),
                  const SizedBox(height: 12),
                  Text(
                    controller.errorMessage.value,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: controller.fetchCategories,
                    icon: const Icon(Icons.refresh),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              ),
            ),
          );
        }

        if (controller.categories.isEmpty) {
          return RefreshIndicator(
            onRefresh: controller.fetchCategories,
            child: ListView(
              children: const [
                SizedBox(height: 180),
                Center(
                  child: Column(
                    children: [
                      Icon(Icons.category_outlined,
                          size: 60, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('لا توجد أقسام حالياً. اضغط على + للإضافة.'),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: controller.fetchCategories,
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: controller.categories.length,
            itemBuilder: (context, index) {
              final item = controller.categories[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text('${item.id}'),
                  ),
                  title: Text(item.name),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showCategoryDialog(category: item),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _confirmDelete(item),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      }),
    );
  }
}