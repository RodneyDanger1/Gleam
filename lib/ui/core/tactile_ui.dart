import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/services/haptic_service.dart';
import 'gleam_brand_widgets.dart';
import 'theme.dart';
import 'visual_assets.dart';

enum TactileTone {
  emerald,
  royalGold,
  sapphire,
  amethyst,
  crimson,
  slate,
}

/// Crisp double-pass game display text (dark stroke halo + bright gradient/solid face)
/// mirroring billion-dollar casual mobile UI readability over rich artwork.
class GleamStrokeText extends StatelessWidget {
  const GleamStrokeText(
    this.text, {
    super.key,
    this.fontSize = 15,
    this.fontFamily = PrismTheme.bodyFont,
    this.fontWeight = FontWeight.w900,
    this.fillColor = Colors.white,
    this.gradientColors,
    this.strokeColor = const Color(0xFF0A0E22),
    this.strokeWidth = 3.0,
    this.letterSpacing = 0.4,
    this.textAlign = TextAlign.center,
    this.maxLines = 1,
    this.tabular = false,
  });

  final String text;
  final double fontSize;
  final String fontFamily;
  final FontWeight fontWeight;
  final Color fillColor;
  final List<Color>? gradientColors;
  final Color strokeColor;
  final double strokeWidth;
  final double letterSpacing;
  final TextAlign textAlign;
  final int maxLines;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: 1.12,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );

    final strokeStyle = baseStyle.copyWith(
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round
        ..color = strokeColor,
    );

    final fillText = Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
      style: baseStyle.copyWith(
        color: fillColor,
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.45),
            offset: const Offset(0, 2),
            blurRadius: 3,
          ),
        ],
      ),
    );

    final Widget styledFill = gradientColors == null
        ? fillText
        : ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors!,
            ).createShader(bounds),
            child: fillText,
          );

    return CustomPaint(
      painter: _StrokeTextPainter(
        text: text,
        style: strokeStyle,
        textAlign: textAlign,
        maxLines: maxLines,
        textScaler: MediaQuery.textScalerOf(context),
      ),
      child: styledFill,
    );
  }
}

class _StrokeTextPainter extends CustomPainter {
  const _StrokeTextPainter({
    required this.text,
    required this.style,
    required this.textAlign,
    required this.maxLines,
    required this.textScaler,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final int maxLines;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || text.isEmpty) return;
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '\u2026',
      textScaler: textScaler,
    )..layout(minWidth: size.width, maxWidth: size.width);
    tp.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(covariant _StrokeTextPainter oldDelegate) =>
      oldDelegate.text != text ||
      oldDelegate.style != style ||
      oldDelegate.textAlign != textAlign ||
      oldDelegate.maxLines != maxLines ||
      oldDelegate.textScaler != textScaler;
}

/// Tactile 3D extruded casual-game button with physical bottom lip, top specular sheen,
/// optional Kenney CC0 9-slice gloss texture overlay, and spring press-down travel.
class TactileButton extends StatefulWidget {
  const TactileButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.tone = TactileTone.emerald,
    this.height = 46,
    this.radius = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.lipHeight = 5.0,
    this.enabled = true,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final TactileTone tone;
  final double height;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double lipHeight;
  final bool enabled;

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton> {
  bool _pressed = false;

  bool get _isInteractive => widget.enabled && widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final p = _paletteFor(widget.tone, _isInteractive);
    final travel = _pressed && _isInteractive ? 3.0 : 0.0;
    final lip = _isInteractive ? (widget.lipHeight - travel) : 2.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _isInteractive ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: () {
        if (_pressed) setState(() => _pressed = false);
      },
      onTapUp: _isInteractive
          ? (_) {
              setState(() => _pressed = false);
              HapticService.playUiSelection();
              widget.onPressed?.call();
            }
          : null,
      child: AnimatedScale(
        scale: _pressed && _isInteractive ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 80),
        curve: Curves.easeOut,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final hasBoundedW = constraints.hasBoundedWidth;
            final faceHeight = (widget.height - travel - lip) < 1.0
                ? 1.0
                : (widget.height - travel - lip);

            return SizedBox(
              width: hasBoundedW ? constraints.maxWidth : null,
              height: widget.height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Bottom 3D Extruded Lip
                  Positioned.fill(
                    top: travel + 2,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(widget.radius),
                        color: p.lip,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.52),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                          if (_isInteractive)
                            BoxShadow(
                              color: p.glow.withValues(alpha: 0.28),
                              blurRadius: 12,
                              offset: const Offset(0, 2),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // Non-positioned Main Top Glossy Face (provides intrinsic size to Stack)
                  Padding(
                    padding: EdgeInsets.only(top: travel, bottom: lip),
                    child: SizedBox(
                      width: hasBoundedW ? constraints.maxWidth : null,
                      height: faceHeight,
                      child: Container(
                        padding: widget.padding,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(widget.radius),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [p.top, p.bottom],
                          ),
                          border: Border.all(
                            color: p.rim,
                            width: 1.8,
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // Optional Kenney CC0 9-slice sheen texture scaled cleanly
                            if (_isInteractive && p.kenneyKey != null)
                              Positioned.fill(
                                child: Opacity(
                                  opacity: 0.22,
                                  child: CustomPaint(
                                    painter: _KenneyButtonOverlayPainter(
                                      spriteKey: p.kenneyKey!,
                                    ),
                                  ),
                                ),
                              ),
                            // Specular top crescent highlight
                            Positioned(
                              left: 4,
                              right: 4,
                              top: 2,
                              height: 6,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(widget.radius),
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white.withValues(
                                        alpha: _isInteractive ? 0.42 : 0.14,
                                      ),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Center(
                              widthFactor: hasBoundedW ? null : 1.0,
                              child: DefaultTextStyle.merge(
                                style: TextStyle(
                                  fontFamily: PrismTheme.bodyFont,
                                  fontWeight: FontWeight.w900,
                                  color: _isInteractive
                                      ? p.inkColor
                                      : Colors.white.withValues(alpha: 0.45),
                                ),
                                child: widget.child,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  static _TactilePalette _paletteFor(TactileTone tone, bool enabled) {
    if (!enabled) {
      return const _TactilePalette(
        top: Color(0xFF39435F),
        bottom: Color(0xFF232A3E),
        lip: Color(0xFF141826),
        rim: Color(0x448FA3C8),
        glow: Colors.transparent,
        inkColor: Colors.white54,
        kenneyKey: null,
      );
    }
    return switch (tone) {
      TactileTone.emerald => const _TactilePalette(
          top: Color(0xFF53F284),
          bottom: Color(0xFF0AA84F),
          lip: Color(0xFF04662D),
          rim: Color(0xFFB9FFC9),
          glow: Color(0xFF2AF578),
          inkColor: Colors.white,
          kenneyKey: 'btn_green',
        ),
      TactileTone.royalGold => const _TactilePalette(
          top: Color(0xFFFFEE85),
          bottom: Color(0xFFE69300),
          lip: Color(0xFF8C5200),
          rim: Color(0xFFFFF8C4),
          glow: Color(0xFFFFC400),
          inkColor: Color(0xFF2E1700),
          kenneyKey: 'btn_yellow',
        ),
      TactileTone.sapphire => const _TactilePalette(
          top: Color(0xFF47C8FF),
          bottom: Color(0xFF196AE8),
          lip: Color(0xFF0C3B8E),
          rim: Color(0xFFBCEBFF),
          glow: Color(0xFF40C4FF),
          inkColor: Colors.white,
          kenneyKey: 'btn_blue',
        ),
      TactileTone.amethyst => const _TactilePalette(
          top: Color(0xFFE685FF),
          bottom: Color(0xFF7B26E8),
          lip: Color(0xFF450E8E),
          rim: Color(0xFFF6C4FF),
          glow: Color(0xFFD500F9),
          inkColor: Colors.white,
          kenneyKey: null,
        ),
      TactileTone.crimson => const _TactilePalette(
          top: Color(0xFFFF7A7A),
          bottom: Color(0xFFD51E2E),
          lip: Color(0xFF7A0914),
          rim: Color(0xFFFFC7CB),
          glow: Color(0xFFFF5252),
          inkColor: Colors.white,
          kenneyKey: 'btn_red',
        ),
      TactileTone.slate => const _TactilePalette(
          top: Color(0xFF314473),
          bottom: Color(0xFF192547),
          lip: Color(0xFF0B1126),
          rim: Color(0xFF7C95C9),
          glow: Color(0xFF40E0FF),
          inkColor: Colors.white,
          kenneyKey: 'btn_grey',
        ),
    };
  }
}

class _TactilePalette {
  const _TactilePalette({
    required this.top,
    required this.bottom,
    required this.lip,
    required this.rim,
    required this.glow,
    required this.inkColor,
    required this.kenneyKey,
  });

  final Color top;
  final Color bottom;
  final Color lip;
  final Color rim;
  final Color glow;
  final Color inkColor;
  final String? kenneyKey;
}

class _KenneyButtonOverlayPainter extends CustomPainter {
  _KenneyButtonOverlayPainter({required this.spriteKey})
      : super(repaint: VisualAssets.instance.readyNotifier);

  final String spriteKey;

  @override
  void paint(Canvas canvas, Size size) {
    final img = VisualAssets.instance.kenneySprite(spriteKey);
    if (img == null || size.width <= 12 || size.height <= 12) return;
    const scaleFactor = 3.5;
    final scaledW = size.width * scaleFactor;
    final scaledH = size.height * scaleFactor;
    if (scaledW < 88 || scaledH < 64) return;
    final cw = img.width.toDouble();
    final ch = img.height.toDouble();
    if (cw < 16 || ch < 16) return;
    final centerSlice = Rect.fromLTWH(
      cw * 0.12,
      ch * 0.25,
      cw * 0.76,
      ch * 0.48,
    );
    canvas.save();
    canvas.scale(1.0 / scaleFactor, 1.0 / scaleFactor);
    canvas.drawImageNine(
      img,
      centerSlice,
      Rect.fromLTWH(0, 0, scaledW, scaledH),
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _KenneyButtonOverlayPainter oldDelegate) =>
      oldDelegate.spriteKey != spriteKey;
}

/// Spherical glossy 3D icon button (for top/border menus, Help ?, Boosters, Hint).
class TactileIconMedallion extends StatelessWidget {
  const TactileIconMedallion({
    super.key,
    required this.onTap,
    required this.child,
    this.size = 40,
    this.tone = TactileTone.slate,
    this.badgeText,
    this.badgeColor = const Color(0xFFFF3D00),
    this.tooltip,
    this.highlighted = false,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double size;
  final TactileTone tone;
  final String? badgeText;
  final Color badgeColor;
  final String? tooltip;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = _TactileButtonState._paletteFor(tone, onTap != null);
    final btn = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticService.playUiSelection();
              onTap!();
            },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.top, p.bottom],
              ),
              border: Border.all(
                color: highlighted ? PrismTheme.goldAccent : p.rim,
                width: highlighted ? 2.4 : 1.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: p.lip,
                  offset: const Offset(0, 3),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.52),
                  offset: const Offset(0, 5),
                  blurRadius: 8,
                ),
                if (highlighted)
                  BoxShadow(
                    color: PrismTheme.goldAccent.withValues(alpha: 0.45),
                    blurRadius: 12,
                  ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ValueListenableBuilder<int>(
                    valueListenable: VisualAssets.instance.readyNotifier,
                    builder: (_, _, _) {
                      final colorKey = switch (tone) {
                        TactileTone.emerald => 'green',
                        TactileTone.royalGold => 'yellow',
                        TactileTone.sapphire => 'blue',
                        TactileTone.crimson => 'red',
                        _ => 'grey',
                      };
                      final img = VisualAssets.instance.kenneyRoundButton(colorKey);
                      if (img == null) return const SizedBox.shrink();
                      return Opacity(
                        opacity: 0.24,
                        child: ClipOval(
                          child: RawImage(image: img, fit: BoxFit.cover),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  left: size * 0.16,
                  right: size * 0.16,
                  top: 3,
                  height: size * 0.24,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(size),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withValues(alpha: 0.48),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
                Center(child: child),
              ],
            ),
          ),
          if (badgeText != null && badgeText!.isNotEmpty)
            Positioned(
              right: -5,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: badgeColor,
                  border: Border.all(color: Colors.white, width: 1.3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 4),
                  ],
                ),
                child: Text(
                  badgeText!,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: btn) : btn;
  }
}

/// Signature glossy ruby-red close medallion rendering the bundled Kenney
/// `button_red_close.png` sculpted orb (with vector fallback) while keeping an
/// invisible 1x1 `Icons.close_rounded` anchor for widget test finder safety.
class TactileCloseButton extends StatelessWidget {
  const TactileCloseButton({
    super.key,
    required this.onClose,
    this.size = 34,
  });

  final VoidCallback onClose;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallbackPalette =
        _TactileButtonState._paletteFor(TactileTone.crimson, true);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticService.playUiSelection();
        onClose();
      },
      child: Tooltip(
        message: 'Close',
        child: SizedBox(
          width: size,
          height: size,
          child: ValueListenableBuilder<int>(
            valueListenable: VisualAssets.instance.readyNotifier,
            builder: (_, _, _) {
              final closeSprite = VisualAssets.instance.buttonRedClose;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (closeSprite != null)
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.52),
                            offset: const Offset(0, 4),
                            blurRadius: 7,
                          ),
                        ],
                      ),
                      child: RawImage(
                        image: closeSprite,
                        width: size,
                        height: size,
                        fit: BoxFit.contain,
                      ),
                    )
                  else
                    Container(
                      width: size,
                      height: size,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [fallbackPalette.top, fallbackPalette.bottom],
                        ),
                        border: Border.all(
                          color: fallbackPalette.rim,
                          width: 1.8,
                        ),
                      ),
                      child: CustomPaint(
                        size: Size.square(size * 0.44),
                        painter: _VectorCloseXpainter(),
                      ),
                    ),
                  // Test & semantic finder preservation without visual overlap
                  const SizedBox(
                    width: 1,
                    height: 1,
                    child: Icon(
                      Icons.close_rounded,
                      size: 1,
                      color: Colors.transparent,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VectorCloseXpainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.zero, Offset(size.width, size.height), p);
    canvas.drawLine(Offset(size.width, 0), Offset(0, size.height), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sculpted heraldic title ribbon banner crowning modals & screen headers.
class OrnateRibbonBanner extends StatelessWidget {
  const OrnateRibbonBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.accentColor = PrismTheme.goldAccent,
    this.leading,
    this.fontSize = 16,
    this.shimmer = false,
  });

  final String title;
  final String? subtitle;
  final Color accentColor;
  final Widget? leading;
  final double fontSize;
  final bool shimmer;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF3950A1),
            Color(0xFF1A285E),
            Color(0xFF0E173A),
          ],
        ),
        border: Border.all(color: accentColor, width: 2.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            offset: const Offset(0, 4),
            blurRadius: 10,
          ),
          BoxShadow(
            color: accentColor.withValues(alpha: 0.25),
            blurRadius: 14,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _KenneyBannerOverlayPainter(),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    GleamStrokeText(
                      title,
                      fontSize: fontSize,
                      fontFamily: PrismTheme.displayFont,
                      letterSpacing: 1.0,
                      gradientColors: const [
                        Color(0xFFFFFFFF),
                        Color(0xFFFFE57F),
                      ],
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: accentColor,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (!shimmer) return content;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: GleamShaderShimmerOverlay(
        color: accentColor,
        child: content,
      ),
    );
  }
}

class _KenneyBannerOverlayPainter extends CustomPainter {
  _KenneyBannerOverlayPainter()
      : super(repaint: VisualAssets.instance.readyNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    final img = VisualAssets.instance.kenneySprite('banner_modern') ??
        VisualAssets.instance.kenneySprite('banner_hanging');
    if (img == null || size.width < 48 || size.height < 18) return;
    final cw = img.width.toDouble();
    final ch = img.height.toDouble();
    if (cw < 16 || ch < 12) return;
    canvas.drawImageNine(
      img,
      Rect.fromLTWH(cw * 0.25, ch * 0.25, cw * 0.50, ch * 0.50),
      Offset.zero & size,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ornate carved frame supporting 4 distinct tactile material recipes (`sanctuaryGold`,
/// `ruinsStone`, `velvetRelic`, `frostCrystal`) with docked close button and top banner.
class CarvedModalFrame extends StatelessWidget {
  const CarvedModalFrame({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.subtitle,
    this.leading,
    this.trailingPill,
    this.accentColor = PrismTheme.goldAccent,
    this.maxWidth = 480,
    this.maxHeight,
    this.lowFx = false,
    this.useSciFiBorder = false,
    this.material,
    this.closeButtonKey,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailingPill;
  final VoidCallback onClose;
  final Widget child;
  final Color accentColor;
  final double maxWidth;
  final double? maxHeight;
  final bool lowFx;
  final bool useSciFiBorder;
  final FrameMaterial? material;
  final Key? closeButtonKey;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final resolvedMaxH = maxHeight ?? (screenH - 22 < 680 ? screenH - 22 : 680);
    final resolvedMat = material ??
        (useSciFiBorder
            ? FrameMaterial.frostCrystal
            : FrameMaterial.sanctuaryGold);

    final (List<Color> shellGrad, Color innerTrim) = switch (resolvedMat) {
      FrameMaterial.sanctuaryGold => (
          const [Color(0xF6251C3D), Color(0xF8131029), Color(0xFA090818)],
          PrismTheme.goldRimLight,
        ),
      FrameMaterial.ruinsStone => (
          const [Color(0xF62B2620), Color(0xF81A1714), Color(0xFA0E0C0A)],
          const Color(0xFFE6C88C),
        ),
      FrameMaterial.velvetRelic => (
          const [Color(0xF633163B), Color(0xF81C0B26), Color(0xFA0E0515)],
          const Color(0xFFF3CEFF),
        ),
      FrameMaterial.frostCrystal => (
          const [Color(0xF5152C4E), Color(0xF80C1B33), Color(0xFA060E1D)],
          const Color(0xFFB3F2FF),
        ),
    };

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: maxWidth,
          maxHeight: resolvedMaxH,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Outer carved material shell
              PrismTheme.frostedShell(
                radius: 26,
                lowFx: lowFx,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: shellGrad,
                    ),
                    border: Border.all(color: accentColor, width: 2.3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.82),
                        blurRadius: 30,
                        offset: const Offset(0, 14),
                      ),
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.24),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _KenneyPanelBorderPainter(
                              accentColor: innerTrim,
                              material: resolvedMat,
                            ),
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 24, 52, 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: OrnateRibbonBanner(
                                    title: title,
                                    subtitle: subtitle,
                                    accentColor: accentColor,
                                    leading: leading,
                                    shimmer: !lowFx,
                                  ),
                                ),
                                if (trailingPill != null) ...[
                                  const SizedBox(width: 8),
                                  trailingPill!,
                                ],
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: GleamDivider(
                              height: 8,
                              gold: resolvedMat != FrameMaterial.frostCrystal,
                            ),
                          ),
                          Flexible(child: child),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              // Docked Glossy Red Close X Medallion
              Positioned(
                right: 10,
                top: 10,
                child: TactileCloseButton(
                  key: closeButtonKey,
                  onClose: onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KenneyPanelBorderPainter extends CustomPainter {
  _KenneyPanelBorderPainter({
    required this.accentColor,
    required this.material,
  }) : super(repaint: VisualAssets.instance.readyNotifier);

  final Color accentColor;
  final FrameMaterial material;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 80 || size.height < 80) return;
    // Material-specific inner architectural bevel & corner filigree
    final inset = RRect.fromRectAndRadius(
      Rect.fromLTWH(5, 5, size.width - 10, size.height - 10),
      const Radius.circular(21),
    );
    canvas.drawRRect(
      inset,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = accentColor.withValues(alpha: 0.24),
    );

    final img = VisualAssets.instance.kenneySprite('gold_panel_005');
    if (img != null && material != FrameMaterial.frostCrystal) {
      final cw = img.width.toDouble();
      final ch = img.height.toDouble();
      if (cw >= 16 && ch >= 16) {
        canvas.drawImageNine(
          img,
          Rect.fromLTWH(cw * 0.24, ch * 0.24, cw * 0.52, ch * 0.52),
          Rect.fromLTWH(4, 4, size.width - 8, size.height - 8),
          Paint()
            ..color = Colors.white.withValues(
              alpha: material == FrameMaterial.ruinsStone ? 0.20 : 0.26,
            )
            ..filterQuality = FilterQuality.medium,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KenneyPanelBorderPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.material != material;
}

/// Recessed velvet resource pill with an overhanging 3D icon sprite on the left.
class JewelResourcePill extends StatelessWidget {
  const JewelResourcePill({
    super.key,
    required this.iconSpriteKey,
    this.fallbackIcon,
    this.fallbackGlyph,
    required this.value,
    this.countValue,
    this.valueSuffix = '',
    this.accentColor = PrismTheme.goldAccent,
    this.onTap,
    this.showPlus = false,
    this.compact = false,
  });

  final String? iconSpriteKey;
  final IconData? fallbackIcon;
  final GleamGlyph? fallbackGlyph;
  final String value;
  final int? countValue;
  final String valueSuffix;
  final Color accentColor;
  final VoidCallback? onTap;
  final bool showPlus;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final h = compact ? 28.0 : 32.0;

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Container(
            height: h,
            margin: EdgeInsets.only(left: compact ? 8 : 10),
            padding: EdgeInsets.fromLTRB(
              compact ? 20 : 24,
              2,
              showPlus ? 6 : (compact ? 8 : 11),
              2,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xE80A1128), Color(0xF5050814)],
              ),
              border: Border.all(
                color: accentColor.withValues(alpha: 0.72),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (countValue != null)
                  RollingCounterText(
                    value: countValue!,
                    suffix: valueSuffix,
                    fontSize: compact ? 11.5 : 13,
                    fontFamily: PrismTheme.displayFont,
                    strokeWidth: 2.5,
                  )
                else
                  GleamStrokeText(
                    value,
                    fontSize: compact ? 11.5 : 13,
                    fontFamily: PrismTheme.displayFont,
                    tabular: true,
                    strokeWidth: 2.5,
                  ),
                if (showPlus) ...[
                  const SizedBox(width: 5),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFF00C853),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: const Center(
                      child: GleamVectorIcon(
                        GleamGlyph.plus,
                        size: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Overhanging 3D Icon Badge listening on VisualAssets readiness
          Positioned(
            left: 0,
            child: ValueListenableBuilder<int>(
              valueListenable: VisualAssets.instance.readyNotifier,
              builder: (_, _, _) {
                final iconImg = iconSpriteKey != null
                    ? VisualAssets.instance.resolveAny(iconSpriteKey!)
                    : null;
                if (iconImg != null) {
                  return SizedBox(
                    width: compact ? 25 : 29,
                    height: compact ? 25 : 29,
                    child: RawImage(image: iconImg, fit: BoxFit.contain),
                  );
                }
                return Container(
                  width: compact ? 24 : 27,
                  height: compact ? 24 : 27,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accentColor,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  child: Center(
                    child: GleamVectorIcon(
                      fallbackGlyph ?? GleamGlyph.sparkles,
                      size: compact ? 13 : 15,
                      color: const Color(0xFF10172C),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Chunky 3D tab switcher for multi-tab modals (`Gleam Hub`, `Help Codex`, `Social`).
class TactileTabBar extends StatelessWidget {
  const TactileTabBar({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: const Color(0xCC060A18),
        border: Border.all(
          color: PrismTheme.goldAccent.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < labels.length - 1 ? 4 : 0),
                child: TactileButton(
                  onPressed: () => onSelect(i),
                  tone: selectedIndex == i
                      ? TactileTone.royalGold
                      : TactileTone.slate,
                  height: 36,
                  radius: 12,
                  lipHeight: selectedIndex == i ? 4.0 : 2.0,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: selectedIndex == i
                            ? const Color(0xFF2E1700)
                            : Colors.white70,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tactile beveled liquid progress meter backed by Kenney 9-slice adventure bar sprites.
class TactileProgressBar extends StatelessWidget {
  const TactileProgressBar({
    super.key,
    required this.value,
    this.height = 10,
    this.colors = const [Color(0xFF40E0FF), Color(0xFF2979FF)],
    this.borderColor = PrismTheme.goldAccent,
    this.green = false,
    this.milestones = const [],
  });

  final double value;
  final double height;
  final List<Color> colors;
  final Color borderColor;
  final bool green;
  final List<double> milestones;

  @override
  Widget build(BuildContext context) {
    final ratio = value.clamp(0.0, 1.0);
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height),
        color: const Color(0xE0060A18),
        border: Border.all(
          color: borderColor.withValues(alpha: 0.65),
          width: 1.3,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ValueListenableBuilder<int>(
        valueListenable: VisualAssets.instance.readyNotifier,
        builder: (_, _, _) {
          final isEmerald = green ||
              (colors.isNotEmpty &&
                  colors.first.g > colors.first.b &&
                  colors.first.g > 0.6);
          final fillTex = VisualAssets.instance.kenneyProgressFill(green: isEmerald);
          final borderTex =
              VisualAssets.instance.kenneyProgressBorder(green: isEmerald);
          return Stack(
            children: [
              FractionallySizedBox(
                widthFactor: ratio,
                alignment: Alignment.centerLeft,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(height),
                        gradient: LinearGradient(colors: colors),
                      ),
                    ),
                    if (fillTex != null)
                      Opacity(
                        opacity: 0.35,
                        child: RawImage(image: fillTex, fit: BoxFit.fill),
                      ),
                  ],
                ),
              ),
              if (borderTex != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.25,
                      child: RawImage(image: borderTex, fit: BoxFit.fill),
                    ),
                  ),
                ),
              Positioned(
                left: 3,
                right: 3,
                top: 1.5,
                height: height * 0.28,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(height),
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
              ),
              for (final m in milestones)
                if (m > 0.05 && m < 0.98)
                  Align(
                    alignment: Alignment(m * 2.0 - 1.0, 0),
                    child: Container(
                      width: 1.5,
                      height: height * 0.72,
                      color: ratio >= m
                          ? Colors.white.withValues(alpha: 0.7)
                          : Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Convenience sprite icon widget that paints preloaded 3D UI assets cleanly
/// or degrades gracefully to custom vector bevels in headless unit tests.
class GleamSpriteIcon extends StatelessWidget {
  const GleamSpriteIcon({
    super.key,
    required this.spriteKey,
    this.fallbackIcon,
    this.fallbackGlyph,
    this.size = 24,
    this.fallbackColor = PrismTheme.goldAccent,
    this.isBoardProp = false,
  });

  final String spriteKey;
  final IconData? fallbackIcon;
  final GleamGlyph? fallbackGlyph;
  final double size;
  final Color fallbackColor;
  final bool isBoardProp;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: VisualAssets.instance.readyNotifier,
      builder: (_, _, _) {
        final img = isBoardProp
            ? VisualAssets.instance.boardTile(spriteKey) ??
                VisualAssets.instance.propSprite(spriteKey) ??
                VisualAssets.instance.landmarkSprite(spriteKey) ??
                VisualAssets.instance.resolveAny(spriteKey)
            : VisualAssets.instance.resolveAny(spriteKey);

        if (img != null) {
          return SizedBox(
            width: size,
            height: size,
            child: RawImage(image: img, fit: BoxFit.contain),
          );
        }
        return GleamVectorIcon(
          fallbackGlyph ?? GleamGlyph.sparkles,
          size: size * 0.82,
          color: fallbackColor,
        );
      },
    );
  }
}

/// Smooth rolling odometer text counter with crisp dark stroke halo & tabular digits.
class RollingCounterText extends StatelessWidget {
  const RollingCounterText({
    super.key,
    required this.value,
    this.fontSize = 14,
    this.fontFamily = PrismTheme.displayFont,
    this.strokeWidth = 2.6,
    this.prefix = '',
    this.suffix = '',
    this.fillColor = Colors.white,
    this.gradientColors,
  });

  final int value;
  final double fontSize;
  final String fontFamily;
  final double strokeWidth;
  final String prefix;
  final String suffix;
  final Color fillColor;
  final List<Color>? gradientColors;

  static String _fmt(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (_, animatedValue, _) => GleamStrokeText(
        '$prefix${_fmt(animatedValue.round())}$suffix',
        fontSize: fontSize,
        fontFamily: fontFamily,
        tabular: true,
        strokeWidth: strokeWidth,
        fillColor: fillColor,
        gradientColors: gradientColors,
      ),
    );
  }
}

class _FlyingParticle {
  _FlyingParticle({
    required this.ctrl,
    required this.start,
    required this.ctrlPt,
    required this.end,
    required this.spriteKey,
    required this.fallbackGlyph,
    required this.color,
    required this.size,
  });

  final AnimationController ctrl;
  final Offset start;
  final Offset ctrlPt;
  final Offset end;
  final String spriteKey;
  final GleamGlyph fallbackGlyph;
  final Color color;
  final double size;
}

/// Finite single-shot Bezier flying reward particle overlay for Coins, Shards & Dice.
class FlyingRewardOverlay extends StatefulWidget {
  const FlyingRewardOverlay({super.key, required this.child});

  final Widget child;

  static FlyingRewardOverlayState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<FlyingRewardOverlayState>();

  @override
  State<FlyingRewardOverlay> createState() => FlyingRewardOverlayState();
}

class FlyingRewardOverlayState extends State<FlyingRewardOverlay>
    with TickerProviderStateMixin {
  final List<_FlyingParticle> _particles = [];

  void launchBetweenKeys({
    required GlobalKey fromKey,
    required GlobalKey toKey,
    String spriteKey = 'coin',
    GleamGlyph fallbackGlyph = GleamGlyph.sparkles,
    Color color = PrismTheme.goldAccent,
    int count = 5,
  }) {
    final rootBox = context.findRenderObject() as RenderBox?;
    final fromBox = fromKey.currentContext?.findRenderObject() as RenderBox?;
    final toBox = toKey.currentContext?.findRenderObject() as RenderBox?;
    if (rootBox == null || fromBox == null || toBox == null) return;
    final start = rootBox.globalToLocal(
      fromBox.localToGlobal(fromBox.size.center(Offset.zero)),
    );
    final end = rootBox.globalToLocal(
      toBox.localToGlobal(toBox.size.center(Offset.zero)),
    );
    launchBurst(
      from: start,
      to: end,
      spriteKey: spriteKey,
      fallbackGlyph: fallbackGlyph,
      color: color,
      count: count,
    );
  }

  void launchBurst({
    required Offset from,
    required Offset to,
    String spriteKey = 'coin',
    GleamGlyph fallbackGlyph = GleamGlyph.sparkles,
    Color color = PrismTheme.goldAccent,
    int count = 5,
  }) {
    if (!mounted) return;
    final clampedCount = count < 1 ? 1 : (count > 8 ? 8 : count);
    final mid = Offset.lerp(from, to, 0.45)!;
    for (var i = 0; i < clampedCount; i++) {
      final ctrl = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 460 + i * 55),
      );
      final fan = (i - (clampedCount - 1) / 2.0) * 28.0;
      final particle = _FlyingParticle(
        ctrl: ctrl,
        start: from,
        ctrlPt: mid + Offset(fan, -54.0 - (i % 2) * 18.0),
        end: to,
        spriteKey: spriteKey,
        fallbackGlyph: fallbackGlyph,
        color: color,
        size: 22.0,
      );
      _particles.add(particle);
      ctrl.addStatusListener((status) {
        if (status == AnimationStatus.completed ||
            status == AnimationStatus.dismissed) {
          _particles.remove(particle);
          ctrl.dispose();
          if (mounted) setState(() {});
        }
      });
      ctrl.forward();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final p in List<_FlyingParticle>.of(_particles)) {
      p.ctrl.dispose();
    }
    _particles.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_particles.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: Stack(
                children: [
                  for (final p in _particles)
                    AnimatedBuilder(
                      animation: p.ctrl,
                      builder: (_, _) {
                        final t = Curves.easeInOutCubic.transform(p.ctrl.value);
                        final inv = 1.0 - t;
                        final x = inv * inv * p.start.dx +
                            2 * inv * t * p.ctrlPt.dx +
                            t * t * p.end.dx;
                        final y = inv * inv * p.start.dy +
                            2 * inv * t * p.ctrlPt.dy +
                            t * t * p.end.dy;
                        final scale =
                            t > 0.8 ? (1.0 - (t - 0.8) / 0.2) * 0.6 + 0.4 : 1.0;
                        return Positioned(
                          left: x - p.size * 0.5,
                          top: y - p.size * 0.5,
                          child: Transform.scale(
                            scale: scale,
                            child: GleamSpriteIcon(
                              spriteKey: p.spriteKey,
                              fallbackGlyph: p.fallbackGlyph,
                              fallbackColor: p.color,
                              size: p.size,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Ornate Kenney filigree divider replacing flat 1px dividers inside modals.
class GleamDivider extends StatelessWidget {
  const GleamDivider({
    super.key,
    this.gold = true,
    this.height = 10,
    this.variant = 3,
  });

  final bool gold;
  final double height;
  final int variant;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ValueListenableBuilder<int>(
        valueListenable: VisualAssets.instance.readyNotifier,
        builder: (_, _, _) {
          final img = VisualAssets.instance.kenneyDivider(
            gold: gold,
            variant: variant,
          );
          if (img != null) {
            return Opacity(
              opacity: 0.72,
              child: RawImage(image: img, fit: BoxFit.contain),
            );
          }
          return Center(
            child: Container(
              height: 1.4,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    (gold ? PrismTheme.goldAccent : PrismTheme.cyanGlow)
                        .withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Animated diagonal specular sweep backed by `shaders/shimmer.frag`
/// with a cached FragmentShader cleanly disposed in State.dispose().
class GleamShaderShimmerOverlay extends StatefulWidget {
  const GleamShaderShimmerOverlay({
    super.key,
    required this.child,
    this.color = PrismTheme.goldAccent,
    this.speed = 0.85,
    this.width = 0.34,
    this.lowFx = false,
  });

  final Widget child;
  final Color color;
  final double speed;
  final double width;
  final bool lowFx;

  @override
  State<GleamShaderShimmerOverlay> createState() =>
      _GleamShaderShimmerOverlayState();
}

class _GleamShaderShimmerOverlayState extends State<GleamShaderShimmerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  dynamic _cachedShader;
  dynamic _cachedProgram;
  bool _disableAnimations = false;

  bool get _shouldAnimate =>
      !widget.lowFx &&
      !_disableAnimations &&
      VisualAssets.instance.shimmerProgram != null;

  void _syncTicker() {
    if (!mounted) return;
    if (_shouldAnimate) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else if (_ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
    VisualAssets.instance.readyNotifier.addListener(_syncTicker);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant GleamShaderShimmerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lowFx != oldWidget.lowFx) {
      _syncTicker();
    }
  }

  @override
  void dispose() {
    VisualAssets.instance.readyNotifier.removeListener(_syncTicker);
    try {
      _cachedShader?.dispose();
    } catch (_) {}
    _cachedShader = null;
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lowFx || _disableAnimations) return widget.child;
    return ValueListenableBuilder<int>(
      valueListenable: VisualAssets.instance.readyNotifier,
      builder: (_, _, _) {
        final prog = VisualAssets.instance.shimmerProgram;
        if (prog == null) return widget.child;
        if (!identical(prog, _cachedProgram)) {
          try {
            _cachedShader?.dispose();
          } catch (_) {}
          _cachedProgram = prog;
          _cachedShader = prog.fragmentShader();
        }
        final shader = _cachedShader;
        if (shader == null) return widget.child;
        return Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, _) => CustomPaint(
                    painter: _ShimmerShaderPainter(
                      shader: shader,
                      time: _ctrl.value * 6.0,
                      color: widget.color,
                      speed: widget.speed,
                      width: widget.width,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ShimmerShaderPainter extends CustomPainter {
  const _ShimmerShaderPainter({
    required this.shader,
    required this.time,
    required this.color,
    required this.speed,
    required this.width,
  });

  final dynamic shader;
  final double time;
  final Color color;
  final double speed;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, 0.52)
      ..setFloat(4, speed)
      ..setFloat(5, color.r)
      ..setFloat(6, color.g)
      ..setFloat(7, color.b)
      ..setFloat(8, width);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(covariant _ShimmerShaderPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.color != color;
}

/// Animated iridescent holofoil card sweep backed by `shaders/holo_foil.frag`
/// with cached FragmentShader lifecycle management.
class GleamHoloFoilOverlay extends StatefulWidget {
  const GleamHoloFoilOverlay({
    super.key,
    required this.child,
    this.intensity = 0.28,
    this.lowFx = false,
  });

  final Widget child;
  final double intensity;
  final bool lowFx;

  @override
  State<GleamHoloFoilOverlay> createState() => _GleamHoloFoilOverlayState();
}

class _GleamHoloFoilOverlayState extends State<GleamHoloFoilOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  dynamic _cachedShader;
  dynamic _cachedProgram;
  bool _disableAnimations = false;

  bool get _shouldAnimate =>
      !widget.lowFx &&
      !_disableAnimations &&
      VisualAssets.instance.holoFoilProgram != null;

  void _syncTicker() {
    if (!mounted) return;
    if (_shouldAnimate) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else if (_ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    VisualAssets.instance.readyNotifier.addListener(_syncTicker);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncTicker();
  }

  @override
  void dispose() {
    VisualAssets.instance.readyNotifier.removeListener(_syncTicker);
    try {
      _cachedShader?.dispose();
    } catch (_) {}
    _cachedShader = null;
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.lowFx || _disableAnimations) return widget.child;
    return ValueListenableBuilder<int>(
      valueListenable: VisualAssets.instance.readyNotifier,
      builder: (_, _, _) {
        final prog = VisualAssets.instance.holoFoilProgram;
        if (prog == null) return widget.child;
        if (!identical(prog, _cachedProgram)) {
          try {
            _cachedShader?.dispose();
          } catch (_) {}
          _cachedProgram = prog;
          _cachedShader = prog.fragmentShader();
        }
        final shader = _cachedShader;
        if (shader == null) return widget.child;
        return Stack(
          children: [
            widget.child,
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (_, _) => CustomPaint(
                    painter: _HoloFoilShaderPainter(
                      shader: shader,
                      time: _ctrl.value * 5.0 * math.pi * 2.0,
                      intensity: widget.intensity,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HoloFoilShaderPainter extends CustomPainter {
  const _HoloFoilShaderPainter({
    required this.shader,
    required this.time,
    required this.intensity,
  });

  final dynamic shader;
  final double time;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time)
      ..setFloat(3, intensity)
      ..setFloat(4, 0.35 + 0.25 * math.sin(time * 0.5));
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = shader
        ..blendMode = BlendMode.plus,
    );
  }

  @override
  bool shouldRepaint(covariant _HoloFoilShaderPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.intensity != intensity;
}

/// Sculpted jeweled capsule switch replacing stock Flutter SwitchListTile.adaptive.
class GleamTactileSwitch extends StatelessWidget {
  const GleamTactileSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor = PrismTheme.emeraldMint,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticService.playUiSelection();
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        width: 54,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: value
                ? [
                    activeColor.withValues(alpha: 0.45),
                    const Color(0xFF0A2430),
                  ]
                : const [Color(0xFF1A223B), Color(0xFF0A0E1E)],
          ),
          border: Border.all(
            color: value ? activeColor : Colors.white24,
            width: 1.5,
          ),
          boxShadow: [
            if (value)
              BoxShadow(
                color: activeColor.withValues(alpha: 0.35),
                blurRadius: 8,
              ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: value
                        ? [
                            Color.lerp(activeColor, Colors.white, 0.42) ??
                                activeColor,
                            activeColor,
                          ]
                        : const [Color(0xFF8EA1CA), Color(0xFF475476)],
                  ),
                  border: Border.all(color: Colors.white70, width: 1.2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Custom beveled plasma volume slider with faceted crystal thumb knob.
class GleamTactileSlider extends StatelessWidget {
  const GleamTactileSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.accentColor = PrismTheme.cyanGlow,
  });

  final double value;
  final ValueChanged<double> onChanged;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = math.max(80.0, constraints.maxWidth);
        void handlePos(Offset local) {
          final next = (local.dx / w).clamp(0.0, 1.0);
          onChanged((next * 20).round() / 20.0);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => handlePos(d.localPosition),
          onHorizontalDragUpdate: (d) => handlePos(d.localPosition),
          child: SizedBox(
            height: 28,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                TactileProgressBar(
                  value: v,
                  height: 11,
                  colors: [
                    accentColor,
                    Color.lerp(accentColor, PrismTheme.goldAccent, 0.28) ??
                        accentColor,
                  ],
                  borderColor: accentColor,
                ),
                Positioned(
                  left: (v * (w - 20)).clamp(0.0, w - 20),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white,
                          accentColor,
                        ],
                      ),
                      border: Border.all(
                        color: const Color(0xFF0A1022),
                        width: 2.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.55),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
