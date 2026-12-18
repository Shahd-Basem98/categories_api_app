import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/storage/token_storage_service.dart';

class AuthGuardMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final storage = Get.find<TokenStorageService>();
    if (!storage.hasToken) {
      return const RouteSettings(name: '/login');
    }
    return null;
  }
}