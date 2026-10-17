import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:app/services/log_service.dart';
import 'package:app/services/sound_service.dart';

class ShakeDetector {
  final VoidCallback onShake;
  final double shakeThreshold;
  final Duration cooldown;
  final Stream<UserAccelerometerEvent>? _customStream;
  final LogService _logService;

  StreamSubscription<UserAccelerometerEvent>? _subscription;
  DateTime _lastShakeTime = DateTime.fromMillisecondsSinceEpoch(0);
  bool _isListening = false;

  ShakeDetector({
    required this.onShake,
    this.shakeThreshold = 30.0,
    this.cooldown = const Duration(milliseconds: 1500),
    Stream<UserAccelerometerEvent>? stream,
    LogService? logService,
  })  : _customStream = stream,
        _logService = logService ?? LogService.instance;

  bool get isListening => _isListening;

  void startListening() {
    if (_isListening) return;
    if (_customStream == null &&
        (kIsWeb ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux)) {
      _logService.info('SENSOR', 'Shake sensor not supported on current platform.');
      return;
    }
    _isListening = true;

    try {
      final stream = _customStream ?? userAccelerometerEventStream();
      _subscription = stream.listen(
        _onAccelerometerEvent,
        onError: (err) {
          _logService.warn('SENSOR', 'Accelerometer stream error: $err');
        },
        cancelOnError: false,
      );
      _logService.info('SENSOR', 'Shake detection sensor listener started.');
    } catch (e) {
      _logService.warn('SENSOR', 'Failed to initialize shake sensor: $e');
    }
  }

  void _onAccelerometerEvent(UserAccelerometerEvent event) {
    if (!_logService.isShakeToReportEnabled) return;

    final double magnitude = sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
    if (magnitude >= shakeThreshold) {
      final now = DateTime.now();
      if (now.difference(_lastShakeTime) >= cooldown) {
        _lastShakeTime = now;
        _logService.info('SENSOR', 'Shake gesture detected with magnitude ${magnitude.toStringAsFixed(1)}.');
        SoundService.instance.playRattle();
        onShake();
      }
    }
  }

  void simulateShake() {
    if (!_logService.isShakeToReportEnabled) return;
    final now = DateTime.now();
    if (now.difference(_lastShakeTime) >= cooldown) {
      _lastShakeTime = now;
      _logService.info('SENSOR', 'Simulated shake gesture triggered.');
      SoundService.instance.playRattle();
      onShake();
    }
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    _isListening = false;
    _logService.info('SENSOR', 'Shake detection sensor listener stopped.');
  }
}

