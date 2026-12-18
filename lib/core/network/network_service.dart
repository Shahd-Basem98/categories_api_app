import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';

import 'dio_client.dart';

class NetworkService extends GetxService {
  final Connectivity _connectivity;
  final Dio _probeDio;

  NetworkService({
    Connectivity? connectivity,
    Dio? probeDio,
    String serverUrl = DioClient.baseUrl,
  })  : _connectivity = connectivity ?? Connectivity(),
        _probeDio = probeDio ??
            Dio(
              BaseOptions(
                baseUrl: serverUrl,
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 5),
                sendTimeout: const Duration(seconds: 5),
                followRedirects: true,
                validateStatus: (status) => status != null && status < 500,
              ),
            );

  final RxBool isOnline = true.obs;
  final RxBool isChecking = false.obs;
  final RxString connectionLabel = 'جاري الفحص...'.obs;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _offlineRetryTimer;

  Future<NetworkService> init() async {
    final initialResults = await _connectivity.checkConnectivity();
    _updateConnectionLabel(initialResults);

    if (_hasNoInterface(initialResults)) {
      isOnline.value = false;
      _startOfflineRetryTimer();
    } else {
      unawaited(checkConnection());
    }

    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (results) async {
        _updateConnectionLabel(results);
        if (_hasNoInterface(results)) {
          _setOnlineState(false);
        } else {
          await checkConnection();
        }
      },
    );

    return this;
  }

  bool _hasNoInterface(List<ConnectivityResult> results) {
    return results.isEmpty ||
        results.every((result) => result == ConnectivityResult.none);
  }

  void _updateConnectionLabel(List<ConnectivityResult> results) {
    if (_hasNoInterface(results)) {
      connectionLabel.value = 'غير متصل';
    } else if (results.contains(ConnectivityResult.wifi)) {
      connectionLabel.value = 'Wi-Fi';
    } else if (results.contains(ConnectivityResult.mobile)) {
      connectionLabel.value = 'بيانات الجوال';
    } else if (results.contains(ConnectivityResult.ethernet)) {
      connectionLabel.value = 'Ethernet';
    } else {
      connectionLabel.value = 'متصل بالشبكة';
    }
  }

  /// Performs connectivity check + real HTTP HEAD request to the server.
  Future<bool> checkConnection() async {
    if (isChecking.value) return isOnline.value;
    isChecking.value = true;

    try {
      final results = await _connectivity.checkConnectivity();
      _updateConnectionLabel(results);

      if (_hasNoInterface(results)) {
        _setOnlineState(false);
        return false;
      }

      // Real HTTP HEAD check against the API server
      await _probeDio.head<void>('/');
      _setOnlineState(true);
      return true;
    } on DioException {
      _setOnlineState(false);
      return false;
    } catch (_) {
      _setOnlineState(false);
      return false;
    } finally {
      isChecking.value = false;
    }
  }

  void _setOnlineState(bool online) {
    if (isOnline.value != online) {
      isOnline.value = online;
    }
    if (online) {
      _stopOfflineRetryTimer();
    } else {
      _startOfflineRetryTimer();
    }
  }

  void _startOfflineRetryTimer() {
    if (_offlineRetryTimer != null && _offlineRetryTimer!.isActive) return;
    _offlineRetryTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => checkConnection(),
    );
  }

  void _stopOfflineRetryTimer() {
    _offlineRetryTimer?.cancel();
    _offlineRetryTimer = null;
  }

  @override
  void onClose() {
    _connectivitySubscription?.cancel();
    _stopOfflineRetryTimer();
    _probeDio.close();
    super.onClose();
  }
}
