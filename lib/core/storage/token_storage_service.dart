import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

class TokenStorageService extends GetxService {
  final GetStorage _box = GetStorage();

  static const String _accessTokenKey = 'accessToken';
  static const String _refreshTokenKey = 'refreshToken';
  static const String _userEmailKey = 'userEmail';

  Future<TokenStorageService> init() async {
    await GetStorage.init();
    return this;
  }

  Future<void> saveAuthData({
    required String accessToken,
    required String refreshToken,
    required String userEmail,
  }) async {
    await _box.write(_accessTokenKey, accessToken);
    await _box.write(_refreshTokenKey, refreshToken);
    await _box.write(_userEmailKey, userEmail);
  }

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _box.write(_accessTokenKey, accessToken);
    await _box.write(_refreshTokenKey, refreshToken);
  }

  String? get accessToken => _box.read<String>(_accessTokenKey);
  String? get refreshToken => _box.read<String>(_refreshTokenKey);
  String? get userEmail => _box.read<String>(_userEmailKey);

  bool get hasToken {
    final token = accessToken;
    return token != null && token.isNotEmpty;
  }

  Future<void> clearAuthData() async {
    await _box.remove(_accessTokenKey);
    await _box.remove(_refreshTokenKey);
    await _box.remove(_userEmailKey);
  }
}