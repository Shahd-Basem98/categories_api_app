import 'package:dio/dio.dart';
import '../../../core/network/api_error_handler.dart';
import '../../../core/network/dio_client.dart';
import 'category_model.dart';

class CategoryRepository {
  final DioClient _dioClient;

  CategoryRepository(this._dioClient);

  Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await _dioClient.dio.get('/api/Categories');
      final data = response.data;
      if (data is List) {
        return data
            .map((e) => CategoryModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }

  Future<void> createCategory(String name) async {
    try {
      await _dioClient.dio.post(
        '/api/Categories',
        data: {'name': name.trim()},
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }

  Future<void> updateCategory({
    required int id,
    required String name,
  }) async {
    try {
      await _dioClient.dio.put(
        '/api/Categories/$id',
        data: {
          'id': id,
          'name': name.trim(),
        },
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }

  Future<void> deleteCategory(int id) async {
    try {
      await _dioClient.dio.delete('/api/Categories/$id');
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }
}