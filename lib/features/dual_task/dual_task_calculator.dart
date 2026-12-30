import '../gait/gait_feature_extractor.dart';

/// Numeric summary of a safe Dual-Task Assessment (`mode: 'dual_task'`).
class DualTaskResult {
  const DualTaskResult({
    required this.isSeatedFallback,
    this.singleTaskSpeedMps,
    this.dualTaskSpeedMps,
    required this.dualTaskCostPct,
    required this.cognitiveAccuracyPct,
    required this.correctAnswers,
    required this.missedAnswers,
    required this.dualGaitResult,
    required this.wellnessScore,
  });

  final bool isSeatedFallback;
  final double? singleTaskSpeedMps;
  final double? dualTaskSpeedMps;
  final double dualTaskCostPct;
  final double cognitiveAccuracyPct;
  final int correctAnswers;
  final int missedAnswers;
  final GaitResult dualGaitResult;
  final int wellnessScore;

  /// Friendly non-diagnostic interpretation.
  bool get isLowLoad => dualTaskCostPct <= 15.0 + 1e-6;

  Map<String, dynamic> toSessionJson(String userId) {
    return {
      'user_id': userId,
      'mode': 'dual_task',
      'gait_speed_mps': dualTaskSpeedMps != null
          ? double.parse(dualTaskSpeedMps!.toStringAsFixed(3))
          : null,
      'cadence_spm': dualGaitResult.cadenceSpm != null
          ? double.parse(dualGaitResult.cadenceSpm!.toStringAsFixed(1))
          : null,
      'symmetry_pct': dualGaitResult.stepSymmetryPct != null
          ? double.parse(dualGaitResult.stepSymmetryPct!.toStringAsFixed(1))
          : null,
      'stride_cv_pct': dualGaitResult.strideVariabilityCvPct != null
          ? double.parse(
              dualGaitResult.strideVariabilityCvPct!.toStringAsFixed(1),
            )
          : null,
      'dual_task_cost_pct': double.parse(dualTaskCostPct.toStringAsFixed(1)),
      'wellness_score': wellnessScore.clamp(0, 100),
      'factor_breakdown': {
        'seated_fallback': isSeatedFallback,
        'single_task_speed_mps': singleTaskSpeedMps != null
            ? double.parse(singleTaskSpeedMps!.toStringAsFixed(3))
            : null,
        'cognitive_accuracy_pct':
            double.parse(cognitiveAccuracyPct.toStringAsFixed(1)),
        'correct_answers': correctAnswers,
        'missed_answers': missedAnswers,
        'sample_stream': dualGaitResult.usedSampleData,
      },
    };
  }
}

/// Pure Dart calculator for Dual-Task Cost (DTC %) and combined wellness score.
abstract final class DualTaskCalculator {
  /// Exact formula:
  /// `((singleTaskSpeed - dualTaskSpeed) / singleTaskSpeed) * 100`
  ///
  /// Guards against zero/negative baselines and clamps cleanly to [-50, 100].
  static double computeDualTaskCostPct({
    required double singleTaskSpeed,
    required double dualTaskSpeed,
  }) {
    if (singleTaskSpeed <= 0) return 0.0;
    final raw = ((singleTaskSpeed - dualTaskSpeed) / singleTaskSpeed) * 100.0;
    return raw.clamp(-50.0, 100.0);
  }

  /// Computes cognitive accuracy % from live caregiver taps.
  static double computeCognitiveAccuracyPct({
    required int correctAnswers,
    required int missedAnswers,
  }) {
    final total = correctAnswers + missedAnswers;
    if (total <= 0) return 100.0;
    return ((correctAnswers / total) * 100.0).clamp(0.0, 100.0);
  }

  static DualTaskResult buildWalkingResult({
    required double singleTaskSpeedMps,
    required GaitResult dualGaitResult,
    required int correctAnswers,
    required int missedAnswers,
  }) {
    final dualSpeed = dualGaitResult.gaitSpeedMps ?? 0.0;
    final dtc = computeDualTaskCostPct(
      singleTaskSpeed: singleTaskSpeedMps,
      dualTaskSpeed: dualSpeed,
    );
    final accuracy = computeCognitiveAccuracyPct(
      correctAnswers: correctAnswers,
      missedAnswers: missedAnswers,
    );

    final dtcPenalty = dtc.clamp(0.0, 50.0) * 1.1;
    final score = (dualGaitResult.stabilityScore * 0.45 +
            accuracy * 0.30 +
            (100.0 - dtcPenalty) * 0.25)
        .round()
        .clamp(25, 100);

    return DualTaskResult(
      isSeatedFallback: false,
      singleTaskSpeedMps: singleTaskSpeedMps,
      dualTaskSpeedMps: dualSpeed,
      dualTaskCostPct: dtc,
      cognitiveAccuracyPct: accuracy,
      correctAnswers: correctAnswers,
      missedAnswers: missedAnswers,
      dualGaitResult: dualGaitResult,
      wellnessScore: score,
    );
  }

  static DualTaskResult buildSeatedResult({
    required GaitResult seatedSwayResult,
    required int correctAnswers,
    required int missedAnswers,
  }) {
    final accuracy = computeCognitiveAccuracyPct(
      correctAnswers: correctAnswers,
      missedAnswers: missedAnswers,
    );
    // Estimate cognitive-motor load from seated sway stability + verbal accuracy.
    final swayLoad = ((100 - seatedSwayResult.stabilityScore) * 0.5).clamp(0.0, 35.0);
    final dtc = (swayLoad + (100.0 - accuracy) * 0.15).clamp(0.0, 60.0);

    final score = (seatedSwayResult.stabilityScore * 0.55 + accuracy * 0.45)
        .round()
        .clamp(25, 100);

    return DualTaskResult(
      isSeatedFallback: true,
      singleTaskSpeedMps: null,
      dualTaskSpeedMps: null,
      dualTaskCostPct: dtc,
      cognitiveAccuracyPct: accuracy,
      correctAnswers: correctAnswers,
      missedAnswers: missedAnswers,
      dualGaitResult: seatedSwayResult,
      wellnessScore: score,
    );
  }
}
