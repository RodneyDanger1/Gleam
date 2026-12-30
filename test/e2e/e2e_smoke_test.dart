import 'package:flutter_test/flutter_test.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';

import 'e2e_harness.dart';

void main() {
  testWidgets(
    'Smoke 1: mounts PrismCascadeApp, verifies HUD & MethodChannels, swipes valid move, and scores > 0',
    (WidgetTester tester) async {
      final harness = PrismE2EHarness();
      final vm = await harness.mountApp(tester);

      // Verify core UI surfaces are rendered cleanly.
      expect(harness.boardFinder, findsOneWidget);
      expect(harness.hudFinder, findsOneWidget);
      expect(harness.menuButtonFinder, findsOneWidget);
      expect(harness.hintButtonFinder, findsOneWidget);
      expect(find.text('STG 1'), findsOneWidget);
      expect(find.text('0 / 2500'), findsOneWidget);

      // Verify startup persistence & audio configuration MethodChannel traffic.
      expect(
        harness.storageChannel.getStringCalls,
        containsAll(<String>['high_scores_v1', 'player_settings_v1']),
      );
      expect(harness.audioChannel.setConfigCalls, isNotEmpty);
      final initialAudioConfig = harness.audioChannel.setConfigCalls.last;
      expect(initialAudioConfig.sfxEnabled, isTrue);
      expect(initialAudioConfig.ambientEnabled, isFalse);
      expect(initialAudioConfig.zenMode, isFalse);

      // Perform a real pointer swipe on an engine-discovered valid move.
      final validMove = harness.findAnyValidMove();
      expect(validMove, isNotNull);

      harness.audioChannel.clearLogs();
      await harness.swipeCells(tester, validMove!.a, validMove.b);
      await harness.settleBoard(tester);

      expect(vm.isBoardFullyIdle, isTrue);
      expect(vm.engine.score, greaterThan(0));
      expect(vm.displayedScore, greaterThan(0));
      expect(
        harness.audioChannel.playSoundCalls.map((c) => c.type),
        containsAll(<String>['swapWhoosh', 'matchChime']),
      );
    },
  );

  testWidgets(
    'Smoke 2: opens MenuModal, switches to Blitz Speed, and verifies 1:00 GO! banner and TIME 1:00 HUD',
    (WidgetTester tester) async {
      final harness = PrismE2EHarness();
      final vm = await harness.mountApp(tester);

      expect(harness.menuModalFinder, findsNothing);

      await harness.openMenu(tester);
      expect(harness.menuModalFinder, findsOneWidget);
      expect(find.text('GAME MODES'), findsOneWidget);

      await harness.selectMode(tester, GameMode.blitz);
      expect(harness.menuModalFinder, findsNothing);
      expect(vm.engine.mode, GameMode.blitz);

      harness.expectBannerVisible('1:00 GO!');
      expect(find.text('BLITZ'), findsOneWidget);
      expect(find.text('TIME 1:00'), findsOneWidget);
    },
  );
}
