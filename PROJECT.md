# Project: Prism Cascade

## Architecture
Prism Cascade is a Flutter + native Kotlin Android procedural match-3 puzzle game (`com.prismcascade.prism_cascade`) structured in three layers plus native platform services:
- **Domain (`lib/domain/`)**:
  - `models/`: `gem_type.dart` (`GemColor`, `SpecialType`, `CellKind`, `Tile`), `grid_coord.dart` (`GridCoord`, `MovePair`), `game_mode.dart` (`GameMode`, `GameModeInfo`), `game_events.dart` (sealed `GameEvent` hierarchy + `SoundEffectType`), `poker_hand.dart` (`PokerRank`, `HandEvaluation`, `evaluateCrystalHand`).
  - `engine/`: `match_detector.dart`, `board_generator.dart`, `game_controller.dart` (`GameEngine`, `GravityDrop`, `DetonationWave`, `GameOverReason`).
  - `algorithms/`: `move_advisor.dart`, `adaptive_spawner.dart`, `glint_choreographer.dart`, `swipe_intent_resolver.dart`, `pacing_director.dart`.
- **Data (`lib/data/`)**:
  - `services/`: `audio_service.dart` (`com.prismcascade/audio` MethodChannel), `storage_service.dart` (`com.prismcascade/storage` MethodChannel + memory fallback).
  - `repositories/`: `game_repository.dart` (JSON high scores & audio/onboarding persistence).
- **UI & Rendering (`lib/ui/` + `lib/main.dart`)**:
  - `core/theme.dart`: `PrismTheme`.
  - `features/game/view_models/`: `game_view_model.dart` (and decomposed `board_motion_controller.dart` + `board_effects_controller.dart`), bridging `GameEngine`, `SwipeIntentResolver`, `Ticker` physics/animations, `GameRepository`, and `AudioService`.
  - `features/game/views/`: `game_screen.dart` (responsive portrait/landscape layout, `Ticker`, `WidgetsBindingObserver`, overlays), `painters/` (static & dynamic backdrop, board frame/overlays, tiles, cached gem rendering, additive effects), `widgets/` (`compact_hud.dart`, `menu_modal.dart`, `game_over_modal.dart`).
- **Native Android (`android/app/src/main/kotlin/com/prismcascade/prism_cascade/`)**:
  - `MainActivity.kt`: MethodChannel handlers (`com.prismcascade/audio`, `com.prismcascade/storage`), edge-to-edge system bars, lifecycle pause/resume/destroy.
  - `ProceduralAudioEngine.kt`: 22,050 Hz PCM `AudioTrack` procedural synthesizer (13 SFX + Zen/adaptive ambient pad).

## Code Layout
- `lib/main.dart` — App entry point (`PrismCascadeApp`)
- `lib/domain/models/` — Core domain types & events
- `lib/domain/engine/` — Board generation, match detection, game loop & mode rules
- `lib/domain/algorithms/` — Heuristics (MoveAdvisor, AdaptiveSpawner, GlintChoreographer, SwipeIntentResolver, PacingDirector)
- `lib/data/services/` — `AudioService`, `StorageService`
- `lib/data/repositories/` — `GameRepository`
- `lib/ui/core/theme.dart` — Visual theme
- `lib/ui/features/game/view_models/` — `GameViewModel`, `BoardMotionController`, `BoardEffectsController`
- `lib/ui/features/game/views/` — `GameScreen`
- `lib/ui/features/game/views/painters/` — `backdrop_painter.dart`, `board_painter.dart`, `tiles_painter.dart`, `gem_painter.dart`, `effects_painter.dart`
- `lib/ui/features/game/views/widgets/` — `compact_hud.dart`, `menu_modal.dart`, `game_over_modal.dart`
- `android/app/src/main/kotlin/com/prismcascade/prism_cascade/` — `MainActivity.kt`, `ProceduralAudioEngine.kt`
- `test/` — Unit, algorithm, service, ViewModel, and widget tests (`game_engine_test.dart`, `algorithms_test.dart`, `services_repository_test.dart`, `view_model_test.dart`, `widget_test.dart`)
- `test/e2e/` — Opaque-box E2E test suite (Tiers 1–4) + Tier 5 adversarial tests (runnable via `flutter test`)

## Feature Inventory
Every Survey feature is assigned to a milestone (none unassigned):
| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Board Generation & Scramble | 8x8 playable board generation without initial matches, deadlock detection, bounded rescramble preserving specials & obstacles | M1 | survey_1 |
| 2 | Match Detection & Special Gem Combos | 3-match, 4-match (`PowerBlaster`), L/T (`CrossNova`), 5/6+ (`PrismaticOrb`), `SuperNova`, and Special+Special combos (Cases A–D) with single obstacle damage per wave | M1 | survey_1 |
| 3 | Gravity, Refill & Adaptive Spawning | Column gravity drops, O(1)-amortized `AdaptiveSpawnerAlgorithm` with complete horizontal/vertical instant-match prevention & zeroed forbidden weight | M1 | survey_1 |
| 4 | Move Advisor & Hint Choreography | Post-swap `MoveAdvisorAlgorithm` scoring (specials, Blitz time gems, Ice priority, Prismatic) and `GlintChoreographer` sheen sweeps | M1, M4 | survey_1, survey_2 |
| 5 | Swipe Intent & Multi-Touch Input | `SwipeIntentResolver` (velocity-assisted flick, smooth 45-deg tie-break, DPI-safe threshold), `_activePointerId` tracking, `onPointerCancel` fix, drag-tap suppression, validated `_inputQueue` | M1, M3, M4 | survey_1, survey_2 |
| 6 | Classic Progressive Mode | Energy stage target, overflow stage transitions, deadlock game-over | M1, M3, M4 | survey_1, survey_3 |
| 7 | Blitz Speed Mode | 60s timer, concurrent non-blocking column swaps/cascades, speed flames (x1..x10), `+5s/+10s` time gems, Last Hurrah, 0.25s penalty lock with visual feedback | M1, M3, M4 | survey_1, survey_2, survey_3 |
| 8 | Endless Zen Mode | Auto-refresh on deadlock, breathing ring aura, ambient toggle HUD pill | M1, M4 | survey_2, survey_3 |
| 9 | Crystal Excavation Mode | 90s timer, dirt/stone/relic obstacles, depth line, animated +30s depth scroll, obstacle wave points | M1, M3, M4 | survey_1, survey_3 |
| 10 | Ice-Column Defense Mode | Rising column frost (`iceHeight + iceProgress`), column clear, 6s skull warning & crack SFX, freeze game-over | M1, M3, M4 | survey_1, survey_2, survey_3 |
| 11 | Royal Hand (Card-Match) Mode | 5-card poker hand evaluation (fixing unreachable `highCard` vs `flush` / `lowSkulls`), `HandEvaluatedEvent`, `FateCoinOverlay` (non-replaying, shows label, smooth flip), 3-skull limit | M1, M3, M4 | survey_1, survey_2, survey_3 |
| 12 | Gameplay Physics & Animation Loop | Decoupled 55ms landing squash-bounce, velocity-scaled bottom-anchored squash, waterfall drop stagger, parabolic swap depth lift, neighbor shockwave recoil, scaled hit-stop without chain-tile vanishing | M1, M3, M4 | survey_1, survey_2 |
| 13 | Procedural Graphics & Caching | Split static/animated backdrop & frame (`RepaintBoundary`), `GemPictureCache` & `TextPainterCache`, clipped `Diamond`/`Amethyst` facets, chromatic caustics, `BlendMode.plus` beams/sparks/forked lightning, unclipped under-tile blooms, typed `EffectsPainter`, grid-normalized effect coords | M4 | survey_2 |
| 14 | Responsive HUD, Tooltips & Modals | Landscape HUD/board overlap fix (641-750px), landscape `_DiscoveryTooltipPill` + working `_TooltipGemPainter.shouldRepaint`, idle cascade badge reset, fluid energy tube, reactive `MenuModal` switches + `SafeArea`/`PopScope`, scrollable `GameOverModal` + true `wasNewRecord` | M3, M4 | survey_2, survey_3 |
| 15 | Native Android Audio & Platform Lifecycle | Safe `AudioTrack` lifecycle (`audioThread.join()`, `STATE_INITIALIZED`, `try/catch`), underrun-free idle loop, zero per-sample iterator allocations, polyphony cap, wrapped phase, `AudioManager` focus, safe `MainActivity` arg parsing | M2 | survey_3 |
| 16 | Persistent High Scores & Settings | Thread-safe/serialized `GameRepository.saveHighScore`, awaited `initialize()`, `MethodChannel` storage/audio error handling & tests | M2, M3 | survey_3 |
| 17 | Opaque-Box E2E Test Suite (Tiers 1-4) & Tier 5 Hardening | Independent requirement-driven E2E suite covering all modes, inputs, HUD, modals, tooltips, and adversarial coverage hardening | E2E Track, M5 | survey_3 |

## Milestones
| # | Name | Scope & Exclusive Ownership | Dependencies | Status |
|---|------|-----------------------------|-------------|--------|
| M1 | Domain Engine, Algorithms & Physics Core (`domain_core`) | `lib/domain/**`, `test/game_engine_test.dart`, `test/algorithms_test.dart` | none | DONE (It.2 PASS; `43/43` domain/algo/widget tests + 17 Challenger probes PASS) |
| M2 | Native Android Audio & Data Services (`native_android`) | `android/app/src/main/kotlin/com/prismcascade/prism_cascade/*`, `lib/data/**`, `test/services_repository_test.dart` | none | DONE (It.2 PASS; `ProceduralAudioEngine.kt`, `MainActivity.kt`, `audio_service.dart`, `game_repository.dart`, `16/16` new tests, APK debug build PASS) |
| M3 | ViewModel Physics, Concurrency & Input Coordinator (`viewmodel_physics`) | `lib/ui/features/game/view_models/**`, `test/view_model_test.dart` | M1 | IN_PROGRESS (`1e784ec90d1bf1fb1bc5419959f5a7a2`) |
| M4 | Rendering Pipeline, Graphics Painters, HUD & Modals (`ui_graphics`) | `lib/main.dart`, `lib/ui/core/theme.dart`, `lib/ui/features/game/views/**`, `test/widget_test.dart` | M3 | PLANNED |
| E2E | E2E Testing Track (`e2e_testing`) | `TEST_INFRA.md`, `TEST_READY.md`, `test/e2e/**` (opaque-box requirement-driven suite runnable via `flutter test`) | none (parallel) | IN_PROGRESS (`ab1c063196188d212943688fe024c360`) |
| M5 | Final Milestone: E2E Tiers 1-4 Pass & Tier 5 Adversarial Hardening (`final_e2e`) | Whole-project integration fixes + `test/e2e/**` Tier 5 adversarial tests + `flutter analyze` + `flutter test` + `flutter build apk --debug/--release` | M1, M2, M3, M4, E2E | PLANNED |

## Interface Contracts

### 1. `GameEngine` ↔ `GameViewModel` (M1 ↔ M3)
- **Blitz Concurrency / Busy Column Mask**:
  - `GameEngine.resolveCascadeMatches({Set<int> excludedCols = const {}})` and `GameEngine.applyGravityAndRefill({Set<int> excludedCols = const {}})` MUST accept an optional `excludedCols` parameter (default empty set, preserving existing test callers) so `GameViewModel` in concurrent Blitz mode never matches or drops tiles in columns currently holding active swaps, reverting swaps, flashes, or unsettled drops.
  - `GameEngine.canSwap(GridCoord a, GridCoord b)` and `resolveSwap` MUST guard against `null` cells in concurrent mode; `resolveSwap` only updates `speedMultiplier` / `timeSinceLastMatch` after confirming `clusters.isNotEmpty`.
- **Explicit Domain Events (`lib/domain/models/game_events.dart`)**:
  - Add `HandEvaluatedEvent(HandEvaluation evaluation, bool skullAdded, bool curseDismissed)` so `GameViewModel` triggers `FateCoinOverlayState` strictly on explicit turn evaluation rather than polling `lastHandEvaluation` on `CascadeBannerEvent`.
  - Add `DepthScrollEvent(int rowsScrolled)` and `List<GravityDrop> scrollDrops` (or return drop metadata from `checkExcavationDepthScroll()`) so `GameViewModel` animates the 3-row upward scroll smoothly.
  - Add `IceCrackEvent(int col)` (or `IceStateEvent`) when ice rises/cracks or clears so `GameViewModel` plays SFX deterministically instead of `iceWarningCountdown > 5.8`.
  - Add `int hitStopMs` (or derive from wave formation/special tier: 45ms basic, 65ms 4-match/CrossNova, 85-100ms SuperNova/Special+Special) on `DetonationWave` so `BoardMotionController` scales hit-stop cleanly.
- **`SwipeIntentResolver` (M1 ↔ M3)**:
  - `SwipeIntentResolver.evaluateDrag(...)` accepts optional `Offset velocityPxPerSec = Offset.zero` and `double cellSize`, supports smooth `45°` tie-breaking (`absX >= absY`), and preserves existing signature defaults so existing `algorithms_test.dart` callers remain valid.

### 2. `GameViewModel` / Motion & Effects Controllers ↔ Painters & Widgets (M3 ↔ M4)
- **Notifiers**:
  - `vm.boardRepaintNotifier` (`ValueNotifier<int>`): drives board/backdrop/tile/effects/plasma-tube repaints only while animations/effects are active.
  - `vm.cameraShakeNotifier` (`ValueNotifier<Offset>`): drives board `Transform.translate` shake independently; resets to `Offset.zero` (`cameraShakeIntensity = 0.0`) when finished or on `startMode()`.
  - `vm.overlayNotifier` (`ValueNotifier<int>`): drives `_CascadeBannerOverlay`, `_FateCoinOverlay`, and `_DiscoveryTooltipPill` without rebuilding the board subtree.
  - `vm.isBoardFullyIdle` (`bool`) & `vm.displayStageRatio` (`double`): read by `CompactTopHud` to hide/reset idle `xN` cascade badge and render fluid plasma level.
- **Grid-Normalized Effect Coordinates**:
  - `ShockwaveRing`, `LightningFlash`, `CrystalShardParticle`, and `FloatingScorePopup` store board-normalized grid units (`row/col` fractional coordinates, velocities in cells/sec, radii in cell fractions) rather than pre-baked `lastCellSize` pixels; `EffectsPainter` scales using current `size.width / 8.0`.
- **Typed Painter Contract**:
  - `EffectsPainter` takes typed `GameViewModel` (or `BoardEffectsView` interface) — never `dynamic vm`.
  - `TilesPainter` exposes `pendingChainGhosts` for `waves[1..N-1]` even when `HitStopFlash.inHitStop == true`, and reads per-tile squash-stretch, recoil offset, swap depth scale, and scroll offset from `BoardMotionController` / `GameViewModel`.

### 3. `AudioService` / `StorageService` ↔ Android MethodChannels (M2 ↔ M3)
- `com.prismcascade/audio`: `playSound({type: String, cascadeStep: int})`, `setConfig({sfxEnabled: bool, ambientEnabled: bool, zenMode: bool, intensity: double})` — Kotlin safely parses `Number` values and manages `AudioTrack` thread join, initialization check, polyphony cap, and `AudioManager` focus.
- `com.prismcascade/storage`: `getString({key: String}) -> String?`, `setString({key: String, value: String}) -> bool` — `GameRepository` serializes concurrent `saveHighScore` writes so async read-modify-write never drops scores.

## Plan Approval Status
- `/plan` + `/teamwork` invoked: `PROJECT.md` summarizes the verified survey findings, architecture, bug fixes, graphics/physics improvements, interface contracts, and milestones (M1–M5 + E2E Track).
- Ready to present to parent Sentinel (`f541297293a6744f82eab4ff5612b8e4`) for plan alignment/approval before dispatching code-modifying Workers or Test Writers.
