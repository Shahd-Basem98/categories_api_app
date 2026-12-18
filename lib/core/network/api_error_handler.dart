import 'package:dio/dio.dart';

class ApiErrorHandler {
  static String handle(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return 'انتهت مهلة الاتصال بالسيرفر، حاول مرة أخرى.';
        case DioExceptionType.connectionError:
          return 'لا يوجد اتصال بالإنترنت أو السيرفر لا يستجيب.';
        case DioExceptionType.badResponse:
          return _parseResponseError(error.response);
        case DioExceptionType.cancel:
          return 'تم إلغاء الطلب.';
        default:
          return error.message ?? 'حدث خطأ غير متوقع في الاتصال.';
      }
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  static String _parseResponseError(Response? response) {
    if (response == null) return 'لم يصل رد من السيرفر.';

    final data = response.data;
    if (data is Map<String, dynamic>) {
      // تفكيك أخطاء ProblemDetails (مثل errors أو detail أو title أو message)
      if (data['errors'] is Map) {
        final errorsMap = data['errors'] as Map;
        final messages = <String>[];
        errorsMap.forEach((_, value) {
          if (value is List) {
            messages.addAll(value.map((e) => e.toString()));
          } else {
            messages.add(value.toString());
          }
        });
        if (messages.isNotEmpty) return messages.join('\n');
      }
      if (data['detail'] != null && data['detail'].toString().isNotEmpty) {
        return data['detail'].toString();
      }
      if (data['message'] != null && data['message'].toString().isNotEmpty) {
        return data['message'].toString();
      }
      if (data['title'] != null && data['title'].toString().isNotEmpty) {
        return data['title'].toString();
      }
    } else if (data is String && data.isNotEmpty) {
      return data;
    }

    switch (response.statusCode) {
      case 400:
        return 'بيانات الطلب غير صحيحة (400).';
      case 401:
        return 'غير مصرح لك بالوصول، يرجى تسجيل الدخول (401).';
      case 403:
        return 'ليس لديك صلاحية لتنفيذ هذا الإجراء (403).';
      case 404:
        return 'العنصر المطلوب غير موجود (404).';
      case 500:
        return 'خطأ داخلي في السيرفر (500).';
      default:
        return 'حدث خطأ من السيرفر (كود: ${response.statusCode}).';
    }
  }
}