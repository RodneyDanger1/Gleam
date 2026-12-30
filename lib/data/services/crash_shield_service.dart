import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridges Dart error capture and Android's native CrashShield & Safe Mode.
class CrashShieldService {
  static const MethodChannel _channel = MethodChannel('com.prismcascade/shield');
  static const int _maxDartLogs = 6;

  static CrashShieldService? activeInstance;

  CrashShieldService() {
    activeInstance = this;
  }

  static void reportSilentError(Object error, [StackTrace? stack]) {
    if (error is MissingPluginException) return;
    activeInstance?.recordDartError(error, stack);
  }

  bool safeMode = false;
  String? lastNativeCrashReport;
  final List<String> _recentDartErrors = [];

  bool get _supportsChannel =>
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  List<String> get recentDartErrors => List.unmodifiable(_recentDartErrors);

  void recordDartError(Object error, StackTrace? stack) {
    final entry = '[${DateTime.now().toIso8601String()}] $error\n'
        '${(stack?.toString() ?? '').split('\n').take(8).join('\n')}';
    _recentDartErrors.add(entry.trim());
    if (_recentDartErrors.length > _maxDartLogs) {
      _recentDartErrors.removeAt(0);
    }
  }

  Future<void> initialize() async {
    if (!_supportsChannel) return;
    try {
      final results = await Future.wait([
        _channel
            .invokeMethod<bool>('isSafeMode')
            .timeout(const Duration(milliseconds: 500), onTimeout: () => false),
        _channel
            .invokeMethod<String?>('getLastCrashReport')
            .timeout(const Duration(milliseconds: 500), onTimeout: () => null),
      ]);
      safeMode = (results[0] as bool?) ?? false;
      final report = results[1] as String?;
      if (report != null && report.trim().isNotEmpty) {
        lastNativeCrashReport = report;
      }
    } on MissingPluginException {
      // Headless tests / non-Android hosts
    } catch (e, st) {
      recordDartError(e, st);
    }
  }

  Future<void> markFirstFrameRendered() async {
    if (!_supportsChannel) return;
    try {
      await _channel
          .invokeMethod<bool>('markFirstFrameRendered')
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  Future<void> setSafeMode(bool enabled) async {
    safeMode = enabled;
    if (!_supportsChannel) return;
    try {
      await _channel.invokeMethod<bool>(
        'setSafeMode',
        <String, Object>{'enabled': enabled},
      ).timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    if (!_supportsChannel) return;
    try {
      await const MethodChannel('com.prismcascade/haptics')
          .invokeMethod<bool>(
            'setKeepScreenOn',
            <String, Object>{'enabled': enabled},
          )
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }

  Future<void> clearDiagnostics() async {
    lastNativeCrashReport = null;
    _recentDartErrors.clear();
    if (!_supportsChannel) return;
    try {
      await _channel
          .invokeMethod<bool>('clearLastCrashReport')
          .timeout(const Duration(milliseconds: 500));
    } catch (_) {}
  }
}
