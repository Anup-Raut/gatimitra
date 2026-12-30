import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A single explainable contribution from one numeric wellness metric.
class ExplainableFactor {
  const ExplainableFactor({
    required this.featureKey,
    required this.label,
    required this.deltaText,
    required this.contribution,
    required this.isPositive,
  });

  final String featureKey;
  final String label;
  final String deltaText;
  final double contribution;
  final bool isPositive;
}

/// Output of the on-device Logistic Regression wellness scorer.
class WellnessScoreSummary {
  const WellnessScoreSummary({
    required this.score,
    required this.tier,
    required this.factors,
    required this.modelVersion,
  });

  /// 0..100 Mobility & Cognitive Wellness Index.
  final int score;

  /// `'Baseline Steady'` (>=75), `'Watch Trend'` (50-74), or `'Consult a Specialist'` (<50).
  final String tier;

  /// Top 3 contributing factors sorted by absolute contribution.
  final List<ExplainableFactor> factors;
  final String modelVersion;
}

/// On-device pure-Dart inference engine backed by `assets/ml/wellness_scorer.json`.
///
/// Safeguard: missing/`null` features default to the feature mean (`z = 0`),
/// so single-mode sessions never penalize unmeasured metrics.
class WellnessScorerService {
  WellnessScorerService._(this._model);

  final Map<String, dynamic> _model;

  static const List<String> featureKeys = [
    'gait_speed_mps',
    'cadence_spm',
    'symmetry_pct',
    'stride_cv_pct',
    'reaction_ms',
    'digit_span_max',
    'dual_task_cost_pct',
  ];

  static const Map<String, String> featureLabels = {
    'gait_speed_mps': 'Gait Speed',
    'cadence_spm': 'Cadence',
    'symmetry_pct': 'Step Symmetry',
    'stride_cv_pct': 'Stride Variability',
    'reaction_ms': 'Reaction Time',
    'digit_span_max': 'Digit Span',
    'dual_task_cost_pct': 'Dual-Task Cost',
  };

  static final Map<String, dynamic> _fallbackModel = {
    'model_version': 'gm-default-fallback-v1',
    'features': featureKeys,
    'means': {
      'gait_speed_mps': 0.88,
      'cadence_spm': 97.0,
      'symmetry_pct': 89.5,
      'stride_cv_pct': 5.3,
      'reaction_ms': 510.0,
      'digit_span_max': 4.4,
      'dual_task_cost_pct': 16.5,
    },
    'stds': {
      'gait_speed_mps': 0.21,
      'cadence_spm': 13.0,
      'symmetry_pct': 6.5,
      'stride_cv_pct': 2.7,
      'reaction_ms': 125.0,
      'digit_span_max': 1.1,
      'dual_task_cost_pct': 9.8,
    },
    'weights': {
      'gait_speed_mps': 0.85,
      'cadence_spm': 0.55,
      'symmetry_pct': 0.65,
      'stride_cv_pct': -0.75,
      'reaction_ms': -0.60,
      'digit_span_max': 0.50,
      'dual_task_cost_pct': -0.70,
    },
    'bias': 0.10,
    'thresholds': {'green_min': 75, 'amber_min': 50},
  };

  factory WellnessScorerService.fallback() =>
      WellnessScorerService._(_fallbackModel);

  factory WellnessScorerService.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic> &&
        decoded.containsKey('weights') &&
        decoded.containsKey('means')) {
      return WellnessScorerService._(decoded);
    }
    return WellnessScorerService.fallback();
  }

  static Future<WellnessScorerService> loadFromAsset() async {
    try {
      final raw = await rootBundle.loadString('assets/ml/wellness_scorer.json');
      return WellnessScorerService.fromJsonString(raw);
    } catch (_) {
      return WellnessScorerService.fallback();
    }
  }

  static String _targetWarningText(String key, double val) {
    return switch (key) {
      'gait_speed_mps' =>
        'Gait Speed: ${val.toStringAsFixed(2)} m/s (below typical target)',
      'cadence_spm' =>
        'Cadence: ${val.round()} spm (slower than typical target)',
      'symmetry_pct' =>
        'Step Symmetry: ${val.round()}% (below typical target)',
      'stride_cv_pct' =>
        'Stride Variability: ${val.toStringAsFixed(1)}% (higher than typical target)',
      'reaction_ms' =>
        'Reaction Time: ${val.round()} ms (slower than typical target)',
      'digit_span_max' =>
        'Digit Span: ${val.round()} digits (below typical target)',
      'dual_task_cost_pct' =>
        'Dual-Task Cost: ${val.toStringAsFixed(1)}% (higher than typical target)',
      _ => '$key: ${val.toStringAsFixed(1)} (watch trend)',
    };
  }

  static double _sigmoid(double z) {
    if (z >= 0) {
      return 1.0 / (1.0 + math.exp(-z));
    }
    final ep = math.exp(z);
    return ep / (1.0 + ep);
  }

  /// Builds composite maps picking the earliest and latest non-null value for
  /// each wellness metric across mixed-mode sessions (`camera_walk`,
  /// `cognitive_only`, `dual_task`, `imu_sway`).
  static ({Map<String, dynamic> baseline, Map<String, dynamic> latest})
      buildCompositeMaps(List<Map<String, dynamic>> sessions) {
    // Sort chronologically ascending (oldest first).
    final sorted = List<Map<String, dynamic>>.from(sessions)
      ..sort((a, b) {
        final ca = (a['created_at'] as String?) ?? '';
        final cb = (b['created_at'] as String?) ?? '';
        return ca.compareTo(cb);
      });

    final baseline = <String, dynamic>{};
    final latest = <String, dynamic>{};

    for (final s in sorted) {
      for (final key in featureKeys) {
        final val = s[key];
        if (val is num) {
          baseline.putIfAbsent(key, () => val.toDouble());
          latest[key] = val.toDouble();
        }
      }
    }

    return (baseline: baseline, latest: latest);
  }

  WellnessScoreSummary scoreSession(
    Map<String, dynamic> latest, {
    Map<String, dynamic>? baseline,
  }) {
    final means = (_model['means'] as Map<String, dynamic>?) ?? const {};
    final stds = (_model['stds'] as Map<String, dynamic>?) ?? const {};
    final weights = (_model['weights'] as Map<String, dynamic>?) ?? const {};
    final thresholds =
        (_model['thresholds'] as Map<String, dynamic>?) ?? const {};
    final bias = (_model['bias'] as num?)?.toDouble() ?? 0.0;
    final greenMin = (thresholds['green_min'] as num?)?.toInt() ?? 75;
    final amberMin = (thresholds['amber_min'] as num?)?.toInt() ?? 50;

    var zSum = bias;
    final factors = <ExplainableFactor>[];

    for (final key in featureKeys) {
      final raw = latest[key];
      final meanVal = (means[key] as num?)?.toDouble() ?? 0.0;
      final stdRaw = (stds[key] as num?)?.toDouble() ?? 1.0;
      final stdVal = stdRaw == 0 ? 1.0 : stdRaw;
      final w = (weights[key] as num?)?.toDouble() ?? 0.0;

      // Safeguard: null features default to feature mean (z = 0, no penalty).
      if (raw is! num) {
        continue;
      }

      final val = raw.toDouble();
      final z = (val - meanVal) / stdVal;
      final contrib = w * z;
      zSum += contrib;

      final baseRaw = baseline?[key];
      final refVal = (baseRaw is num && baseRaw != 0)
          ? baseRaw.toDouble()
          : (meanVal != 0 ? meanVal : null);
      final label = featureLabels[key] ?? key;

      String deltaText;
      if (contrib < 0 &&
          (baseRaw is! num ||
              baseRaw == 0 ||
              ((val - baseRaw.toDouble()) / baseRaw.abs()) * 100.0 == 0 ||
              (((val - baseRaw.toDouble()) / baseRaw.abs()) * 100.0).abs() <
                  2.0)) {
        deltaText = _targetWarningText(key, val);
      } else if (refVal != null && baseRaw is num && baseRaw != 0) {
        final pct = ((val - refVal) / refVal.abs()) * 100.0;
        if (pct.abs() < 2.0) {
          deltaText = '$label steady';
        } else {
          final sign = pct >= 0 ? '+' : '';
          deltaText = '$label $sign${pct.round()}% vs baseline';
        }
      } else if (refVal != null) {
        final pct = ((val - refVal) / refVal.abs()) * 100.0;
        if (pct.abs() < 3.0) {
          deltaText = '$label steady';
        } else {
          final sign = pct >= 0 ? '+' : '';
          deltaText = '$label $sign${pct.round()}%';
        }
      } else {
        deltaText = '$label recorded';
      }

      factors.add(
        ExplainableFactor(
          featureKey: key,
          label: label,
          deltaText: deltaText,
          contribution: contrib,
          isPositive: contrib >= 0,
        ),
      );
    }

    final score = (_sigmoid(zSum) * 100.0).round().clamp(0, 100);
    final tier = score >= greenMin
        ? 'Baseline Steady'
        : score >= amberMin
            ? 'Watch Trend'
            : 'Consult a Specialist';

    factors.sort((a, b) => b.contribution.abs().compareTo(a.contribution.abs()));

    return WellnessScoreSummary(
      score: score,
      tier: tier,
      factors: factors.take(3).toList(growable: false),
      modelVersion:
          (_model['model_version'] as String?) ?? 'gm-default-fallback-v1',
    );
  }
}

final wellnessScorerProvider = FutureProvider<WellnessScorerService>((ref) {
  return WellnessScorerService.loadFromAsset();
});
