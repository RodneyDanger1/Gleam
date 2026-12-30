# Prism Cascade — E2E Testing Infrastructure (`TEST_INFRA.md`)

## 1. Philosophy & Architecture
The Prism Cascade E2E suite under `test/e2e/` is an **opaque-box, requirement-driven** automated test suite runnable headlessly via `flutter test test/e2e/` (no Android emulator required in the sandbox).

- **Real App Mounting**: Every UI/E2E test mounts the real `PrismCascadeApp(viewModel: vm)` (wrapping `GameScreen`) inside `WidgetTester` with configured viewport sizes (portrait `400×800`, `360×780`, `320×568`; landscape `1024×600`, `844×390`, `650×450`).
- **Platform Channel Mocking**:
  - `com.prismcascade/audio` (`playSound`, `setConfig`) and `com.prismcascade/storage` (`getString`, `setString`) are intercepted via `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(...)`.
  - Recorded channel traffic is inspectable for payload verification, pre-seeded JSON (`high_scores_v1`, `player_settings_v1`), and fault injection (`PlatformException` / `MissingPluginException`).
- **Real Pointer & Widget Interaction**:
  - Board swaps use real `WidgetTester` pointer gestures (`tapAt`, `startGesture` -> `moveTo` -> `up`, multi-touch second pointer, `cancel()`) computed dynamically from `tester.getRect(find.byKey(const Key('game_board_surface')))`.
  - HUD/modal interactions target real buttons/switches/cards (`Key('menu_button')`, `Key('hint_button')`, `MenuModal`, `GameOverModal`, Zen `AMBIENT ON/OFF` pill, `PopScope` back navigation).

## 2. Critical `WidgetTester` Timing Rules
1. **NEVER call `tester.pumpAndSettle()`**: `GameScreen` runs an unbounded `Ticker` calling `vm.tick(dt)` every frame; `pumpAndSettle()` will always time out.
2. **Always pump in bounded steps `<= 50ms`** (default `40ms`):
   - `_GameScreenState`'s ticker callback ignores frames where `dt >= 0.2s`.
   - `GameViewModel.tick(dt)` clamps `dt` to `0.05s`.
   - Therefore `pumpRealTime(tester, duration)` advances time in `40ms` steps (`16ms` for fine-grained swap/hit-stop/gesture checks).
3. **Startup initialization**: Pump `50ms` after `pumpWidget` so `GameViewModel.initialize()` finishes loading persisted settings/high scores and sets `onboardingMove`.
4. **Two-text banner rendering**: `_CascadeBannerOverlay` stacks two `Text(banner.text)` widgets (stroke + fill). Always match banner text with `findsAtLeastNWidgets(1)` (or `findsNWidgets(2)`), never `findsOneWidget`.

## 3. Shared Harness (`test/e2e/e2e_harness.dart`)
Provides:
- `MockAudioChannel` & `MockStorageChannel`: in-memory backing store, call logs (`playSound`, `setConfig`, `getString`, `setString`), error injection toggles, and `tearDown` cleanup.
- `PrismE2EHarness`:
  - `mountApp(tester, {Size size, Map<String, String>? initialStorage, bool seedHasSeenOnboarding = true})`
  - `pumpRealTime(tester, Duration total, {Duration step = const Duration(milliseconds: 40)})`
  - `settleBoard(tester, {Duration maxWait = const Duration(seconds: 4)})`
  - `boardRect(tester)` -> `Rect` for `Key('game_board_surface')`
  - `cellCenter(tester, int row, int col)` -> `Offset`
  - `swipeCells(tester, GridCoord from, GridCoord to, {double frac = 1.0})`
  - `tapCell(tester, GridCoord cell)` & `tapTapSwap(tester, GridCoord a, GridCoord b)`
  - `openMenu(tester)`, `closeMenu(tester)`, `selectMode(tester, GameMode mode)`, `restartFromMenu(tester)`
  - `seedGrid(List<String> rows, ...)` using public `Tile` / `GemColor` / `SpecialType` / `CellKind` models
  - `findAnyValidMove()` using `vm.engine.getHintMove()` / `BoardGenerator.findAllValidMoves(vm.engine.grid)`

## 4. Test Matrix & File Layout
| Tier | File(s) | Scope | Target Count |
|---|---|---|---|
| Infra | `test/e2e/e2e_harness.dart` | Shared harness, channel mocks, geometry & pump helpers | 1 smoke test |
| Tier 1 | `test/e2e/tier1_board_input_modes_test.dart` | FA-1 (Board/Specials/Refill), FA-2 (Pointer/Hints/Onboarding), FA-3 (Classic/Zen) | 15 tests (5/FA) |
| Tier 1 | `test/e2e/tier1_modes_ui_persistence_test.dart` | FA-4 (Blitz), FA-5 (Excavation/Ice), FA-6 (Royal Hand), FA-7 (UI/Modals/Audio/Storage) | 20 tests (5/FA) |
| Tier 2 | `test/e2e/tier2_board_input_modes_edge_test.dart` | Boundary/error cases for FA-1, FA-2, FA-3 | 15 tests (5/FA) |
| Tier 2 | `test/e2e/tier2_modes_ui_persistence_edge_test.dart` | Boundary/error cases for FA-4, FA-5, FA-6, FA-7 | 20 tests (5/FA) |
| Tier 3 | `test/e2e/tier3_cross_feature_test.dart` | Pairwise cross-feature combinations | 15 tests |
| Tier 4 | `test/e2e/tier4_scenarios_test.dart` | Multi-step real-world gameplay journeys | 7 scenarios |

## 5. Honest Failure Policy During Concurrent M1–M4 Execution
Tests covering known defects documented in `PROJECT.md` and Surveys 1–3 (e.g., `MenuModal` reactive switches, `GameOverModal` landscape overflow, tie-score `NEW HIGH SCORE!` badge, narrow landscape HUD overlap/tooltip, `TooltipGemPainter` repaint, idle `xN` cascade badge reset, `cameraShakeIntensity` reset, `pendingChainGhosts` during hit-stop, Blitz concurrent column isolation, `onPointerCancel` / multi-touch / stale `_inputQueue`, `SuperNova` single-damage-per-wave on 2-HP stone, `Card-Match` reachable curse / non-replaying `FateCoinOverlay`, `MoveAdvisor` post-swap scoring, `AdaptiveSpawner` horizontal/split instant-match prevention, post-`GameOver` mutation lock, `GameRepository.saveHighScore` concurrency) **MUST assert the intended requirement honestly** and are expected to **FAIL** until M1–M4 land, then **PASS** in M5.

## 6. Running the Suite
```bash
cd /home/antigravity/prism_cascade
flutter analyze test/e2e
flutter test test/e2e/
```
