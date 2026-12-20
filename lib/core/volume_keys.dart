import 'dart:async';

import 'package:flutter/services.dart';

/// Bridges the Android volume-key listener implemented in MainActivity.
///
/// Android allows an app in the foreground (or running a foreground service) to
/// observe hardware volume keys. Browsers and iOS cannot, so the service simply
/// stays idle there and the on-screen SOS button remains available.
class VolumeKeyService {
  VolumeKeyService._();

  static const _channel = MethodChannel('gh.boame/volume_keys');
  static final StreamController<String> _events =
      StreamController<String>.broadcast();
  static final StreamController<String> _backgroundSos =
      StreamController<String>.broadcast();
  static bool _listening = false;

  static Stream<String> get events => _events.stream;
  static Stream<String> get backgroundSosEvents => _backgroundSos.stream;

  static Future<bool> start() async {
    if (_listening) return true;
    try {
      final available =
          await _channel.invokeMethod<bool>('startListening') ?? false;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'volumeKey') {
          final direction = call.arguments?.toString();
          if (direction == 'up' || direction == 'down') {
            _events.add(direction!);
          }
        } else if (call.method == 'backgroundSos') {
          final category = call.arguments?.toString();
          if (category != null && category.isNotEmpty) {
            _backgroundSos.add(category);
          }
        }
        return null;
      });
      if (!available) {
        // Accessibility-based background detection can still be available even
        // when the foreground listener is not.
      }
      _listening = true;
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  static Future<void> stop() async {
    if (!_listening) return;
    try {
      await _channel.invokeMethod<void>('stopListening');
    } catch (_) {}
    _listening = false;
  }

  static Future<String?> getPendingSosCategory() async {
    try {
      return await _channel.invokeMethod<String>('getPendingSosCategory');
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearPendingSosCategory() async {
    try {
      await _channel.invokeMethod<void>('clearPendingSosCategory');
    } catch (_) {}
  }

  static Future<void> setPatterns(Map<String, List<String>> patterns) async {
    try {
      await _channel.invokeMethod<void>('setPatterns', patterns);
    } catch (_) {}
  }

  static Future<bool> isAccessibilityServiceEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityServiceEnabled') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } catch (_) {}
  }
}
