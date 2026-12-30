import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/models/game_events.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';

class _DelayedFakeStorageService extends StorageService {
  final Map<String, String> backing = <String, String>{};
  int getDelayMs = 0;
  int setDelayMs = 0;
  bool failNextGet = false;
  bool failNextSet = false;
  final List<String> opLog = <String>[];

  Future<void> Function(String key)? onBeforeGet;
  Future<void> Function(String key, String value)? onBeforeSet;

  @override
  Future<String?> getString(String key) async {
    opLog.add('get:start:$key');
    if (onBeforeGet != null) {
      await onBeforeGet!(key);
    }
    if (getDelayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: getDelayMs));
    }
    if (failNextGet) {
      failNextGet = false;
      opLog.add('get:error:$key');
      throw StateError('Simulated storage read error');
    }
    opLog.add('get:end:$key');
    return backing[key];
  }

  @override
  Future<void> setString(String key, String value) async {
    opLog.add('set:start:$key');
    if (onBeforeSet != null) {
      await onBeforeSet!(key, value);
    }
    if (setDelayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: setDelayMs));
    }
    if (failNextSet) {
      failNextSet = false;
      opLog.add('set:error:$key');
      throw StateError('Simulated storage write error');
    }
    backing[key] = value;
    opLog.add('set:end:$key');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioChannel = MethodChannel('com.prismcascade/audio');
  const storageChannel = MethodChannel('com.prismcascade/storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(audioChannel, null);
    messenger.setMockMethodCallHandler(storageChannel, null);
  });

  group('AudioService', () {
    test('playSound sends all SoundEffectType values and clamps cascadeStep',
        () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        return null;
      });

      final audio = AudioService();
      for (var i = 0; i < SoundEffectType.values.length; i++) {
        await audio.playSound(SoundEffectType.values[i], cascadeStep: i);
      }
      await audio.playSound(SoundEffectType.matchChime, cascadeStep: -4);

      expect(calls.length, SoundEffectType.values.length + 1);
      for (var i = 0; i < SoundEffectType.values.length; i++) {
        expect(calls[i].method, 'playSound');
        expect(calls[i].arguments, <String, Object>{
          'type': SoundEffectType.values[i].name,
          'cascadeStep': i,
        });
      }
      expect(calls.last.arguments, <String, Object>{
        'type': SoundEffectType.matchChime.name,
        'cascadeStep': 0,
      });
    });

    test('playSound skips platform call when sfxEnabled is false', () async {
      var callCount = 0;
      messenger.setMockMethodCallHandler(audioChannel, (call) async {
        callCount++;
        return null;
      });

      final audio = AudioService()..sfxEnabled = false;
      await audio.playSound(SoundEffectType.selectTick, cascadeStep: 2);
      expect(callCount, 0);
    });

    test(
        'updateConfig updates flags, sends setConfig payload, and sanitizes intensity',
        () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(audioChannel, (call) async {
        calls.add(call);
        return null;
      });

      final audio = AudioService();
      await audio.updateConfig(
        sfxEnabled: false,
        ambientEnabled: true,
        zenMode: true,
        intensity: 0.72,
      );
      expect(audio.sfxEnabled, isFalse);
      expect(audio.ambientEnabled, isTrue);

      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: false,
        zenMode: false,
        intensity: -0.5,
      );
      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: true,
        zenMode: false,
        intensity: 2.5,
      );
      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: true,
        zenMode: false,
        intensity: double.negativeInfinity,
      );
      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: true,
        zenMode: false,
        intensity: double.infinity,
      );
      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: true,
        zenMode: false,
        intensity: double.nan,
      );

      expect(calls.length, 6);
      expect(calls[0].method, 'setConfig');
      expect(calls[0].arguments, <String, Object>{
        'sfxEnabled': false,
        'ambientEnabled': true,
        'zenMode': true,
        'intensity': 0.72,
        'sfxVolume': 0.85,
        'ambientVolume': 0.7,
      });
      expect((calls[1].arguments as Map)['intensity'], 0.0);
      expect((calls[2].arguments as Map)['intensity'], 1.0);
      expect((calls[3].arguments as Map)['intensity'], 0.0);
      expect((calls[4].arguments as Map)['intensity'], 1.0);
      expect((calls[5].arguments as Map)['intensity'], 0.0);
    });

    test('swallows MissingPluginException and PlatformException', () async {
      final audio = AudioService();
      // No handler -> MissingPluginException
      await audio.playSound(SoundEffectType.powerBlaster);
      await audio.updateConfig(
        sfxEnabled: true,
        ambientEnabled: true,
        zenMode: false,
        intensity: 0.5,
      );

      // Throwing handler -> PlatformException
      messenger.setMockMethodCallHandler(audioChannel, (call) async {
        throw PlatformException(code: 'AUDIO_ERR', message: 'failed');
      });
      await audio.playSound(SoundEffectType.superNova);
      await audio.updateConfig(
        sfxEnabled: false,
        ambientEnabled: false,
        zenMode: true,
        intensity: 0.9,
      );
      expect(audio.sfxEnabled, isFalse);
      expect(audio.ambientEnabled, isFalse);
    });
  });

  group('StorageService', () {
    test('invokes storage MethodChannel for setString and getString', () async {
      final nativeStore = <String, String>{'existing': '', 'preset': 'abc'};
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        calls.add(call);
        final args = call.arguments as Map<Object?, Object?>;
        if (call.method == 'getString') {
          return nativeStore[args['key'] as String];
        }
        if (call.method == 'setString') {
          nativeStore[args['key'] as String] = args['value'] as String;
          return true;
        }
        return null;
      });

      final storage = StorageService();
      expect(await storage.getString('missing'), isNull);
      expect(await storage.getString('existing'), '');
      expect(await storage.getString('preset'), 'abc');

      await storage.setString('k1', 'v1');
      expect(nativeStore['k1'], 'v1');
      expect(await storage.getString('k1'), 'v1');

      expect(calls.map((c) => c.method).toList(), [
        'getString',
        'getString',
        'getString',
        'setString',
        'getString',
      ]);
      expect(calls[3].arguments, <String, Object>{'key': 'k1', 'value': 'v1'});
    });

    test(
        'getString returns native non-null value and setString forwards when native returns null',
        () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        calls.add(call);
        if (call.method == 'getString') {
          final args = call.arguments as Map<Object?, Object?>;
          if (args['key'] == 'native_key') {
            return 'native_val';
          }
        }
        return null;
      });
      final storage = StorageService();
      expect(await storage.getString('native_key'), 'native_val');

      await storage.setString('k', 'val');
      expect(calls.length, 2);
      expect(calls[1].method, 'setString');
      expect(calls[1].arguments, <String, Object>{'key': 'k', 'value': 'val'});
      expect(await storage.getString('k'), 'val');
    });

    test('falls back to in-memory cache on MissingPluginException', () async {
      final storage = StorageService();
      expect(await storage.getString('absent'), isNull);
      await storage.setString('mem_key', 'mem_val');
      expect(await storage.getString('mem_key'), 'mem_val');
    });

    test('falls back to in-memory cache on PlatformException', () async {
      var shouldThrow = false;
      messenger.setMockMethodCallHandler(storageChannel, (call) async {
        if (shouldThrow) {
          throw PlatformException(code: 'IO_ERR', message: 'disk error');
        }
        if (call.method == 'getString') {
          return 'from_native';
        }
        return true;
      });

      final storage = StorageService();
      expect(await storage.getString('seeded'), 'from_native');

      shouldThrow = true;
      // Cached native read survives PlatformException
      expect(await storage.getString('seeded'), 'from_native');

      // Failed native write still updates memory fallback
      await storage.setString('offline_key', 'offline_val');
      expect(await storage.getString('offline_key'), 'offline_val');
    });
  });

  group('GameRepository', () {
    test('loadHighScores returns 0 for all modes when empty or missing',
        () async {
      final storage = _DelayedFakeStorageService();
      final repo = GameRepository(storage: storage);

      final emptyResult = await repo.loadHighScores();
      expect(emptyResult.length, GameMode.values.length);
      for (final mode in GameMode.values) {
        expect(emptyResult[mode], 0);
      }

      storage.backing['high_scores_v1'] = '';
      final blankResult = await repo.loadHighScores();
      for (final mode in GameMode.values) {
        expect(blankResult[mode], 0);
      }
    });

    test('saveHighScore persists improvements and ignores lower/equal scores',
        () async {
      final storage = _DelayedFakeStorageService();
      final repo = GameRepository(storage: storage);

      await repo.saveHighScore(GameMode.classic, 1200);
      await repo.saveHighScore(GameMode.blitz, 850);
      await repo.saveHighScore(GameMode.classic, 900);
      await repo.saveHighScore(GameMode.classic, 1200);
      await repo.saveHighScore(GameMode.zen, 0);
      await repo.saveHighScore(GameMode.zen, -50);
      await repo.saveHighScore(GameMode.classic, -50);

      final scores = await repo.loadHighScores();
      expect(scores[GameMode.classic], 1200);
      expect(scores[GameMode.blitz], 850);
      expect(scores[GameMode.zen], 0);
      expect(
        storage.opLog.where((e) => e.startsWith('set:start:')).length,
        2,
      );
    });

    test(
        'serializes concurrent saveHighScore across all modes without dropping writes',
        () async {
      final storage = _DelayedFakeStorageService()
        ..getDelayMs = 8
        ..setDelayMs = 8;
      final repo = GameRepository(storage: storage);

      final expected = <GameMode, int>{
        GameMode.classic: 1500,
        GameMode.blitz: 2400,
        GameMode.zen: 999,
        GameMode.excavation: 3100,
        GameMode.iceDefense: 1850,
        GameMode.cardMatch: 4200,
      };

      // Fire all saves concurrently (unawaited batch)
      await Future.wait([
        for (final entry in expected.entries)
          repo.saveHighScore(entry.key, entry.value),
      ]);

      final loaded = await repo.loadHighScores();
      expect(loaded, expected);
    });

    test(
        'serializes concurrent same-mode saves so slow high score is never overwritten by fast lower score',
        () async {
      final storage = _DelayedFakeStorageService();
      final firstGetGate = Completer<void>();
      var getCount = 0;
      storage.onBeforeGet = (key) async {
        getCount++;
        if (getCount == 1) {
          await firstGetGate.future;
        }
      };

      final repo = GameRepository(storage: storage);
      final highFuture = repo.saveHighScore(GameMode.blitz, 5000);
      final lowFuture = repo.saveHighScore(GameMode.blitz, 300);

      // Give event loop a turn to start first op and block on firstGetGate
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(getCount, 1); // Second save must be queued behind the first

      firstGetGate.complete();
      await Future.wait([highFuture, lowFuture]);

      final scores = await repo.loadHighScores();
      expect(scores[GameMode.blitz], 5000);
    });

    test('loadHighScores waits behind queued saveHighScore', () async {
      final storage = _DelayedFakeStorageService()..setDelayMs = 15;
      final repo = GameRepository(storage: storage);

      final saveFuture = repo.saveHighScore(GameMode.excavation, 7777);
      final loadFuture = repo.loadHighScores();

      final scores = await loadFuture;
      await saveFuture;
      expect(scores[GameMode.excavation], 7777);
    });

    test('high score queue recovers cleanly after a storage failure', () async {
      final storage = _DelayedFakeStorageService()..failNextSet = true;
      final repo = GameRepository(storage: storage);

      await expectLater(
        repo.saveHighScore(GameMode.classic, 1000),
        throwsStateError,
      );

      // Subsequent operations must still execute and succeed
      await repo.saveHighScore(GameMode.classic, 2000);
      final scores = await repo.loadHighScores();
      expect(scores[GameMode.classic], 2000);
    });

    test('loadHighScores handles malformed, non-Map, and mixed-type JSON',
        () async {
      final storage = _DelayedFakeStorageService();
      final repo = GameRepository(storage: storage);

      for (final badRaw in <String>['{not valid json', '[1, 2, 3]', '123', 'null', '"str"']) {
        storage.backing['high_scores_v1'] = badRaw;
        final res = await repo.loadHighScores();
        for (final mode in GameMode.values) {
          expect(res[mode], 0, reason: 'Failed on raw=$badRaw');
        }
      }

      storage.backing['high_scores_v1'] = jsonEncode(<String, Object?>{
        'classic': 2500,
        'blitz': -100,
        'zen': 12.5,
        'excavation': '999',
        'iceDefense': true,
        'cardMatch': null,
        'unknownMode': 9999,
      });

      final mixed = await repo.loadHighScores();
      expect(mixed[GameMode.classic], 2500);
      expect(mixed[GameMode.blitz], 0);
      expect(mixed[GameMode.zen], 0);
      expect(mixed[GameMode.excavation], 0);
      expect(mixed[GameMode.iceDefense], 0);
      expect(mixed[GameMode.cardMatch], 0);
    });

    test(
        'loadSettings and saveSettings round-trip, sanitize corrupt fields, and serialize',
        () async {
      final storage = _DelayedFakeStorageService();
      final repo = GameRepository(storage: storage);

      final defaults = await repo.loadSettings();
      expect(defaults.sfxEnabled, isTrue);
      expect(defaults.ambientEnabled, isFalse);
      expect(defaults.hasSeenOnboardingHand, isFalse);

      const updated = PlayerSettings(
        sfxEnabled: false,
        ambientEnabled: true,
        hasSeenOnboardingHand: true,
      );
      await repo.saveSettings(updated);
      final loaded = await repo.loadSettings();
      expect(loaded.sfxEnabled, isFalse);
      expect(loaded.ambientEnabled, isTrue);
      expect(loaded.hasSeenOnboardingHand, isTrue);

      // Invalid / non-Map JSON falls back to defaults
      for (final badRaw in <String>['{bad', '[true]', 'false', 'null']) {
        storage.backing['player_settings_v1'] = badRaw;
        final res = await repo.loadSettings();
        expect(res.sfxEnabled, isTrue);
        expect(res.ambientEnabled, isFalse);
        expect(res.hasSeenOnboardingHand, isFalse);
      }

      // Single corrupt field preserves remaining valid bool fields
      storage.backing['player_settings_v1'] = jsonEncode(<String, Object?>{
        'sfxEnabled': false,
        'ambientEnabled': 'yes',
        'hasSeenOnboardingHand': true,
      });
      final partial = await repo.loadSettings();
      expect(partial.sfxEnabled, isFalse);
      expect(partial.ambientEnabled, isFalse);
      expect(partial.hasSeenOnboardingHand, isTrue);

      // Concurrent saveSettings + loadSettings preserves strict FIFO order.
      // Distinct from preceding partial state (false, false, true) and s1 (false, true, false).
      storage.backing.remove('player_settings_v1');
      final firstSetGate = Completer<void>();
      var setCount = 0;
      storage.onBeforeSet = (key, value) async {
        setCount++;
        if (setCount == 1) {
          await firstSetGate.future;
        }
      };

      final s1 = repo.saveSettings(
        const PlayerSettings(
          sfxEnabled: false,
          ambientEnabled: true,
          hasSeenOnboardingHand: false,
        ),
      );
      final s2 = repo.saveSettings(
        const PlayerSettings(
          sfxEnabled: true,
          ambientEnabled: false,
          hasSeenOnboardingHand: true,
        ),
      );
      final loadFuture = repo.loadSettings();

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(setCount, 1); // s2 must wait behind in-flight s1

      firstSetGate.complete();
      final after = await loadFuture;
      await Future.wait([s1, s2]);
      expect(setCount, 2);
      expect(after.sfxEnabled, isTrue);
      expect(after.ambientEnabled, isFalse);
      expect(after.hasSeenOnboardingHand, isTrue);
      storage.onBeforeSet = null;

      // Settings queue recovers cleanly after a write failure
      storage
        ..setDelayMs = 0
        ..failNextSet = true;
      await expectLater(
        repo.saveSettings(const PlayerSettings(sfxEnabled: true)),
        throwsStateError,
      );
      await repo.saveSettings(const PlayerSettings(sfxEnabled: true, ambientEnabled: true));
      final recovered = await repo.loadSettings();
      expect(recovered.sfxEnabled, isTrue);
      expect(recovered.ambientEnabled, isTrue);
    });
  });
}
