import 'dart:convert';

import '../../domain/models/meta_progression.dart';
import '../services/crash_shield_service.dart';
import '../services/storage_service.dart';

class MetaRepository {
  MetaRepository({required this._storage});

  final StorageService _storage;
  static const _metaKey = 'meta_progression_v1';

  Future<void> _queue = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() op) {
    final next = _queue.then((_) => op());
    _queue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<MetaState> loadMetaState([DateTime? now]) {
    return _enqueue(() async {
      final raw = await _storage.getString(_metaKey);
      MetaState state;
      if (raw == null || raw.isEmpty) {
        state = const MetaState();
      } else {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map) {
            state = MetaState.fromJson(decoded.cast<String, dynamic>());
          } else {
            state = const MetaState();
          }
        } catch (e, st) {
          CrashShieldService.reportSilentError(e, st);
          state = const MetaState();
        }
      }

      // Ensure today's daily missions exist
      final today = MetaState.todayKey(now);
      if (state.missionDateKey != today || state.missions.isEmpty) {
        state = state.copyWith(
          missionDateKey: today,
          missions: MetaState.generateMissionsForDay(today),
        );
        await _saveUnsafe(state);
      }
      return state;
    });
  }

  Future<void> saveMetaState(MetaState state) {
    return _enqueue(() => _saveUnsafe(state));
  }

  Future<void> _saveUnsafe(MetaState state) async {
    await _storage.setString(_metaKey, jsonEncode(state.toJson()));
  }
}
