import 'package:dio/dio.dart';
import '../../../core/network/api_error_handler.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/token_storage_service.dart';

class AuthRepository {
  final DioClient _dioClient;
  final TokenStorageService _storage;

  AuthRepository(this._dioClient, this._storage);

  Future<void> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _dioClient.dio.post(
        '/api/Auth/login',
        data: {
          'email': email.trim(),
          'password': password,
        },
      );

      final data = response.data;
      final accessToken = (data['accessToken'] ?? data['token'] ?? '').toString();
      final refreshToken = (data['refreshToken'] ?? '').toString();

      if (accessToken.isEmpty) {
        throw Exception('لم يُرجع السيرفر رمز الدخول (Token).');
      }

      await _storage.saveAuthData(
        accessToken: accessToken,
        refreshToken: refreshToken,
        userEmail: email.trim(),
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }

  Future<void> register({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      await _dioClient.dio.post(
        '/api/Auth/register',
        data: {
          'email': email.trim(),
          'password': password,
          if (fullName != null && fullName.trim().isNotEmpty)
            'fullName': fullName.trim(),
        },
      );
    } on DioException catch (e) {
      throw Exception(ApiErrorHandler.handle(e));
    }
  }

  Future<void> logout() async {
    await _storage.clearAuthData();
  }
}