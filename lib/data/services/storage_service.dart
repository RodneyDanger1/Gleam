import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'crash_shield_service.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

class StorageService {
  static const MethodChannel _channel =
      MethodChannel('com.prismcascade/storage');

  final Map<String, String> _memoryFallback = {};

  Future<String?> getString(String key) async {
    try {
      final call = _channel.invokeMethod<String>(
        'getString',
        <String, Object>{'key': key},
      );
      final val = _isFlutterTest
          ? await call
          : await call.timeout(const Duration(milliseconds: 600));
      if (val != null) {
        _memoryFallback[key] = val;
      }
      return val ?? _memoryFallback[key];
    } on MissingPluginException {
      return _memoryFallback[key];
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
      return _memoryFallback[key];
    }
  }

  Future<void> setString(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      final call = _channel.invokeMethod<void>(
        'setString',
        <String, Object>{'key': key, 'value': value},
      );
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 600));
      }
    } on MissingPluginException {
      // Memory fallback already updated
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }
}
