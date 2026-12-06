import 'package:material_ui/material_ui.dart';

import '../../../domain/models/baby_profile.dart';
import '../theme/nurtur_colors.dart';

/// Displays the bundled 3D Pip or Miko mascot artwork in a tight rounded frame
/// with zero gap between the artwork and border in Day or Night mode.
class MascotAvatar extends StatelessWidget {
  const MascotAvatar({
    required this.mascot,
    this.size = 56,
    this.borderRadius = 18,
    super.key,
  });

  final MascotKind mascot;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final radius = BorderRadius.circular(borderRadius);
    return Container(
      width: size,
      height: size,
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: colors.line, width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          mascot.assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          semanticLabel: mascot.label,
        ),
      ),
    );
  }
}
