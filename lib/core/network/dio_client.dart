import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../storage/token_storage_service.dart';
import 'auth_interceptor.dart';

class DioClient extends GetxService {
  late final Dio dio;

  // يمكنكِ استخدام رابطكِ https://storapi-shahd.runasp.net أو رابط الدكتور http://testapi13.runasp.net
  static const String baseUrl = 'http://testapi13.runasp.net';

  DioClient init(TokenStorageService storage) {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 20),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.addAll([
      AuthInterceptor(storage),
      LogInterceptor(
        request: true,
        requestHeader: true,
        requestBody: true,
        responseHeader: false,
        responseBody: true,
        error: true,
      ),
    ]);

    return this;
  }
}