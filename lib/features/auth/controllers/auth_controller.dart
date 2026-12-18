import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/storage/token_storage_service.dart';
import '../data/auth_repository.dart';

class AuthController extends GetxController {
  final AuthRepository _authRepository;
  final TokenStorageService _storage;

  AuthController(this._authRepository, this._storage);

  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool obscurePassword = true.obs;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final fullNameController = TextEditingController();

  String get userEmail => _storage.userEmail ?? '';

  void togglePasswordVisibility() {
    obscurePassword.value = !obscurePassword.value;
  }

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      errorMessage.value = 'يرجى إدخال البريد الإلكتروني وكلمة المرور.';
      return;
    }

    try {
      isLoading.value = true;
      errorMessage.value = '';
      await _authRepository.login(email: email, password: password);
      Get.offAllNamed('/categories');
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> register() async {
    final email = emailController.text.trim();
    final password = passwordController.text;
    final fullName = fullNameController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      errorMessage.value = 'يرجى إدخال البريد الإلكتروني وكلمة المرور.';
      return;
    }

    try {
      isLoading.value = true;
      errorMessage.value = '';
      await _authRepository.register(
        email: email,
        password: password,
        fullName: fullName,
      );
      Get.snackbar(
        'تم إنشاء الحساب',
        'يمكنك الآن تسجيل الدخول بحسابك الجديد.',
        snackPosition: SnackPosition.BOTTOM,
      );
      Get.offNamed('/login');
    } catch (e) {
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    await _authRepository.logout();
    Get.offAllNamed('/login');
  }

  @override
  void onClose() {
    emailController.dispose();
    passwordController.dispose();
    fullNameController.dispose();
    super.onClose();
  }
}