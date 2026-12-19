import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';

class SirenServicePlatform {
  static const MethodChannel _channel = MethodChannel('com.fueltracks.app/siren');

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;
  Timer? _vibrateTimer;

  void startSiren({String? title, String? message}) {
    if (_isPlaying) return;
    _isPlaying = true;
    if (Platform.isAndroid) {
      _channel.invokeMethod<void>('startSiren').catchError((_) {});
    }
    HapticFeedback.heavyImpact();
    _vibrateTimer?.cancel();
    _vibrateTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!_isPlaying) return;
      HapticFeedback.heavyImpact();
    });
  }

  void stopSiren() {
    _isPlaying = false;
    _vibrateTimer?.cancel();
    _vibrateTimer = null;
    if (Platform.isAndroid) {
      _channel.invokeMethod<void>('stopSiren').catchError((_) {});
    }
  }
}

SirenServicePlatform createSirenService() => SirenServicePlatform();

