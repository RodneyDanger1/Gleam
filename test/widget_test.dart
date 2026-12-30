import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prism_cascade/data/repositories/game_repository.dart';
import 'package:prism_cascade/data/services/audio_service.dart';
import 'package:prism_cascade/data/services/storage_service.dart';
import 'package:prism_cascade/domain/models/game_mode.dart';
import 'package:prism_cascade/main.dart';
import 'package:prism_cascade/ui/features/game/view_models/game_view_model.dart';

void main() {
  GameViewModel createTestVm() {
    return GameViewModel(
      repository: GameRepository(storage: StorageService()),
      audioService: AudioService(),
    );
  }

  testWidgets(
      'Centered board renders cleanly in portrait with hidden menu & all 6 modes',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    final vm = createTestVm();
    await tester.pumpWidget(PrismCascadeApp(viewModel: vm));
    await tester.pump(const Duration(milliseconds: 50));

    // Playable board is present and centered
    final boardFinder = find.byKey(const Key('game_board_surface'));
    expect(boardFinder, findsOneWidget);
    final boardBox = tester.getRect(boardFinder);
    expect((boardBox.center.dx - 195.0).abs(), lessThan(2.0));

    // Menu modal is hidden initially; small menu button is visible
    expect(find.text('GAME MODES'), findsNothing);
    final menuBtn = find.byKey(const Key('menu_button'));
    expect(menuBtn, findsOneWidget);

    // Switch through all 6 modes cleanly without overflow
    for (final mode in GameMode.values) {
      await tester.tap(menuBtn);
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('GAME MODES'), findsOneWidget);
      final modeFinder = find.text(mode.title);
      await tester.ensureVisible(modeFinder);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(modeFinder);
      await tester.pump(const Duration(milliseconds: 50));
      expect(vm.engine.mode, mode);
      expect(find.text('GAME MODES'), findsNothing);
    }

    // Tap Hint button
    await tester.tap(find.byKey(const Key('hint_button')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(vm.hintMove, isNotNull);
  });

  testWidgets('Responsive landscape layout keeps board centered without overflow',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    final vm = createTestVm();
    await tester.pumpWidget(PrismCascadeApp(viewModel: vm));
    await tester.pump(const Duration(milliseconds: 50));

    final boardFinder = find.byKey(const Key('game_board_surface'));
    expect(boardFinder, findsOneWidget);
    final boardBox = tester.getRect(boardFinder);
    expect((boardBox.center.dx - 422.0).abs(), lessThan(2.0));

    // Test Card-Match & Classic vertical energy tube in landscape
    vm.startMode(GameMode.cardMatch);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('game_board_surface')), findsOneWidget);
  });

  testWidgets('Small phone 360x780 & tablet 1024x600 render zero overflows',
      (WidgetTester tester) async {
    final vm = createTestVm();
    await tester.binding.setSurfaceSize(const Size(360, 780));
    await tester.pumpWidget(PrismCascadeApp(viewModel: vm));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('game_board_surface')), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(1024, 600));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('game_board_surface')), findsOneWidget);
  });
}
