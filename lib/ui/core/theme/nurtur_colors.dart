import 'package:material_ui/material_ui.dart';

/// Nurtur semantic color palette matching SPECS.md Section 2.
@immutable
class NurturColors extends ThemeExtension<NurturColors> {
  const NurturColors({
    required this.bg,
    required this.bgDots,
    required this.surface,
    required this.surfaceSoft,
    required this.ink,
    required this.inkSoft,
    required this.inkSoftStrong,
    required this.coral,
    required this.coralSoft,
    required this.onCoral,
    required this.peach,
    required this.butter,
    required this.sage,
    required this.sky,
    required this.lilac,
    required this.line,
    required this.danger,
    required this.timer,
    required this.toastBg,
    required this.toastFg,
  });

  final Color bg;
  final Color bgDots;
  final Color surface;
  final Color surfaceSoft;
  final Color ink;
  final Color inkSoft;
  final Color inkSoftStrong;
  final Color coral;
  final Color coralSoft;
  final Color onCoral;
  final Color peach;
  final Color butter;
  final Color sage;
  final Color sky;
  final Color lilac;
  final Color line;
  final Color danger;
  final Color timer;
  final Color toastBg;
  final Color toastFg;

  static const NurturColors day = NurturColors(
    bg: Color(0xFFFFF8F0),
    bgDots: Color(0xFFF2E3D3),
    surface: Color(0xFFFFFFFF),
    surfaceSoft: Color(0xFFFFF0E4),
    ink: Color(0xFF3D3547),
    inkSoft: Color(0xFF71697C),
    inkSoftStrong: Color(0xFF5E5668),
    coral: Color(0xFFB94A3F),
    coralSoft: Color(0xFFF8B8AA),
    onCoral: Color(0xFFFFF9F5),
    peach: Color(0xFFFFD9C7),
    butter: Color(0xFFFFE9AE),
    sage: Color(0xFFC8E8D2),
    sky: Color(0xFFCBE7F0),
    lilac: Color(0xFFE0D2F4),
    line: Color(0xFFEADCCF),
    danger: Color(0xFFA83D35),
    timer: Color(0xFFB94A3F),
    toastBg: Color(0xFF3D3547),
    toastFg: Color(0xFFFFF8F0),
  );

  static const NurturColors night = NurturColors(
    bg: Color(0xFF1A1621),
    bgDots: Color(0xFF26202E),
    surface: Color(0xFF2A2334),
    surfaceSoft: Color(0xFF342C40),
    ink: Color(0xFFF5EEE9),
    inkSoft: Color(0xFFC0B5CB),
    inkSoftStrong: Color(0xFFD5CBE0),
    coral: Color(0xFFFF9F87),
    coralSoft: Color(0xFF74453C),
    onCoral: Color(0xFF2B1411),
    peach: Color(0xFF4A2F39),
    butter: Color(0xFF57431F),
    sage: Color(0xFF294633),
    sky: Color(0xFF244252),
    lilac: Color(0xFF3B3156),
    line: Color(0xFF4B405C),
    danger: Color(0xFFFF9D90),
    timer: Color(0xFFFFC98F),
    toastBg: Color(0xFFFFC98F),
    toastFg: Color(0xFF2B1411),
  );

  @override
  NurturColors copyWith({
    Color? bg,
    Color? bgDots,
    Color? surface,
    Color? surfaceSoft,
    Color? ink,
    Color? inkSoft,
    Color? inkSoftStrong,
    Color? coral,
    Color? coralSoft,
    Color? onCoral,
    Color? peach,
    Color? butter,
    Color? sage,
    Color? sky,
    Color? lilac,
    Color? line,
    Color? danger,
    Color? timer,
    Color? toastBg,
    Color? toastFg,
  }) {
    return NurturColors(
      bg: bg ?? this.bg,
      bgDots: bgDots ?? this.bgDots,
      surface: surface ?? this.surface,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      inkSoftStrong: inkSoftStrong ?? this.inkSoftStrong,
      coral: coral ?? this.coral,
      coralSoft: coralSoft ?? this.coralSoft,
      onCoral: onCoral ?? this.onCoral,
      peach: peach ?? this.peach,
      butter: butter ?? this.butter,
      sage: sage ?? this.sage,
      sky: sky ?? this.sky,
      lilac: lilac ?? this.lilac,
      line: line ?? this.line,
      danger: danger ?? this.danger,
      timer: timer ?? this.timer,
      toastBg: toastBg ?? this.toastBg,
      toastFg: toastFg ?? this.toastFg,
    );
  }

  @override
  NurturColors lerp(ThemeExtension<NurturColors>? other, double t) {
    if (other is! NurturColors) return this;
    return NurturColors(
      bg: Color.lerp(bg, other.bg, t)!,
      bgDots: Color.lerp(bgDots, other.bgDots, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      inkSoftStrong: Color.lerp(inkSoftStrong, other.inkSoftStrong, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      coralSoft: Color.lerp(coralSoft, other.coralSoft, t)!,
      onCoral: Color.lerp(onCoral, other.onCoral, t)!,
      peach: Color.lerp(peach, other.peach, t)!,
      butter: Color.lerp(butter, other.butter, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      sky: Color.lerp(sky, other.sky, t)!,
      lilac: Color.lerp(lilac, other.lilac, t)!,
      line: Color.lerp(line, other.line, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      timer: Color.lerp(timer, other.timer, t)!,
      toastBg: Color.lerp(toastBg, other.toastBg, t)!,
      toastFg: Color.lerp(toastFg, other.toastFg, t)!,
    );
  }
}

extension NurturColorsContext on BuildContext {
  NurturColors get nurturColors =>
      Theme.of(this).extension<NurturColors>() ?? NurturColors.day;
}
