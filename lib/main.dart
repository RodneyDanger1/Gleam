import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'data/repositories/game_repository.dart';
import 'data/services/audio_service.dart';
import 'data/services/crash_shield_service.dart';
import 'data/services/storage_service.dart';
import 'ui/core/theme.dart';
import 'ui/features/game/view_models/game_view_model.dart';
import 'ui/features/game/views/game_screen.dart';

void main() {
  final crashShield = CrashShieldService();

  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (FlutterErrorDetails details) {
        crashShield.recordDartError(details.exception, details.stack);
        FlutterError.presentError(details);
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        crashShield.recordDartError(error, stack);
        return true;
      };

      ErrorWidget.builder = (FlutterErrorDetails details) {
        crashShield.recordDartError(details.exception, details.stack);
        return const ColoredBox(
          color: Color(0xFF0A0E1B),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'Gleam recovered a display frame.\nTap Menu to reset or toggle Safe Mode.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        );
      };

      final storage = StorageService();
      final repository = GameRepository(storage: storage);
      final audio = AudioService();
      final viewModel = GameViewModel(
        repository: repository,
        audioService: audio,
        crashShieldService: crashShield,
      );

      runApp(PrismCascadeApp(
        viewModel: viewModel,
        showLaunchSplash: true,
        showTitleScreen: true,
      ));

      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(crashShield.markFirstFrameRendered());
      });
    },
    (Object error, StackTrace stack) {
      crashShield.recordDartError(error, stack);
    },
  );
}

typedef GleamApp = PrismCascadeApp;

class PrismCascadeApp extends StatelessWidget {
  const PrismCascadeApp({
    super.key,
    required this.viewModel,
    this.showLaunchSplash = false,
    this.showTitleScreen = false,
  });

  final GameViewModel viewModel;
  final bool showLaunchSplash;
  final bool showTitleScreen;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gleam',
      debugShowCheckedModeBanner: false,
      theme: PrismTheme.buildTheme(),
      home: GameScreen(
        viewModel: viewModel,
        showLaunchSplash: showLaunchSplash,
        showTitleScreen: showTitleScreen,
      ),
    );
  }
}
