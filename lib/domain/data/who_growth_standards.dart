import 'package:flutter/foundation.dart';

import '../models/baby_profile.dart';
import '../models/trends_models.dart';

@immutable
class WhoCurveRow {
  const WhoCurveRow({
    required this.month,
    required this.p3,
    required this.p15,
    required this.p50,
    required this.p85,
    required this.p97,
  });

  final double month;
  final double p3;
  final double p15;
  final double p50;
  final double p85;
  final double p97;
}

/// Bundled offline WHO Child Growth Standards (0–60 months) for Weight (kg),
/// Length/Height (cm), and Head Circumference (cm).
abstract final class WhoGrowthStandards {
  static List<WhoCurveRow> curveFor(BabyGender gender, GrowthMetric metric) {
    switch (metric) {
      case GrowthMetric.weight:
        return gender == BabyGender.boy ? _boyWeightKg : _girlWeightKg;
      case GrowthMetric.height:
        return gender == BabyGender.boy ? _boyHeightCm : _girlHeightCm;
      case GrowthMetric.head:
        return gender == BabyGender.boy ? _boyHeadCm : _girlHeadCm;
    }
  }

  /// Interpolates the WHO reference percentiles at an exact [ageMonths].
  static WhoCurveRow interpolate(
    BabyGender gender,
    GrowthMetric metric,
    double ageMonths,
  ) {
    final rows = curveFor(gender, metric);
    if (ageMonths <= rows.first.month) return rows.first;
    if (ageMonths >= rows.last.month) return rows.last;

    for (var i = 0; i < rows.length - 1; i++) {
      final a = rows[i];
      final b = rows[i + 1];
      if (ageMonths >= a.month && ageMonths <= b.month) {
        final t = (ageMonths - a.month) / (b.month - a.month);
        double lerp(double x, double y) => x + (y - x) * t;
        return WhoCurveRow(
          month: ageMonths,
          p3: lerp(a.p3, b.p3),
          p15: lerp(a.p15, b.p15),
          p50: lerp(a.p50, b.p50),
          p85: lerp(a.p85, b.p85),
          p97: lerp(a.p97, b.p97),
        );
      }
    }
    return rows.last;
  }

  /// Estimates an approximate percentile (1..99) for a metric measurement at
  /// [ageMonths] using piecewise linear interpolation between WHO bands.
  static double estimatePercentile({
    required BabyGender gender,
    required GrowthMetric metric,
    required double ageMonths,
    required double valueMetric,
  }) {
    final ref = interpolate(gender, metric, ageMonths);
    if (valueMetric <= ref.p3) return 2;
    if (valueMetric <= ref.p15) {
      return 3 + ((valueMetric - ref.p3) / (ref.p15 - ref.p3)) * 12;
    }
    if (valueMetric <= ref.p50) {
      return 15 + ((valueMetric - ref.p15) / (ref.p50 - ref.p15)) * 35;
    }
    if (valueMetric <= ref.p85) {
      return 50 + ((valueMetric - ref.p50) / (ref.p85 - ref.p50)) * 35;
    }
    if (valueMetric <= ref.p97) {
      return 85 + ((valueMetric - ref.p85) / (ref.p97 - ref.p85)) * 12;
    }
    return 98;
  }

  static String formatPercentileLabel(double percentile) {
    final rounded = percentile.round().clamp(1, 99);
    if (percentile <= 2.5) return '< P3';
    if (percentile >= 97.5) return '> P97';
    return 'P$rounded';
  }

  // WHO Weight-for-age (kg), Boys 0–60 months
  static const List<WhoCurveRow> _boyWeightKg = [
    WhoCurveRow(month: 0, p3: 2.5, p15: 2.9, p50: 3.3, p85: 3.9, p97: 4.3),
    WhoCurveRow(month: 1, p3: 3.4, p15: 3.9, p50: 4.5, p85: 5.1, p97: 5.7),
    WhoCurveRow(month: 2, p3: 4.4, p15: 4.9, p50: 5.6, p85: 6.3, p97: 7.0),
    WhoCurveRow(month: 3, p3: 5.1, p15: 5.7, p50: 6.4, p85: 7.2, p97: 7.9),
    WhoCurveRow(month: 4, p3: 5.6, p15: 6.2, p50: 7.0, p85: 7.8, p97: 8.6),
    WhoCurveRow(month: 6, p3: 6.4, p15: 7.1, p50: 7.9, p85: 8.8, p97: 9.7),
    WhoCurveRow(month: 9, p3: 7.2, p15: 8.0, p50: 8.9, p85: 9.9, p97: 10.9),
    WhoCurveRow(month: 12, p3: 7.8, p15: 8.6, p50: 9.6, p85: 10.8, p97: 11.8),
    WhoCurveRow(month: 18, p3: 8.9, p15: 9.8, p50: 10.9, p85: 12.2, p97: 13.5),
    WhoCurveRow(month: 24, p3: 9.8, p15: 10.8, p50: 12.2, p85: 13.6, p97: 15.1),
    WhoCurveRow(month: 36, p3: 11.4, p15: 12.7, p50: 14.3, p85: 16.2, p97: 18.0),
    WhoCurveRow(month: 48, p3: 12.9, p15: 14.4, p50: 16.3, p85: 18.6, p97: 20.9),
    WhoCurveRow(month: 60, p3: 14.3, p15: 16.0, p50: 18.3, p85: 21.0, p97: 23.8),
  ];

  // WHO Weight-for-age (kg), Girls 0–60 months
  static const List<WhoCurveRow> _girlWeightKg = [
    WhoCurveRow(month: 0, p3: 2.4, p15: 2.8, p50: 3.2, p85: 3.7, p97: 4.2),
    WhoCurveRow(month: 1, p3: 3.2, p15: 3.6, p50: 4.2, p85: 4.8, p97: 5.4),
    WhoCurveRow(month: 2, p3: 4.0, p15: 4.5, p50: 5.1, p85: 5.8, p97: 6.5),
    WhoCurveRow(month: 3, p3: 4.6, p15: 5.2, p50: 5.8, p85: 6.6, p97: 7.4),
    WhoCurveRow(month: 4, p3: 5.1, p15: 5.7, p50: 6.4, p85: 7.3, p97: 8.1),
    WhoCurveRow(month: 6, p3: 5.8, p15: 6.5, p50: 7.3, p85: 8.2, p97: 9.2),
    WhoCurveRow(month: 9, p3: 6.6, p15: 7.3, p50: 8.2, p85: 9.3, p97: 10.4),
    WhoCurveRow(month: 12, p3: 7.1, p15: 7.9, p50: 8.9, p85: 10.1, p97: 11.3),
    WhoCurveRow(month: 18, p3: 8.2, p15: 9.1, p50: 10.2, p85: 11.6, p97: 13.0),
    WhoCurveRow(month: 24, p3: 9.2, p15: 10.2, p50: 11.5, p85: 13.0, p97: 14.6),
    WhoCurveRow(month: 36, p3: 11.0, p15: 12.2, p50: 13.9, p85: 15.8, p97: 17.8),
    WhoCurveRow(month: 48, p3: 12.5, p15: 14.0, p50: 16.1, p85: 18.5, p97: 21.1),
    WhoCurveRow(month: 60, p3: 14.0, p15: 15.8, p50: 18.2, p85: 21.2, p97: 24.4),
  ];

  // WHO Length/Height-for-age (cm), Boys 0–60 months
  static const List<WhoCurveRow> _boyHeightCm = [
    WhoCurveRow(month: 0, p3: 46.3, p15: 47.9, p50: 49.9, p85: 51.8, p97: 53.4),
    WhoCurveRow(month: 1, p3: 51.1, p15: 52.8, p50: 54.7, p85: 56.7, p97: 58.4),
    WhoCurveRow(month: 2, p3: 54.7, p15: 56.4, p50: 58.4, p85: 60.4, p97: 62.2),
    WhoCurveRow(month: 3, p3: 57.6, p15: 59.4, p50: 61.4, p85: 63.5, p97: 65.3),
    WhoCurveRow(month: 4, p3: 60.0, p15: 61.8, p50: 63.9, p85: 66.0, p97: 67.8),
    WhoCurveRow(month: 6, p3: 63.6, p15: 65.5, p50: 67.6, p85: 69.8, p97: 71.6),
    WhoCurveRow(month: 9, p3: 67.7, p15: 69.7, p50: 72.0, p85: 74.2, p97: 76.2),
    WhoCurveRow(month: 12, p3: 71.3, p15: 73.4, p50: 75.7, p85: 78.1, p97: 80.2),
    WhoCurveRow(month: 18, p3: 77.2, p15: 79.6, p50: 82.3, p85: 85.0, p97: 87.3),
    WhoCurveRow(month: 24, p3: 82.1, p15: 84.8, p50: 87.8, p85: 90.9, p97: 93.6),
    WhoCurveRow(month: 36, p3: 89.1, p15: 92.4, p50: 96.1, p85: 99.8, p97: 103.1),
    WhoCurveRow(month: 48, p3: 95.4, p15: 99.1, p50: 103.3, p85: 107.5, p97: 111.2),
    WhoCurveRow(month: 60, p3: 101.2, p15: 105.3, p50: 110.0, p85: 114.6, p97: 118.7),
  ];

  // WHO Length/Height-for-age (cm), Girls 0–60 months
  static const List<WhoCurveRow> _girlHeightCm = [
    WhoCurveRow(month: 0, p3: 45.6, p15: 47.2, p50: 49.1, p85: 51.1, p97: 52.7),
    WhoCurveRow(month: 1, p3: 50.0, p15: 51.7, p50: 53.7, p85: 55.6, p97: 57.4),
    WhoCurveRow(month: 2, p3: 53.2, p15: 55.0, p50: 57.1, p85: 59.1, p97: 60.9),
    WhoCurveRow(month: 3, p3: 55.8, p15: 57.7, p50: 59.8, p85: 61.9, p97: 63.8),
    WhoCurveRow(month: 4, p3: 58.0, p15: 59.9, p50: 62.1, p85: 64.3, p97: 66.2),
    WhoCurveRow(month: 6, p3: 61.5, p15: 63.5, p50: 65.7, p85: 68.0, p97: 70.0),
    WhoCurveRow(month: 9, p3: 65.6, p15: 67.7, p50: 70.1, p85: 72.6, p97: 74.7),
    WhoCurveRow(month: 12, p3: 69.2, p15: 71.4, p50: 74.0, p85: 76.6, p97: 78.9),
    WhoCurveRow(month: 18, p3: 75.2, p15: 77.8, p50: 80.7, p85: 83.6, p97: 86.2),
    WhoCurveRow(month: 24, p3: 80.3, p15: 83.2, p50: 86.4, p85: 89.6, p97: 92.5),
    WhoCurveRow(month: 36, p3: 87.9, p15: 91.2, p50: 95.1, p85: 98.9, p97: 102.2),
    WhoCurveRow(month: 48, p3: 94.6, p15: 98.4, p50: 102.7, p85: 107.0, p97: 110.8),
    WhoCurveRow(month: 60, p3: 100.5, p15: 104.7, p50: 109.4, p85: 114.2, p97: 118.4),
  ];

  // WHO Head Circumference-for-age (cm), Boys 0–60 months
  static const List<WhoCurveRow> _boyHeadCm = [
    WhoCurveRow(month: 0, p3: 32.1, p15: 33.1, p50: 34.5, p85: 35.8, p97: 36.9),
    WhoCurveRow(month: 1, p3: 35.1, p15: 36.1, p50: 37.3, p85: 38.4, p97: 39.5),
    WhoCurveRow(month: 2, p3: 36.9, p15: 37.9, p50: 39.1, p85: 40.3, p97: 41.3),
    WhoCurveRow(month: 3, p3: 38.3, p15: 39.3, p50: 40.5, p85: 41.7, p97: 42.7),
    WhoCurveRow(month: 6, p3: 41.0, p15: 42.1, p50: 43.3, p85: 44.6, p97: 45.6),
    WhoCurveRow(month: 9, p3: 42.6, p15: 43.7, p50: 45.0, p85: 46.3, p97: 47.4),
    WhoCurveRow(month: 12, p3: 43.6, p15: 44.8, p50: 46.1, p85: 47.4, p97: 48.5),
    WhoCurveRow(month: 18, p3: 44.9, p15: 46.1, p50: 47.4, p85: 48.8, p97: 49.9),
    WhoCurveRow(month: 24, p3: 45.7, p15: 46.9, p50: 48.3, p85: 49.6, p97: 50.8),
    WhoCurveRow(month: 36, p3: 46.8, p15: 48.1, p50: 49.5, p85: 50.9, p97: 52.1),
    WhoCurveRow(month: 48, p3: 47.5, p15: 48.8, p50: 50.2, p85: 51.7, p97: 52.9),
    WhoCurveRow(month: 60, p3: 48.0, p15: 49.3, p50: 50.7, p85: 52.2, p97: 53.5),
  ];

  // WHO Head Circumference-for-age (cm), Girls 0–60 months
  static const List<WhoCurveRow> _girlHeadCm = [
    WhoCurveRow(month: 0, p3: 31.7, p15: 32.7, p50: 33.9, p85: 35.1, p97: 36.1),
    WhoCurveRow(month: 1, p3: 34.3, p15: 35.3, p50: 36.5, p85: 37.8, p97: 38.8),
    WhoCurveRow(month: 2, p3: 36.0, p15: 37.0, p50: 38.3, p85: 39.5, p97: 40.5),
    WhoCurveRow(month: 3, p3: 37.2, p15: 38.3, p50: 39.5, p85: 40.8, p97: 41.9),
    WhoCurveRow(month: 6, p3: 39.7, p15: 40.9, p50: 42.2, p85: 43.5, p97: 44.6),
    WhoCurveRow(month: 9, p3: 41.3, p15: 42.5, p50: 43.8, p85: 45.2, p97: 46.3),
    WhoCurveRow(month: 12, p3: 42.3, p15: 43.5, p50: 44.9, p85: 46.3, p97: 47.5),
    WhoCurveRow(month: 18, p3: 43.6, p15: 44.9, p50: 46.2, p85: 47.7, p97: 48.8),
    WhoCurveRow(month: 24, p3: 44.6, p15: 45.8, p50: 47.2, p85: 48.6, p97: 49.8),
    WhoCurveRow(month: 36, p3: 45.9, p15: 47.1, p50: 48.5, p85: 49.9, p97: 51.1),
    WhoCurveRow(month: 48, p3: 46.7, p15: 47.9, p50: 49.3, p85: 50.7, p97: 51.9),
    WhoCurveRow(month: 60, p3: 47.2, p15: 48.5, p50: 49.9, p85: 51.3, p97: 52.5),
  ];
}
