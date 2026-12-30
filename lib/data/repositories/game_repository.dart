import 'dart:convert';

import '../../domain/models/game_mode.dart';
import '../services/crash_shield_service.dart';
import '../services/storage_service.dart';

class PlayerSettings {
  const PlayerSettings({
    this.sfxEnabled = true,
    this.ambientEnabled = false,
    this.musicEnabled = true,
    this.hasSeenOnboardingHand = false,
    this.hapticsEnabled = true,
    this.colorblindRunes = false,
    this.reducedMotion = false,
    this.fxQuality = 'auto',
    this.sfxVolume = 0.85,
    this.musicVolume = 0.75,
    this.hapticStrength = 2,
  });

  final bool sfxEnabled;
  final bool ambientEnabled;
  final bool musicEnabled;
  final bool hasSeenOnboardingHand;
  final bool hapticsEnabled;
  final bool colorblindRunes;
  final bool reducedMotion;
  final String fxQuality; // 'auto' | 'high' | 'smooth'
  final double sfxVolume;
  final double musicVolume;
  final int hapticStrength; // 0 = Off, 1 = Light, 2 = Crisp

  PlayerSettings copyWith({
    bool? sfxEnabled,
    bool? ambientEnabled,
    bool? musicEnabled,
    bool? hasSeenOnboardingHand,
    bool? hapticsEnabled,
    bool? colorblindRunes,
    bool? reducedMotion,
    String? fxQuality,
    double? sfxVolume,
    double? musicVolume,
    int? hapticStrength,
  }) {
    return PlayerSettings(
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      ambientEnabled: ambientEnabled ?? this.ambientEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      hasSeenOnboardingHand:
          hasSeenOnboardingHand ?? this.hasSeenOnboardingHand,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      colorblindRunes: colorblindRunes ?? this.colorblindRunes,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      fxQuality: fxQuality ?? this.fxQuality,
      sfxVolume: (sfxVolume ?? this.sfxVolume).clamp(0.0, 1.0),
      musicVolume: (musicVolume ?? this.musicVolume).clamp(0.0, 1.0),
      hapticStrength: (hapticStrength ?? this.hapticStrength).clamp(0, 2),
    );
  }
}

class GameRepository {
  GameRepository({required this._storage});

  final StorageService _storage;

  StorageService get storage => _storage;

  static const _highScoresKey = 'high_scores_v1';
  static const _settingsKey = 'player_settings_v1';

  Future<void> _highScoreQueue = Future<void>.value();
  Future<void> _settingsQueue = Future<void>.value();

  Future<T> _enqueueHighScoreOp<T>(Future<T> Function() op) {
    final next = _highScoreQueue.then((_) => op());
    _highScoreQueue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<T> _enqueueSettingsOp<T>(Future<T> Function() op) {
    final next = _settingsQueue.then((_) => op());
    _settingsQueue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<Map<GameMode, int>> loadHighScores() =>
      _enqueueHighScoreOp(_loadHighScoresUnsafe);

  Future<Map<GameMode, int>> _loadHighScoresUnsafe() async {
    final raw = await _storage.getString(_highScoresKey);
    final result = <GameMode, int>{
      for (final m in GameMode.values) m: 0,
    };
    if (raw == null || raw.isEmpty) return result;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return result;
      for (final m in GameMode.values) {
        final v = decoded[m.name];
        if (v is int && v >= 0) {
          result[m] = v;
        } else if (v is double &&
            v.isFinite &&
            v >= 0 &&
            v == v.truncateToDouble()) {
          result[m] = v.toInt();
        }
      }
    } catch (e, st) {
      CrashShieldService.reportSilentError(e, st);
    }
    return result;
  }

  Future<void> saveHighScore(GameMode mode, int score) {
    return _enqueueHighScoreOp(() async {
      final current = await _loadHighScoresUnsafe();
      if (score > (current[mode] ?? 0)) {
        current[mode] = score;
        final encoded = jsonEncode({
          for (final entry in current.entries) entry.key.name: entry.value,
        });
        await _storage.setString(_highScoresKey, encoded);
      }
    });
  }

  Future<PlayerSettings> loadSettings() {
    return _enqueueSettingsOp(() async {
      final raw = await _storage.getString(_settingsKey);
      if (raw == null || raw.isEmpty) return const PlayerSettings();
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) return const PlayerSettings();
        final sfx = decoded['sfxEnabled'];
        final ambient = decoded['ambientEnabled'];
        final music = decoded['musicEnabled'];
        final onboarding = decoded['hasSeenOnboardingHand'];
        final haptics = decoded['hapticsEnabled'];
        final colorblind = decoded['colorblindRunes'];
        final reduced = decoded['reducedMotion'];
        final fxRaw = decoded['fxQuality'];
        final sfxVolRaw = decoded['sfxVolume'];
        final musicVolRaw = decoded['musicVolume'];
        final hapticStrengthRaw = decoded['hapticStrength'];
        final hapticsBool = haptics is bool ? haptics : true;
        final fxQuality = (fxRaw == 'high' || fxRaw == 'smooth')
            ? fxRaw as String
            : 'auto';
        return PlayerSettings(
          sfxEnabled: sfx is bool ? sfx : true,
          ambientEnabled: ambient is bool ? ambient : false,
          musicEnabled: music is bool ? music : true,
          hasSeenOnboardingHand: onboarding is bool ? onboarding : false,
          hapticsEnabled: hapticsBool,
          colorblindRunes: colorblind is bool ? colorblind : false,
          reducedMotion: reduced is bool ? reduced : false,
          fxQuality: fxQuality,
          sfxVolume: sfxVolRaw is num && sfxVolRaw.isFinite
              ? sfxVolRaw.toDouble().clamp(0.0, 1.0)
              : 0.85,
          musicVolume: musicVolRaw is num && musicVolRaw.isFinite
              ? musicVolRaw.toDouble().clamp(0.0, 1.0)
              : 0.75,
          hapticStrength: hapticStrengthRaw is num
              ? hapticStrengthRaw.toInt().clamp(0, 2)
              : (hapticsBool ? 2 : 0),
        );
      } catch (e, st) {
        CrashShieldService.reportSilentError(e, st);
        return const PlayerSettings();
      }
    });
  }

  Future<void> saveSettings(PlayerSettings settings) {
    return _enqueueSettingsOp(() async {
      await _storage.setString(
        _settingsKey,
        jsonEncode({
          'sfxEnabled': settings.sfxEnabled,
          'ambientEnabled': settings.ambientEnabled,
          'musicEnabled': settings.musicEnabled,
          'hasSeenOnboardingHand': settings.hasSeenOnboardingHand,
          'hapticsEnabled': settings.hapticsEnabled,
          'colorblindRunes': settings.colorblindRunes,
          'reducedMotion': settings.reducedMotion,
          'fxQuality': settings.fxQuality,
          'sfxVolume': settings.sfxVolume,
          'musicVolume': settings.musicVolume,
          'hapticStrength': settings.hapticStrength,
        }),
      );
    });
  }
}
