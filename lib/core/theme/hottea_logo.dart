import 'package:flutter/material.dart';
import 'glass_theme.dart';

/// The official HotTea logo widget.
///
/// Renders the clean teacup vector geometry with anti-aliasing on all displays.
class HotTeaLogo extends StatelessWidget {
  /// The width and height of the square logo bounds.
  final double size;

  /// The stroke color of the logo. Defaults to the brand warm tea tone.
  final Color? color;

  /// Stroke width multiplier. Base is 2.0 on a 24x24 coordinate grid.
  final double strokeWidth;

  const HotTeaLogo({
    super.key,
    this.size = 24.0,
    this.color,
    this.strokeWidth = 1.9,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final effectiveColor = color ?? palette.accent;

    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HotTeaLogoPainter(
          color: effectiveColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _HotTeaLogoPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  _HotTeaLogoPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth * scale
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.save();
    canvas.scale(scale, scale);

    // 1. Teacup Body
    final bodyPath = Path()
      ..moveTo(2, 8)
      ..lineTo(18, 8)
      ..lineTo(18, 17)
      ..arcToPoint(
        const Offset(14, 21),
        radius: const Radius.circular(4),
        clockwise: true,
      )
      ..lineTo(6, 21)
      ..arcToPoint(
        const Offset(2, 17),
        radius: const Radius.circular(4),
        clockwise: true,
      )
      ..close();
    canvas.drawPath(bodyPath, paint);

    // 2. Teacup Handle
    final handlePath = Path()
      ..moveTo(18, 8)
      ..lineTo(19, 8)
      ..arcToPoint(
        const Offset(19, 16),
        radius: const Radius.circular(4),
        clockwise: true,
      )
      ..lineTo(18, 16);
    canvas.drawPath(handlePath, paint);

    // 3. Steam Lines
    canvas.drawLine(const Offset(6, 1.5), const Offset(6, 4.2), paint);
    canvas.drawLine(const Offset(10, 1.0), const Offset(10, 4.2), paint);
    canvas.drawLine(const Offset(14, 1.5), const Offset(14, 4.2), paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HotTeaLogoPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Minimal, borderless brand mark combining the HotTea logo and wordmark.
class HotTeaBrandBadge extends StatelessWidget {
  final double logoSize;
  final double fontSize;
  final bool showBadge;
  final VoidCallback? onTap;

  const HotTeaBrandBadge({
    super.key,
    this.logoSize = 16.0,
    this.fontSize = 13.0,
    this.showBadge = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = GlassTheme.of(context);
    final badge = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HotTeaLogo(size: logoSize),
          const SizedBox(width: 6),
          Text(
            'HotTea',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: fontSize,
              letterSpacing: -0.25,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(GlassTheme.radiusSm),
        child: badge,
      );
    }
    return badge;
  }
}
