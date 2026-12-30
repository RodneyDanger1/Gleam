import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter_shaders/flutter_shaders.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/game_mode.dart';
import '../../../../domain/models/gem_type.dart';
import '../../../../domain/models/meta_progression.dart';
import '../../../core/tactile_ui.dart';
import '../../../core/theme.dart';
import '../../../core/visual_assets.dart';
import '../../expedition/expedition_board_screen.dart';
import '../../meta/campaign_map_modal.dart';
import '../../meta/help_codex_modal.dart';
import '../../meta/sticker_album_sheet.dart';
import '../../meta/vault_quests_sheet.dart';
import '../../social/social_friends_sheet.dart';
import '../view_models/game_view_model.dart';
import 'painters/backdrop_painter.dart';
import 'painters/board_painter.dart';
import 'painters/effects_painter.dart';
import 'painters/gem_painter.dart';
import 'painters/tiles_painter.dart';
import 'widgets/compact_hud.dart';
import 'widgets/game_over_modal.dart';
import 'widgets/menu_modal.dart';
import 'widgets/splash_loading_overlay.dart';
import 'widgets/title_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.viewModel,
    this.showLaunchSplash = false,
    this.showTitleScreen = false,
  });

  final GameViewModel viewModel;
  final bool showLaunchSplash;
  final bool showTitleScreen;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration? _lastElapsed;
  bool _menuOpen = false;
  bool _hubOpen = false;
  bool _boardOpen = false;
  bool _albumOpen = false;
  bool _socialOpen = false;
  bool _helpOpen = false;
  bool _campaignMapOpen = false;
  int _hubInitialTab = 0;
  bool _lifecyclePaused = false;
  late bool _splashVisible;
  late bool _titleVisible;

  GameViewModel get vm => widget.viewModel;

  void _onAssetsReady() {
    vm.boardRepaintNotifier.value++;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _splashVisible = widget.showLaunchSplash;
    _titleVisible = widget.showTitleScreen;
    WidgetsBinding.instance.addObserver(this);
    VisualAssets.instance.readyNotifier.addListener(_onAssetsReady);
    vm.initialize();
    _ticker = createTicker(_onTick);
    _syncPauseState();
  }

  @override
  void didHaveMemoryPressure() {
    GemRenderer.clearCache();
    BackdropPainter.clearCache();
    BoardFrameAndGridPainter.clearCache();
    EffectsPainter.clearCache();
    VisualAssets.instance.releaseSecondaryUnderMemoryPressure();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _lifecyclePaused = true;
      _syncPauseState();
    } else if (state == AppLifecycleState.resumed) {
      _lifecyclePaused = false;
      _syncPauseState();
    }
  }

  void _syncPauseState() {
    final shouldPause = _menuOpen ||
        _hubOpen ||
        _boardOpen ||
        _albumOpen ||
        _socialOpen ||
        _helpOpen ||
        _campaignMapOpen ||
        _lifecyclePaused ||
        _titleVisible ||
        _splashVisible;
    vm.setPaused(shouldPause);
    vm.setMenuDucked(
      _menuOpen ||
          _hubOpen ||
          _boardOpen ||
          _albumOpen ||
          _socialOpen ||
          _helpOpen ||
          _campaignMapOpen,
    );
    if (shouldPause) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _lastElapsed = null;
    } else {
      if (!_ticker.isActive) {
        _lastElapsed = null;
        _ticker.start();
      }
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == null) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    if (dt <= 0 || dt >= 0.2) return;
    vm.tick(dt);
  }

  void _openMenu() {
    if (_menuOpen) return;
    setState(() {
      _menuOpen = true;
      _hubOpen = false;
      _helpOpen = false;
    });
    _syncPauseState();
  }

  void _closeMenu() {
    if (!_menuOpen) return;
    setState(() {
      _menuOpen = false;
    });
    _syncPauseState();
  }

  void _openHub([int tab = 0]) {
    setState(() {
      _menuOpen = false;
      _hubOpen = true;
      _helpOpen = false;
      _hubInitialTab = tab;
    });
    _syncPauseState();
  }

  void _closeHub() {
    if (!_hubOpen) return;
    setState(() {
      _hubOpen = false;
    });
    _syncPauseState();
  }

  void _enterModeFromTitle(GameMode mode) {
    vm.startMode(mode);
    setState(() {
      _titleVisible = false;
      _menuOpen = false;
      _hubOpen = false;
      _helpOpen = false;
    });
    _syncPauseState();
  }

  void _enterDailyFromTitle() {
    vm.startDailyChallenge();
    setState(() {
      _titleVisible = false;
      _menuOpen = false;
      _hubOpen = false;
      _boardOpen = false;
      _albumOpen = false;
      _socialOpen = false;
      _helpOpen = false;
    });
    _syncPauseState();
  }

  void _enterCampaignFromTitle() {
    vm.startCampaignLevel();
    setState(() {
      _titleVisible = false;
      _menuOpen = false;
      _hubOpen = false;
      _boardOpen = false;
      _albumOpen = false;
      _socialOpen = false;
      _helpOpen = false;
    });
    _syncPauseState();
  }

  void _openBoard() {
    setState(() {
      _menuOpen = false;
      _hubOpen = false;
      _helpOpen = false;
      _boardOpen = true;
    });
    _syncPauseState();
  }

  void _closeBoard() {
    if (!_boardOpen) return;
    setState(() {
      _boardOpen = false;
    });
    _syncPauseState();
  }

  void _openAlbum() {
    setState(() {
      _menuOpen = false;
      _hubOpen = false;
      _helpOpen = false;
      _albumOpen = true;
    });
    _syncPauseState();
  }

  void _closeAlbum() {
    if (!_albumOpen) return;
    setState(() {
      _albumOpen = false;
    });
    _syncPauseState();
  }

  void _openSocial() {
    setState(() {
      _menuOpen = false;
      _hubOpen = false;
      _helpOpen = false;
      _socialOpen = true;
    });
    _syncPauseState();
  }

  void _closeSocial() {
    if (!_socialOpen) return;
    setState(() {
      _socialOpen = false;
    });
    _syncPauseState();
  }

  void _openHelp() {
    setState(() {
      _helpOpen = true;
    });
    _syncPauseState();
  }

  void _closeHelp() {
    if (!_helpOpen) return;
    setState(() {
      _helpOpen = false;
    });
    _syncPauseState();
  }

  void _openCampaignMap() {
    setState(() {
      _menuOpen = false;
      _hubOpen = false;
      _helpOpen = false;
      _campaignMapOpen = true;
    });
    _syncPauseState();
  }

  void _closeCampaignMap() {
    if (!_campaignMapOpen) return;
    setState(() {
      _campaignMapOpen = false;
    });
    _syncPauseState();
  }

  void _launchCampaignStageFromMap(int level) {
    vm.startCampaignLevel(level);
    setState(() {
      _titleVisible = false;
      _menuOpen = false;
      _hubOpen = false;
      _boardOpen = false;
      _albumOpen = false;
      _socialOpen = false;
      _helpOpen = false;
      _campaignMapOpen = false;
    });
    _syncPauseState();
  }

  void _returnToTitle() {
    setState(() {
      _menuOpen = false;
      _hubOpen = false;
      _boardOpen = false;
      _albumOpen = false;
      _socialOpen = false;
      _helpOpen = false;
      _campaignMapOpen = false;
      _titleVisible = true;
    });
    _syncPauseState();
  }

  @override
  void dispose() {
    VisualAssets.instance.readyNotifier.removeListener(_onAssetsReady);
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PrismTheme.deepSpace,
      body: FlyingRewardOverlay(
        child: Stack(
          fit: StackFit.expand,
          children: [
          // 1. Atmospheric animated backdrop
          RepaintBoundary(
            child: CustomPaint(
              painter: BackdropPainter(vm: vm),
            ),
          ),

          // 2. Responsive playfield + compact HUD
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isLandscape = constraints.maxWidth > constraints.maxHeight &&
                    constraints.maxWidth >= 560;

                if (isLandscape) {
                  final hudW = (constraints.maxWidth * 0.225).clamp(138.0, 192.0);
                  final availW =
                      max(160.0, constraints.maxWidth - 2.0 * hudW - 12.0);
                  final availH = max(160.0, constraints.maxHeight - 16.0);
                  final boardSize = min(availW, availH).clamp(160.0, 580.0);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(child: _buildBoard(boardSize)),
                      Align(
                        alignment: Alignment.topLeft,
                        child: SizedBox(
                          width: hudW,
                          child: SingleChildScrollView(
                            child: ListenableBuilder(
                              listenable: vm,
                              builder: (_, _) => CompactTopHud(
                                vm: vm,
                                onOpenMenu: _openMenu,
                                onHint: vm.triggerHint,
                                onOpenHelp: _openHelp,
                                isCompactSide: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (constraints.maxWidth >= 600)
                        Align(
                          alignment: Alignment.topRight,
                          child: SizedBox(
                            width: hudW,
                            child: SingleChildScrollView(
                              child: ListenableBuilder(
                                listenable: vm,
                                builder: (_, _) => BoosterAndVaultBar(
                                  vm: vm,
                                  isVertical: true,
                                  onOpenVault: () => _openHub(2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 4,
                        left: hudW + 4,
                        right: hudW + 4,
                        child: IgnorePointer(
                          child: ValueListenableBuilder<int>(
                            valueListenable: vm.overlayNotifier,
                            builder: (context, _, _) {
                              final tooltip = vm.activeTooltip;
                              if (tooltip == null) {
                                return const SizedBox.shrink();
                              }
                              return Center(
                                child: AnimatedBuilder(
                                  animation: vm.boardRepaintNotifier,
                                  builder: (_, _) => _DiscoveryTooltipPill(
                                    tooltip: tooltip,
                                    timeSec: vm.timeSec,
                                    skin: vm.activeSkin,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  );
                }

                // Portrait primary layout: HUD on top, centered jewel grid below, tooltip & boosters below board
                return Column(
                  children: [
                    ListenableBuilder(
                      listenable: vm,
                      builder: (_, _) => CompactTopHud(
                        vm: vm,
                        onOpenMenu: _openMenu,
                        onHint: vm.triggerHint,
                        onOpenHelp: _openHelp,
                        isCompactSide: false,
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, bConstraints) {
                          final availW = max(160.0, bConstraints.maxWidth - 20.0);
                          final availH =
                              max(160.0, bConstraints.maxHeight - 98.0);
                          final boardSize =
                              min(availW, availH).clamp(160.0, 540.0);

                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildBoard(boardSize),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 32,
                                  child: ValueListenableBuilder<int>(
                                    valueListenable: vm.overlayNotifier,
                                    builder: (context, _, _) {
                                      final tooltip = vm.activeTooltip;
                                      if (tooltip != null) {
                                        return IgnorePointer(
                                          child: Center(
                                            child: AnimatedBuilder(
                                              animation: vm.boardRepaintNotifier,
                                              builder: (_, _) =>
                                                  _DiscoveryTooltipPill(
                                                tooltip: tooltip,
                                                timeSec: vm.timeSec,
                                                skin: vm.activeSkin,
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      if (vm.onboardingMove != null &&
                                          !vm.engine.isGameOver) {
                                        return Center(
                                          child: Container(
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 4,
                                            ),
                                            decoration: PrismTheme.materialCard(
                                              FrameMaterial.sanctuaryGold,
                                              radius: 14,
                                              borderOpacity: 0.78,
                                            ),
                                            child: const Text(
                                              'FIRST SPARK: Swipe the glowing gems to align 3+!',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFFFFF3B0),
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    },
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: 48,
                                  child: ListenableBuilder(
                                    listenable: vm,
                                    builder: (_, _) => BoosterAndVaultBar(
                                      vm: vm,
                                      isVertical: false,
                                      onOpenVault: () => _openHub(2),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // 3. Game Over modal overlay
          ListenableBuilder(
            listenable: Listenable.merge([vm, vm.overlayNotifier]),
            builder: (context, _) {
              if (!vm.engine.isGameOver) return const SizedBox.shrink();
              return GameOverModal(
                vm: vm,
                onPlayAgain: () => vm.engine.isCampaignStage
                    ? vm.startCampaignLevel()
                    : vm.startMode(vm.engine.mode),
                onOpenMenu: _openMenu,
              );
            },
          ),

          // 3b. Interactive Title Sanctuary portal
          if (_titleVisible)
            GleamTitleScreen(
              vm: vm,
              onPlayMode: _enterModeFromTitle,
              onPlayDaily: _enterDailyFromTitle,
              onOpenHub: _openHub,
              onOpenMenu: _openMenu,
              onOpenBoard: _openBoard,
              onPlayCampaign: _enterCampaignFromTitle,
              onOpenCampaignMap: _openCampaignMap,
              onOpenAlbum: _openAlbum,
              onOpenSocial: _openSocial,
              onOpenHelp: _openHelp,
            ),

          // 3c. Ancient Ruins Board ("Relic Run") overlay
          if (_boardOpen)
            ExpeditionBoardScreen(
              vm: vm,
              onClose: _closeBoard,
              onPlayMatch3ForDice: _enterCampaignFromTitle,
              onOpenStickerAlbum: _openAlbum,
              onOpenSocialRaids: _openSocial,
              onOpenHelp: _openHelp,
            ),

          // 4. Hidden Menu modal overlay
          if (_menuOpen)
            MenuModal(
              vm: vm,
              onClose: _closeMenu,
              onOpenHub: _openHub,
              onReturnToTitle: _titleVisible ? null : _returnToTitle,
              onOpenHelp: _openHelp,
              onOpenCampaignMap: _openCampaignMap,
            ),

          // 5. Gleam Hub (Quests, Leagues, Vault & Store) overlay
          if (_hubOpen)
            VaultQuestsSheet(
              vm: vm,
              initialTab: _hubInitialTab,
              onClose: _closeHub,
            ),

          // 5b. Relic Sticker Gacha Album overlay
          if (_albumOpen)
            StickerAlbumSheet(
              vm: vm,
              onClose: _closeAlbum,
            ),

          // 5c. Friends, Raids, Gifting & Partner Monument overlay
          if (_socialOpen)
            SocialFriendsSheet(
              vm: vm,
              onClose: _closeSocial,
            ),

          // 5d. Interactive Sanctuary Help & Visual Codex overlay
          if (_helpOpen)
            HelpCodexModal(
              vm: vm,
              onClose: _closeHelp,
            ),

          // 5e. Campaign Constellation World Map overlay
          if (_campaignMapOpen)
            CampaignMapModal(
              vm: vm,
              onClose: _closeCampaignMap,
              onPlayStage: _launchCampaignStageFromMap,
            ),

          // 6. Cold-launch animated splash screen
          if (_splashVisible)
            SplashLoadingOverlay(
              onFinished: () {
                if (mounted) {
                  setState(() {
                    _splashVisible = false;
                  });
                  _syncPauseState();
                }
              },
            ),
        ],
        ),
      ),
    );
  }

  Widget _buildBoard(double boardSize) {
    final boardListener = SizedBox(
      width: boardSize,
      height: boardSize,
      child: MouseRegion(
        onHover: (e) => vm.handlePointerHover(e.localPosition, boardSize),
        onExit: (_) => vm.clearHoveredBooster(),
        child: Listener(
          key: const Key('game_board_surface'),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            vm.handlePointerHover(e.localPosition, boardSize);
            vm.handlePointerDown(
              e.localPosition,
              boardSize,
              pointerId: e.pointer,
            );
          },
          onPointerMove: (e) {
            vm.handlePointerHover(e.localPosition, boardSize);
            vm.handlePointerMove(
              e.localPosition,
              boardSize,
              pointerId: e.pointer,
            );
          },
          onPointerUp: (e) => vm.handlePointerUp(
            pointerId: e.pointer,
            localPos: e.localPosition,
          ),
          onPointerCancel: (e) => vm.handlePointerCancel(
            pointerId: e.pointer,
          ),
        child: ValueListenableBuilder<double>(
          valueListenable: vm.cameraZoomNotifier,
          builder: (_, zoom, child) {
            return Transform.scale(
              scale: zoom,
              child: child,
            );
          },
          child: AnimatedBuilder(
            animation: vm.boardRepaintNotifier,
            builder: (context, child) {
              final prog = VisualAssets.instance.shockwaveRefractProgram;
              final active = !vm.isLowFxActive &&
                  vm.activeShaderRipples.isNotEmpty &&
                  prog != null;
              return AnimatedSampler(
                enabled: active,
                (image, size, canvas) {
                  if (!active) {
                    return;
                  }
                  final ripple = vm.activeShaderRipples.last;
                  final shader = prog.fragmentShader()
                    ..setFloat(0, size.width)
                    ..setFloat(1, size.height)
                    ..setFloat(2, ripple.centerNorm.dx)
                    ..setFloat(3, ripple.centerNorm.dy)
                    ..setFloat(4, ripple.progress)
                    ..setFloat(5, ripple.strength)
                    ..setImageSampler(0, image);
                  canvas.drawRect(
                    Offset.zero & size,
                    Paint()..shader = shader,
                  );
                },
                child: child!,
              );
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Static frame + grid (repaints only on mode or theme switch)
                RepaintBoundary(
                  child: ListenableBuilder(
                    listenable: vm,
                    builder: (_, _) => CustomPaint(
                      painter: BoardFrameAndGridPainter(
                        mode: vm.engine.mode,
                        theme: vm.activeTheme,
                      ),
                    ),
                  ),
                ),
                // Animated board highlights (selection, hint arrows, blitz border flames)
                RepaintBoundary(
                  child: CustomPaint(
                    painter: BoardHighlightsPainter(vm: vm),
                  ),
                ),
                // Tiles, swaps, gravity drops, bounces & flashes
                RepaintBoundary(
                  child: CustomPaint(
                    painter: TilesPainter(vm: vm),
                  ),
                ),
                // Excavation depth line & continuous ice column sheaths
                RepaintBoundary(
                  child: CustomPaint(
                    painter: BoardOverlayEffectsPainter(vm: vm),
                  ),
                ),
                // Energy beams, shockwaves, lightning arcs, crystal shards & score popups
                RepaintBoundary(
                  child: CustomPaint(
                    painter: EffectsPainter(vm: vm),
                  ),
                ),
                // Diegetic Cascade Banner & Fate Coin Flip overlays
                IgnorePointer(
                  child: ValueListenableBuilder<int>(
                    valueListenable: vm.overlayNotifier,
                    builder: (context, _, _) {
                      if (vm.activeBanner == null &&
                          vm.fateCoinOverlay == null) {
                        return const SizedBox.shrink();
                      }
                      return AnimatedBuilder(
                        animation: vm.boardRepaintNotifier,
                        builder: (context, _) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              if (vm.activeBanner != null)
                                _CascadeBannerOverlay(
                                  banner: vm.activeBanner!,
                                  boardSize: boardSize,
                                ),
                              if (vm.fateCoinOverlay != null)
                                _FateCoinOverlay(
                                  coin: vm.fateCoinOverlay!,
                                  boardSize: boardSize,
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );

    return ValueListenableBuilder<Offset>(
      valueListenable: vm.cameraShakeNotifier,
      builder: (_, shakeOffset, child) {
        return Transform.translate(
          offset: shakeOffset,
          child: child,
        );
      },
      child: boardListener,
    );
  }
}

class _CascadeBannerOverlay extends StatelessWidget {
  const _CascadeBannerOverlay({
    required this.banner,
    required this.boardSize,
  });

  final ActiveBanner banner;
  final double boardSize;

  @override
  Widget build(BuildContext context) {
    final t = (banner.age / ActiveBanner.duration).clamp(0.0, 1.0);
    final popScale = t < 0.2
        ? Curves.easeOutBack.transform(t / 0.2)
        : (t > 0.78 ? 1.0 + (t - 0.78) * 0.25 : 1.0);
    final alpha = t > 0.78 ? (1.0 - (t - 0.78) / 0.22) : 1.0;

    return Positioned(
      left: 0,
      right: 0,
      top: boardSize * 0.14,
      child: Opacity(
        opacity: alpha.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: popScale,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  banner.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: max(22.0, boardSize * 0.088),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 5.0
                      ..color = Colors.black.withValues(alpha: 0.85),
                  ),
                ),
                Text(
                  banner.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: max(22.0, boardSize * 0.088),
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: banner.color,
                    shadows: [
                      Shadow(
                        color: banner.color.withValues(alpha: 0.8),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FateCoinOverlay extends StatelessWidget {
  const _FateCoinOverlay({
    required this.coin,
    required this.boardSize,
  });

  final FateCoinOverlayState coin;
  final double boardSize;

  @override
  Widget build(BuildContext context) {
    final t = (coin.age / FateCoinOverlayState.duration).clamp(0.0, 1.0);
    final spin = cos(t * 5 * pi).abs();
    final alpha = t > 0.78 ? (1.0 - (t - 0.78) / 0.22).clamp(0.0, 1.0) : 1.0;

    return Positioned(
      left: 0,
      right: 0,
      top: boardSize * 0.44,
      child: Opacity(
        opacity: alpha,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(max(0.15, spin), 1.0, 1.0),
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: coin.banished
                          ? const [Color(0xFFFFF59D), Color(0xFFFF8F00)]
                          : const [Color(0xFFFF8A80), Color(0xFFB71C1C)],
                    ),
                    border: Border.all(color: Colors.white, width: 2.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    coin.banished ? '✦' : '☠',
                    style: const TextStyle(
                      fontSize: 28,
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: const Color(0xE6101526),
                  border: Border.all(
                    color: coin.banished
                        ? const Color(0xFFFFD54F)
                        : const Color(0xFFFF5252),
                  ),
                ),
                child: Text(
                  coin.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: coin.banished
                        ? const Color(0xFFFFF59D)
                        : const Color(0xFFFF8A80),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoveryTooltipPill extends StatelessWidget {
  const _DiscoveryTooltipPill({
    required this.tooltip,
    required this.timeSec,
    this.skin = GemSkinId.classicMineral,
  });

  final ActiveTooltip tooltip;
  final double timeSec;
  final GemSkinId skin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xEB1A2442), Color(0xEB0E1326)],
        ),
        border: Border.all(color: const Color(0xFFFFD54F), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFCA28).withValues(alpha: 0.25),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tooltip.specialType != null) ...[
            SizedBox(
              width: 19,
              height: 19,
              child: CustomPaint(
                painter: _TooltipGemPainter(
                  specialType: tooltip.specialType!,
                  timeSec: timeSec,
                  skin: skin,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              tooltip.message,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFF59D),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TooltipGemPainter extends CustomPainter {
  _TooltipGemPainter({
    required this.specialType,
    required this.timeSec,
    this.skin = GemSkinId.classicMineral,
  });

  final SpecialType specialType;
  final double timeSec;
  final GemSkinId skin;

  @override
  void paint(Canvas canvas, Size size) {
    GemRenderer.drawTile(
      canvas,
      tile: Tile(
        id: 0,
        kind: CellKind.gem,
        color: GemColor.citrine,
        special: specialType,
      ),
      center: Offset(size.width / 2, size.height / 2),
      cellSize: size.width,
      timeSec: timeSec,
      skin: skin,
    );
  }

  @override
  bool shouldRepaint(covariant _TooltipGemPainter oldDelegate) =>
      oldDelegate.specialType != specialType ||
      oldDelegate.skin != skin ||
      (oldDelegate.timeSec - timeSec).abs() > 0.016;
}
