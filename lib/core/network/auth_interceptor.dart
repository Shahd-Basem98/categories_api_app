import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../storage/token_storage_service.dart';

class AuthInterceptor extends Interceptor {
  final TokenStorageService _storage;

  AuthInterceptor(this._storage);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = _storage.accessToken;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    super.onRequest(options, handler);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      // تجنب إعادة التوجيه المتكرر إذا كان الخطأ أصلاً من شاشة الدخول
      final path = err.requestOptions.path.toLowerCase();
      if (!path.contains('/login') && !path.contains('/register')) {
        await _storage.clearAuthData();
        if (Get.currentRoute != '/login') {
          Get.offAllNamed('/login');
          Get.snackbar(
            'انتهت الجلسة',
            'يرجى تسجيل الدخول مرة أخرى للمتابعة.',
            snackPosition: SnackPosition.BOTTOM,
          );
        }
      }
    }
    super.onError(err, handler);
  }
}