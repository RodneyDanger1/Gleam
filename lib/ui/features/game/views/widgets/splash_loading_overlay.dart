import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../../core/gleam_brand_widgets.dart';
import '../../../../core/tactile_ui.dart';
import '../../../../core/theme.dart';
import '../../../../core/visual_assets.dart';

/// Animated casual-luxury sanctuary splash screen featuring twilight ruins horizon,
/// carved gold GLEAM plaque, diamond-capped loading bar, and illustrated tip ribbon.
class SplashLoadingOverlay extends StatefulWidget {
  const SplashLoadingOverlay({
    super.key,
    required this.onFinished,
    this.holdDuration = const Duration(milliseconds: 950),
  });

  final VoidCallback onFinished;
  final Duration holdDuration;

  @override
  State<SplashLoadingOverlay> createState() => _SplashLoadingOverlayState();
}

class _SplashLoadingOverlayState extends State<SplashLoadingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _doneTimer;
  Timer? _fadeTimer;
  double _opacity = 1.0;
  bool _dismissing = false;
  late final String _selectedTip;

  static const _tips = [
    'Swap two Specials together for a Cosmic Cataclysm!',
    'Match 4 in a line to forge a 3x3 Power-Blaster!',
    '5-Straight forges a Prismatic Orb that zaps an entire color!',
  ];

  @override
  void initState() {
    super.initState();
    _selectedTip = _tips[DateTime.now().second % _tips.length];
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
    _doneTimer = Timer(widget.holdDuration, _beginFadeOut);
  }

  void _beginFadeOut() {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    setState(() {
      _opacity = 0.0;
    });
    _fadeTimer?.cancel();
    _fadeTimer = Timer(const Duration(milliseconds: 260), () {
      if (mounted) {
        widget.onFinished();
      }
    });
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    _fadeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tip = _selectedTip;
    return AnimatedOpacity(
      opacity: _opacity,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      child: GestureDetector(
        key: const Key('gleam_splash_overlay'),
        behavior: HitTestBehavior.opaque,
        onTap: _beginFadeOut,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Atmospheric twilight ruins painted canvas + photographic horizon
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, -0.25),
                  radius: 1.3,
                  colors: [
                    Color(0xFF1F3678),
                    Color(0xFF0A112A),
                    Color(0xFF040712),
                  ],
                ),
              ),
            ),
            ValueListenableBuilder<int>(
              valueListenable: VisualAssets.instance.readyNotifier,
              builder: (_, _, _) {
                final bg = VisualAssets.instance.twilightBackdrop;
                if (bg == null) return const SizedBox.shrink();
                return Opacity(
                  opacity: 0.44,
                  child: RawImage(
                    image: bg,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                );
              },
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x88040714),
                    Color(0x440D1B44),
                    Color(0xE8040712),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      final t = _controller.value;
                      final progress = _dismissing
                          ? 1.0
                          : (0.28 + 0.72 * Curves.easeInOut.transform(t))
                              .clamp(0.0, 1.0);
                      final status = _dismissing
                          ? 'ENTERING GLEAM SANCTUARY...'
                          : (t < 0.45
                              ? 'ALIGNING CRYSTAL LATTICE...'
                              : 'AWAKENING ANCIENT RUINS...');
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              ValueListenableBuilder<int>(
                                valueListenable:
                                    VisualAssets.instance.readyNotifier,
                                builder: (_, _, _) {
                                  final plasma = VisualAssets
                                      .instance.prismPlasmaProgram;
                                  if (plasma == null) {
                                    return const SizedBox(
                                      width: 170,
                                      height: 170,
                                    );
                                  }
                                  return SizedBox(
                                    width: 170,
                                    height: 170,
                                    child: CustomPaint(
                                      painter: _SplashPlasmaPainter(
                                        program: plasma,
                                        time: t * 2 * pi,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: PrismTheme.goldAccent
                                          .withValues(alpha: 0.24),
                                      blurRadius: 34,
                                      spreadRadius: 4,
                                    ),
                                    BoxShadow(
                                      color: PrismTheme.cyanGlow
                                          .withValues(alpha: 0.26),
                                      blurRadius: 24,
                                    ),
                                  ],
                                ),
                                child: GleamBrandEmblem(
                                  size: 124,
                                  phase: t * 2 * pi,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Carved Bronze & Gold Wordmark Plaque
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 26,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xF025315E),
                                  Color(0xF80F1730),
                                ],
                              ),
                              border: Border.all(
                                color: PrismTheme.goldAccent,
                                width: 2.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.65),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                                BoxShadow(
                                  color: PrismTheme.goldAccent
                                      .withValues(alpha: 0.24),
                                  blurRadius: 18,
                                ),
                              ],
                            ),
                            child: const GleamStrokeText(
                              'GLEAM',
                              fontFamily: PrismTheme.stencilFont,
                              fontSize: 44,
                              letterSpacing: 6.5,
                              strokeWidth: 4.5,
                              strokeColor: Color(0xFF0A0D1E),
                              gradientColors: [
                                Color(0xFFFFFFFF),
                                Color(0xFFFFF3B0),
                                PrismTheme.goldAccent,
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: const Color(0xCC111B36),
                              border: Border.all(
                                color: PrismTheme.goldAccent
                                    .withValues(alpha: 0.48),
                              ),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.0,
                                color: Color(0xFFFFECB3),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          // Diamond-Capped Tactile Progress Bar
                          SizedBox(
                            width: 236,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.centerLeft,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: TactileProgressBar(
                                    value: progress,
                                    height: 13,
                                    colors: const [
                                      Color(0xFF40E0FF),
                                      Color(0xFF2979FF),
                                      PrismTheme.goldAccent,
                                    ],
                                    borderColor: PrismTheme.goldAccent,
                                  ),
                                ),
                                Positioned(
                                  left: (224 * progress).clamp(0.0, 218.0),
                                  child: Transform.rotate(
                                    angle: pi / 4,
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(3),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFFFFFFFF),
                                            PrismTheme.goldAccent,
                                          ],
                                        ),
                                        border: Border.all(
                                          color: const Color(0xFF1A1000),
                                          width: 1.4,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: PrismTheme.goldAccent
                                                .withValues(alpha: 0.8),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          // Illustrated Tip Ribbon
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: PrismTheme.insetCard(
                                radius: 14,
                                borderColor: PrismTheme.goldAccent,
                                borderOpacity: 0.42,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const GleamSpriteIcon(
                                    spriteKey: 'compass',
                                    fallbackGlyph: GleamGlyph.compass,
                                    size: 20,
                                    fallbackColor: PrismTheme.goldAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      tip,
                                      textAlign: TextAlign.left,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white
                                            .withValues(alpha: 0.88),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashPlasmaPainter extends CustomPainter {
  const _SplashPlasmaPainter({required this.program, required this.time});

  final dynamic program;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time * 0.45)
      ..setFloat(3, 0.72)
      ..setFloat(4, 0.25)
      ..setFloat(5, 0.88)
      ..setFloat(6, 1.0);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(covariant _SplashPlasmaPainter oldDelegate) =>
      oldDelegate.time != time;
}
