import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../category_model.dart';

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'categories_app.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

class AppDatabase extends GeneratedDatabase {
  AppDatabase() : super(_openConnection());

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await customStatement('''
            CREATE TABLE IF NOT EXISTS categories (
              id INTEGER PRIMARY KEY,
              name TEXT NOT NULL,
              sync_status TEXT NOT NULL DEFAULT 'synced',
              updated_at TEXT NOT NULL,
              previous_name TEXT
            )
          ''');
        },
      );

  Future<void> ensureInitialized() async {
    await customSelect('SELECT 1').get();
  }

  CategoryModel _mapRow(QueryRow row) {
    return CategoryModel(
      id: row.read<int>('id'),
      name: row.read<String>('name'),
      syncStatus: SyncStatus.fromString(row.read<String>('sync_status')),
      updatedAt: DateTime.tryParse(row.read<String>('updated_at')) ??
          DateTime.now(),
      previousName: row.readNullable<String>('previous_name'),
    );
  }

  Future<List<CategoryModel>> fetchCategories({
    bool includePendingDelete = false,
  }) async {
    final query = includePendingDelete
        ? 'SELECT id, name, sync_status, updated_at, previous_name FROM categories ORDER BY id ASC'
        : "SELECT id, name, sync_status, updated_at, previous_name FROM categories WHERE sync_status != 'pendingDelete' ORDER BY id ASC";
    final rows = await customSelect(query).get();
    return rows.map(_mapRow).toList();
  }

  Future<CategoryModel?> fetchCategoryById(int id) async {
    final rows = await customSelect(
      'SELECT id, name, sync_status, updated_at, previous_name FROM categories WHERE id = ? LIMIT 1',
      variables: [Variable.withInt(id)],
    ).get();
    if (rows.isEmpty) return null;
    return _mapRow(rows.first);
  }

  Future<List<CategoryModel>> fetchPendingCategories() async {
    final rows = await customSelect(
      "SELECT id, name, sync_status, updated_at, previous_name FROM categories WHERE sync_status != 'synced' ORDER BY updated_at ASC",
    ).get();
    return rows.map(_mapRow).toList();
  }

  Future<void> upsertCategoryRow(CategoryModel category) async {
    await customStatement(
      '''
      INSERT OR REPLACE INTO categories (
        id, name, sync_status, updated_at, previous_name
      ) VALUES (?, ?, ?, ?, ?)
      ''',
      [
        category.id,
        category.name,
        category.syncStatus.name,
        category.updatedAt.toIso8601String(),
        category.previousName,
      ],
    );
  }

  Future<void> upsertCategoryRows(List<CategoryModel> categories) async {
    if (categories.isEmpty) return;
    await transaction(() async {
      for (final category in categories) {
        await upsertCategoryRow(category);
      }
    });
  }

  Future<void> deleteCategoryRow(int id) async {
    await customStatement(
      'DELETE FROM categories WHERE id = ?',
      [id],
    );
  }

  Future<void> clearCategoriesTable() async {
    await customStatement('DELETE FROM categories');
  }
}
