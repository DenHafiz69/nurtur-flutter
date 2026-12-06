import 'package:material_ui/material_ui.dart';

import '../theme/nurtur_colors.dart';

/// Paints Nurtur's subtle 24px dot-grid canvas (`bg` + `bg-dots`).
class DotPatternBackground extends StatelessWidget {
  const DotPatternBackground({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return DecoratedBox(
      decoration: BoxDecoration(color: colors.bg),
      child: CustomPaint(
        painter: _DotGridPainter(dotColor: colors.bgDots),
        child: child,
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter({required this.dotColor});

  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;
    const spacing = 24.0;
    const radius = 1.4;
    for (double y = 12; y < size.height; y += spacing) {
      for (double x = 12; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor;
}
