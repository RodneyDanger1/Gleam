import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'crash_shield_service.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

enum GleamHapticPattern {
  selectTick,
  pawnHop,
  coinTick,
  diceClatter,
  swapSnap,
  invalidBuzz,
  packTear,
  matchPop,
  hammerBuild,
  stageClear,
  megaBoomWave,
}

extension on GleamHapticPattern {
  int get priority => switch (this) {
        GleamHapticPattern.selectTick ||
        GleamHapticPattern.pawnHop ||
        GleamHapticPattern.coinTick ||
        GleamHapticPattern.diceClatter =>
          1,
        GleamHapticPattern.swapSnap ||
        GleamHapticPattern.invalidBuzz ||
        GleamHapticPattern.packTear =>
          2,
        GleamHapticPattern.matchPop || GleamHapticPattern.hammerBuild => 3,
        GleamHapticPattern.stageClear || GleamHapticPattern.megaBoomWave => 4,
      };
}

/// Bridges Dart UI/Game events to native Android `VibrationEffect` envelopes
/// with client-side 55ms Priority Arbiter throttling and safe test-mode fallback.
class HapticService {
  static const MethodChannel _channel =
      MethodChannel('com.prismcascade/haptics');
  static const int _minIntervalMs = 55;

  static HapticService? activeInstance;

  HapticService() {
    activeInstance = this;
  }

  static void playUiSelection() {
    final instance = activeInstance;
    if (instance != null) {
      unawaited(instance.play(GleamHapticPattern.selectTick));
    }
  }

  bool enabled = true;
  int strength = 2; // 0 = Off, 1 = Light, 2 = Crisp
  bool safeMode = false;
  int _lastMs = 0;
  int _lastPriority = 0;

  Future<void> setEnabled(bool value) async {
    enabled = value;
    if (kIsWeb || safeMode) return;
    try {
      final call = _channel.invokeMethod<void>('setEnabled', <String, Object>{
        'enabled': value,
        'strength': strength,
      });
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 250));
      }
    } on MissingPluginException {
      // Safe no-op in unit tests / unsupported platforms
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  Future<void> setStrength(int value) async {
    strength = value.clamp(0, 2);
    enabled = strength > 0;
    if (kIsWeb || safeMode) return;
    try {
      final call = _channel.invokeMethod<void>('setStrength', <String, Object>{
        'strength': strength,
      });
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 250));
      }
    } on MissingPluginException {
      // Safe no-op in unit tests
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  Future<void> play(GleamHapticPattern pattern) async {
    if (!enabled || strength <= 0 || safeMode || kIsWeb) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastMs < _minIntervalMs && pattern.priority <= _lastPriority) {
      return;
    }
    _lastMs = nowMs;
    _lastPriority = pattern.priority;

    try {
      final call = _channel.invokeMethod<void>('playHaptic', <String, Object>{
        'pattern': pattern.name,
      });
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 200));
      }
    } on MissingPluginException {
      // Headless tests & platforms without custom plugin degrade cleanly
      if (!_isFlutterTest && pattern.priority >= 3) {
        try {
          await HapticFeedback.mediumImpact();
        } catch (e, st) {
          CrashShieldService.reportSilentError(e, st);
        }
      }
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }
}
