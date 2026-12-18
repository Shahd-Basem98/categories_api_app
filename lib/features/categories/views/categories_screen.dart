import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/network_service.dart';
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
        Get.back();
        if (isEdit) {
          await controller.editCategory(category.id, name);
        } else {
          await controller.addCategory(name);
        }
      },
    );
  }

  void _confirmDualDelete(CategoryModel category) {
    Get.dialog(
      AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('خيارات حذف القسم'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'كيف تريد حذف "${category.name}"؟',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.phonelink_erase, color: Colors.orange),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'إزالة من الهاتف فقط',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'يحذف النسخة المحلية فقط دون حذفها من السيرفر.',
                      style: TextStyle(fontSize: 11.5, color: Colors.black54),
                    ),
                  ],
                ),
              ),
              onPressed: () async {
                Get.back();
                await controller.removeCategory(
                  category.id,
                  deleteFromServer: false,
                );
              },
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                alignment: Alignment.centerRight,
              ),
              icon: const Icon(Icons.delete_forever),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'حذف نهائي (الهاتف والسيرفر)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'يحذف من الجهاز والسيرفر (أو عند عودة الاتصال).',
                      style: TextStyle(fontSize: 11.5, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              onPressed: () async {
                Get.back();
                await controller.removeCategory(
                  category.id,
                  deleteFromServer: true,
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: Get.back,
            child: const Text('إلغاء'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final networkService = Get.find<NetworkService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأقسام (Offline-First)'),
        actions: [
          Obx(() {
            if (controller.isSyncing.value) {
              return const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              );
            }
            return IconButton(
              tooltip: 'مزامنة الآن',
              icon: Badge(
                isLabelVisible: controller.pendingCount > 0,
                label: Text('${controller.pendingCount}'),
                child: const Icon(Icons.sync),
              ),
              onPressed: () => controller.syncCategories(),
            );
          }),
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
      body: Column(
        children: [
          _SyncStatsBar(
            controller: controller,
            networkService: networkService,
          ),
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value && controller.categories.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (controller.errorMessage.isNotEmpty &&
                  controller.categories.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 55,
                          color: Colors.red,
                        ),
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
                  onRefresh: () => controller.syncCategories(),
                  child: ListView(
                    children: const [
                      SizedBox(height: 140),
                      Center(
                        child: Column(
                          children: [
                            Icon(
                              Icons.category_outlined,
                              size: 60,
                              color: Colors.grey,
                            ),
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
                onRefresh: () => controller.syncCategories(),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                  itemCount: controller.categories.length,
                  itemBuilder: (context, index) {
                    final item = controller.categories[index];
                    final badgeStyle = _badgeStyleFor(item.syncStatus);

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: badgeStyle.color.withValues(
                            alpha: 0.15,
                          ),
                          foregroundColor: badgeStyle.color,
                          child: item.id < 0
                              ? const Icon(Icons.schedule, size: 20)
                              : Text(
                                  '${item.id}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                        title: Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _StatusBadge(style: badgeStyle),
                            ],
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'تعديل',
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () =>
                                  _showCategoryDialog(category: item),
                            ),
                            IconButton(
                              tooltip: 'حذف',
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _confirmDualDelete(item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  _SyncBadgeStyle _badgeStyleFor(SyncStatus status) {
    switch (status) {
      case SyncStatus.synced:
        return _SyncBadgeStyle(
          label: 'متزامن',
          color: Colors.green.shade700,
          icon: Icons.cloud_done_outlined,
        );
      case SyncStatus.pendingCreate:
        return _SyncBadgeStyle(
          label: 'جديد • بانتظار المزامنة',
          color: Colors.amber.shade800,
          icon: Icons.add_circle_outline,
        );
      case SyncStatus.pendingUpdate:
        return _SyncBadgeStyle(
          label: 'معدّل • بانتظار المزامنة',
          color: Colors.blue.shade700,
          icon: Icons.edit_note,
        );
      case SyncStatus.pendingDelete:
        return _SyncBadgeStyle(
          label: 'بانتظار الحذف',
          color: Colors.red.shade700,
          icon: Icons.delete_sweep_outlined,
        );
    }
  }
}

class _SyncStatsBar extends StatelessWidget {
  final CategoryController controller;
  final NetworkService networkService;

  const _SyncStatsBar({
    required this.controller,
    required this.networkService,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final online = networkService.isOnline.value;
      final lastSynced = controller.lastSyncedAt.value;
      final lastSyncText = lastSynced == null
          ? 'لم تتم المزامنة بعد'
          : 'آخر مزامنة: ${_formatTime(lastSynced)}';

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.45,
              ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.storage_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'المحرك: ${controller.storageEngineName}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Icon(
                  online ? Icons.circle : Icons.circle_outlined,
                  size: 10,
                  color: online ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  online ? networkService.connectionLabel.value : 'أوفلاين',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: online ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _StatChip(
                  label: 'الكل',
                  count: controller.totalCount,
                  color: Colors.deepPurple,
                ),
                _StatChip(
                  label: 'متزامن',
                  count: controller.syncedCount,
                  color: Colors.green.shade700,
                ),
                _StatChip(
                  label: 'إضافة معلّقة',
                  count: controller.pendingCreateCount,
                  color: Colors.amber.shade800,
                ),
                _StatChip(
                  label: 'تعديل معلّق',
                  count: controller.pendingUpdateCount,
                  color: Colors.blue.shade700,
                ),
                if (controller.pendingDeleteCount.value > 0)
                  _StatChip(
                    label: 'حذف معلّق',
                    count: controller.pendingDeleteCount.value,
                    color: Colors.red.shade700,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  lastSyncText,
                  style: const TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
                const Spacer(),
                if (controller.isSyncing.value)
                  const Text(
                    'جاري المزامنة...',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.blue,
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    });
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatChip({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SyncBadgeStyle {
  final String label;
  final Color color;
  final IconData icon;

  const _SyncBadgeStyle({
    required this.label,
    required this.color,
    required this.icon,
  });
}

class _StatusBadge extends StatelessWidget {
  final _SyncBadgeStyle style;

  const _StatusBadge({required this.style});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: style.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: style.color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(style.icon, size: 13, color: style.color),
          const SizedBox(width: 4),
          Text(
            style.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: style.color,
            ),
          ),
        ],
      ),
    );
  }
}
