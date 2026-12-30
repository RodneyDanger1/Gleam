import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/game_events.dart';
import 'crash_shield_service.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

class AudioService {
  static const MethodChannel _channel = MethodChannel('com.prismcascade/audio');

  bool sfxEnabled = true;
  bool ambientEnabled = false;
  bool musicEnabled = true;
  bool safeMode = false;
  double sfxVolume = 0.85;
  double musicVolume = 0.75;
  double ambientVolume = 0.70;

  Future<void> playSound(SoundEffectType type, {int cascadeStep = 0}) =>
      playSoundSpatial(type, cascadeStep: cascadeStep);

  /// Plays procedural SFX with optional spatial stereo pan derived from board [col] (0..7).
  Future<void> playSoundSpatial(
    SoundEffectType type, {
    int cascadeStep = 0,
    int? col,
  }) async {
    if (!sfxEnabled || sfxVolume <= 0.01 || safeMode) return;
    if (kIsWeb) return; // Web synthesis overrides in Step 6
    try {
      final args = <String, Object>{
        'type': type.name,
        'cascadeStep': cascadeStep < 0 ? 0 : cascadeStep,
      };
      if (col != null) {
        final safeCol = col.clamp(0, 7);
        args['pan'] = ((safeCol - 3.5) / 3.5) * 0.62;
      }
      final call = _channel.invokeMethod<void>('playSound', args);
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 350));
      }
    } on MissingPluginException {
      // Safe no-op in unit tests / unsupported platforms
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  Future<void> updateConfig({
    required bool sfxEnabled,
    required bool ambientEnabled,
    required bool zenMode,
    required double intensity,
    double? sfxVolume,
    double? ambientVolume,
  }) async {
    this.sfxEnabled = sfxEnabled;
    this.ambientEnabled = ambientEnabled;
    if (sfxVolume != null && sfxVolume.isFinite) {
      this.sfxVolume = sfxVolume.clamp(0.0, 1.0);
    }
    if (ambientVolume != null && ambientVolume.isFinite) {
      this.ambientVolume = ambientVolume.clamp(0.0, 1.0);
    }
    if (kIsWeb || safeMode) return;
    final safeIntensity =
        intensity.isNaN ? 0.0 : intensity.clamp(0.0, 1.0).toDouble();
    try {
      final call = _channel.invokeMethod<void>('setConfig', <String, Object>{
        'sfxEnabled': sfxEnabled,
        'ambientEnabled': ambientEnabled,
        'zenMode': zenMode,
        'intensity': safeIntensity,
        'sfxVolume': this.sfxVolume,
        'ambientVolume': this.ambientVolume,
      });
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 350));
      }
    } on MissingPluginException {
      // Safe no-op in unit tests
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }

  /// Configures mode-adaptive stereo music synthesizer state with optional menu
  /// low-pass ducking & equipped board-theme timbre without breaking legacy mocks.
  Future<void> updateMusicState({
    required bool musicEnabled,
    required String mode,
    double intensity = 0.0,
    int speedMultiplier = 1,
    double threatLevel = 0.0,
    bool? menuDucked,
    String? theme,
    double? musicVolume,
  }) async {
    this.musicEnabled = musicEnabled;
    if (musicVolume != null && musicVolume.isFinite) {
      this.musicVolume = musicVolume.clamp(0.0, 1.0);
    }
    if (kIsWeb || safeMode) return;
    final safeIntensity =
        intensity.isNaN ? 0.0 : intensity.clamp(0.0, 1.0).toDouble();
    final safeThreat =
        threatLevel.isNaN ? 0.0 : threatLevel.clamp(0.0, 1.0).toDouble();
    final safeMult = speedMultiplier < 1
        ? 1
        : (speedMultiplier > 10 ? 10 : speedMultiplier);
    try {
      final args = <String, Object>{
        'musicEnabled': musicEnabled,
        'mode': mode.isEmpty ? 'classic' : mode,
        'intensity': safeIntensity,
        'speedMultiplier': safeMult,
        'threatLevel': safeThreat,
        'menuDucked': ?menuDucked,
        if (theme != null && theme.isNotEmpty) 'theme': theme,
        'musicVolume': this.musicVolume,
      };
      final call = _channel.invokeMethod<void>('setMusicState', args);
      if (_isFlutterTest) {
        await call;
      } else {
        await call.timeout(const Duration(milliseconds: 350));
      }
    } on MissingPluginException {
      // Safe no-op in unit tests
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
  }
}
