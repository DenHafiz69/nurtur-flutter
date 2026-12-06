import 'package:material_ui/material_ui.dart';

import '../../../domain/models/baby_profile.dart';
import '../theme/nurtur_colors.dart';

/// Displays the bundled 3D Pip or Miko mascot artwork in a soft rounded frame.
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: colors.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        mascot.assetPath,
        width: size,
        height: size,
        fit: BoxFit.cover,
        semanticLabel: mascot.label,
      ),
    );
  }
}
