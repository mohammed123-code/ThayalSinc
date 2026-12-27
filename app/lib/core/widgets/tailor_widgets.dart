import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Reusable tailoring-themed UI components for Phase 1 and Phase 2+.
/// Strictly light theme: warm off-white surfaces, thin borders, zero gradients,
/// zero glass effects, zero shadows, and overflow-safe for English & Tamil.

/// Subtle running-stitch hairline divider inspired by basting thread.
class StitchDivider extends StatelessWidget {
  const StitchDivider({
    super.key,
    this.color = AppColors.border,
    this.verticalPadding = 12,
  });

  final Color color;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: SizedBox(
        height: 2,
        width: double.infinity,
        child: CustomPaint(painter: _StitchLinePainter(color: color)),
      ),
    );
  }
}

class _StitchLinePainter extends CustomPainter {
  _StitchLinePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;

    const dashWidth = 6.0;
    const dashGap = 5.0;
    double x = 0;
    final y = size.height / 2;

    while (x < size.width) {
      canvas.drawLine(
        Offset(x, y),
        Offset((x + dashWidth).clamp(0, size.width), y),
        paint,
      );
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant _StitchLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Whisper-quiet measuring-tape tick strip for subtle tailoring character.
class MeasuringTapeRule extends StatelessWidget {
  const MeasuringTapeRule({
    super.key,
    this.height = 10,
    this.color = AppColors.border,
  });

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _TapeRulePainter(color: color)),
    );
  }
}

class _TapeRulePainter extends CustomPainter {
  _TapeRulePainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    // Baseline
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      linePaint,
    );

    const step = 8.0;
    int index = 0;
    for (double x = 0; x <= size.width; x += step) {
      final tickHeight = index % 4 == 0
          ? size.height * 0.85
          : index % 2 == 0
              ? size.height * 0.55
              : size.height * 0.35;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - tickHeight),
        linePaint,
      );
      index++;
    }
  }

  @override
  bool shouldRepaint(covariant _TapeRulePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Standard ThaiyalSync card container: white surface, 1px border, no shadow.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.title,
    this.subtitle,
    this.trailing,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final String? title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title!,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                ],
              ),
              const StitchDivider(verticalPadding: 14),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Clean, overflow-safe status or role badge with thin border.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.icon,
    this.color = AppColors.textSecondary,
    this.backgroundColor = AppColors.background,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              softWrap: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// ThaiyalSync wordmark + tagline header for Login, Home, and Sidebar.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    required this.isTamil,
    this.titleSize = 26,
    this.showIcon = true,
    this.showTagline = true,
  });

  final bool isTamil;
  final double titleSize;
  final bool showIcon;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showIcon) ...[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.maroonTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.straighten_outlined,
                  size: 20,
                  color: AppColors.maroon,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                'ThaiyalSync',
                style: TextStyle(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: AppColors.maroon,
                ),
              ),
            ),
          ],
        ),
        if (showTagline) ...[
          const SizedBox(height: 6),
          Text(
            isTamil
                ? 'ஒருமுறை அளவிடுங்கள், எப்போதும் தையுங்கள்.'
                : 'Measure once, stitch always.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Framed container for original tailoring images with thin border and fallback.
class TailorImageFrame extends StatelessWidget {
  const TailorImageFrame({
    super.key,
    required this.assetPath,
    required this.semanticLabel,
    this.height = 180,
    this.fit = BoxFit.cover,
  });

  final String assetPath;
  final String semanticLabel;
  final double height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Image.asset(
          assetPath,
          fit: fit,
          semanticLabel: semanticLabel,
          errorBuilder: (_, __, ___) => const Center(
            child: Icon(
              Icons.checkroom_outlined,
              size: 40,
              color: AppColors.maroon,
            ),
          ),
        ),
      ),
    );
  }
}

/// Original outlined sewing machine icon matching Material outlined icons.
class SewingMachineIcon extends StatelessWidget {
  const SewingMachineIcon({
    super.key,
    this.size = 24,
    this.color = AppColors.textSecondary,
    this.filled = false,
  });

  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SewingMachineIconPainter(color: color, filled: filled),
      ),
    );
  }
}

class _SewingMachineIconPainter extends CustomPainter {
  _SewingMachineIconPainter({required this.color, required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.08).clamp(1.4, 2.6)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Machine body: base bed + upright pillar + horizontal arm
    final body = Path()
      ..moveTo(w * 0.14, h * 0.78)
      ..lineTo(w * 0.86, h * 0.78)
      ..lineTo(w * 0.86, h * 0.66)
      ..lineTo(w * 0.74, h * 0.66)
      ..lineTo(w * 0.74, h * 0.34)
      ..lineTo(w * 0.24, h * 0.34)
      ..lineTo(w * 0.24, h * 0.50)
      ..lineTo(w * 0.36, h * 0.50)
      ..lineTo(w * 0.36, h * 0.44)
      ..lineTo(w * 0.60, h * 0.44)
      ..lineTo(w * 0.60, h * 0.66)
      ..lineTo(w * 0.14, h * 0.66)
      ..close();

    if (filled) {
      canvas.drawPath(
        body,
        Paint()
          ..color = color.withValues(alpha: 0.18)
          ..style = PaintingStyle.fill,
      );
    }
    canvas.drawPath(body, stroke);

    // Needle
    canvas.drawLine(
      Offset(w * 0.30, h * 0.50),
      Offset(w * 0.30, h * 0.63),
      stroke,
    );

    // Spool on top
    canvas.drawLine(
      Offset(w * 0.66, h * 0.22),
      Offset(w * 0.66, h * 0.34),
      stroke,
    );
    canvas.drawLine(
      Offset(w * 0.60, h * 0.22),
      Offset(w * 0.72, h * 0.22),
      stroke,
    );

    // Handwheel on right
    canvas.drawCircle(Offset(w * 0.82, h * 0.44), w * 0.08, stroke);
  }

  @override
  bool shouldRepaint(covariant _SewingMachineIconPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.filled != filled;
}

/// Short, original sewing-machine & stitch illustration banner (60px high).
class SewingMachineBanner extends StatelessWidget {
  const SewingMachineBanner({
    super.key,
    this.height = 60,
    this.caption,
  });

  final double height;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const SewingMachineIcon(
            size: 34,
            color: AppColors.maroon,
            filled: true,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption != null) ...[
                  Text(
                    caption!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.maroonDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                const SizedBox(
                  height: 2,
                  child: StitchDivider(
                    color: AppColors.maroon,
                    verticalPadding: 0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
