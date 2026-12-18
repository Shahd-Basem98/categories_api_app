import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../network/network_service.dart';

class GlobalConnectionBanner extends StatefulWidget {
  final Widget child;

  const GlobalConnectionBanner({
    super.key,
    required this.child,
  });

  @override
  State<GlobalConnectionBanner> createState() => _GlobalConnectionBannerState();
}

class _GlobalConnectionBannerState extends State<GlobalConnectionBanner> {
  NetworkService? _networkService;
  Worker? _onlineWorker;
  Timer? _hideReconnectedTimer;
  bool _wasOffline = false;
  bool _showReconnectedBanner = false;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<NetworkService>()) return;

    final service = Get.find<NetworkService>();
    _networkService = service;
    _wasOffline = !service.isOnline.value;

    _onlineWorker = ever<bool>(service.isOnline, (online) {
      if (!mounted) return;
      if (!online) {
        _hideReconnectedTimer?.cancel();
        setState(() {
          _wasOffline = true;
          _showReconnectedBanner = false;
        });
      } else if (_wasOffline) {
        _hideReconnectedTimer?.cancel();
        setState(() {
          _wasOffline = false;
          _showReconnectedBanner = true;
        });
        _hideReconnectedTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() {
              _showReconnectedBanner = false;
            });
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _onlineWorker?.dispose();
    _hideReconnectedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final networkService = _networkService;
    if (networkService == null) {
      return widget.child;
    }

    return Obx(() {
      final online = networkService.isOnline.value;
      final checking = networkService.isChecking.value;

      final bool visible = !online || _showReconnectedBanner;
      final Color bgColor =
          online ? Colors.green.shade700 : Colors.red.shade700;

      return Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            child: visible
                ? Material(
                    color: bgColor,
                    elevation: 2,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              online ? Icons.wifi : Icons.wifi_off,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                online
                                    ? 'تمت استعادة الاتصال — جاري المزامنة التلقائية...'
                                    : 'لا يوجد اتصال بالسيرفر — وضع عدم الاتصال (Offline)',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!online)
                              checking
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : InkWell(
                                      onTap: networkService.checkConnection,
                                      borderRadius: BorderRadius.circular(12),
                                      child: const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          'فحص',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            decoration:
                                                TextDecoration.underline,
                                            decorationColor: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                          ],
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: visible,
              child: widget.child,
            ),
          ),
        ],
      );
    });
  }
}
