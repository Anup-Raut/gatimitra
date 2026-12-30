import 'dart:math' as math;

/// Result of the 5-round Reaction Time mini-game.
class ReactionTimeResult {
  const ReactionTimeResult({
    required this.reactionTimesMs,
    required this.medianReactionMs,
    required this.consistencyScore,
    this.prematureTaps = 0,
  });

  final List<double> reactionTimesMs;
  final double medianReactionMs;
  final int consistencyScore; // 0..100
  final int prematureTaps;

  factory ReactionTimeResult.fromSamples(
    List<double> samples, {
    int prematureTaps = 0,
  }) {
    final median = computeMedian(samples);
    final consistency = computeConsistencyScore(samples);
    return ReactionTimeResult(
      reactionTimesMs: List.unmodifiable(samples),
      medianReactionMs: median,
      consistencyScore: consistency,
      prematureTaps: prematureTaps,
    );
  }
}

/// Result of the Digit Span Memory mini-game (3 to 7 digits).
class DigitSpanResult {
  const DigitSpanResult({
    required this.digitSpanMax,
    required this.accuracyPct,
    required this.totalAttempts,
    required this.correctAttempts,
  });

  final int digitSpanMax;
  final double accuracyPct; // 0..100
  final int totalAttempts;
  final int correctAttempts;
}

/// Combined numeric result for `mode: 'cognitive_only'`.
class CognitiveResult {
  const CognitiveResult({
    this.reactionTime,
    this.digitSpan,
  });

  final ReactionTimeResult? reactionTime;
  final DigitSpanResult? digitSpan;

  double? get medianReactionMs => reactionTime?.medianReactionMs;
  int? get digitSpanMax => digitSpan?.digitSpanMax;
  double? get recallAccuracyPct => digitSpan?.accuracyPct;

  /// Calm wellness-safe focus score (0..100).
  int get wellnessScore {
    final parts = <double>[];
    if (reactionTime != null) {
      // Map ~250ms..900ms into 98..45
      final rtScore =
          (100.0 - ((reactionTime!.medianReactionMs - 250.0) / 650.0) * 55.0)
              .clamp(40.0, 99.0);
      parts.add(rtScore * 0.7 + reactionTime!.consistencyScore * 0.3);
    }
    if (digitSpan != null) {
      final spanScore =
          ((digitSpan!.digitSpanMax / 7.0) * 100.0).clamp(30.0, 100.0);
      parts.add(spanScore * 0.65 + digitSpan!.accuracyPct * 0.35);
    }
    if (parts.isEmpty) return 60;
    return (parts.reduce((a, b) => a + b) / parts.length).round().clamp(0, 100);
  }

  bool get isSteadyFocus => wellnessScore >= 70;

  Map<String, dynamic> toSessionJson(String userId) {
    return {
      'user_id': userId,
      'mode': 'cognitive_only',
      'reaction_ms': medianReactionMs != null
          ? double.parse(medianReactionMs!.toStringAsFixed(1))
          : null,
      'digit_span_max': digitSpanMax,
      'wellness_score': wellnessScore,
      'factor_breakdown': {
        'consistency_score': reactionTime?.consistencyScore,
        'premature_taps': reactionTime?.prematureTaps,
        'recall_accuracy_pct': recallAccuracyPct != null
            ? double.parse(recallAccuracyPct!.toStringAsFixed(1))
            : null,
      },
    };
  }
}

/// Computes the median of a list of numbers (0.0 if empty).
double computeMedian(List<double> values) {
  if (values.isEmpty) return 0.0;
  final sorted = List<double>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[mid];
  return (sorted[mid - 1] + sorted[mid]) * 0.5;
}

/// Computes a 0..100 consistency score derived from coefficient of variation.
int computeConsistencyScore(List<double> values) {
  if (values.length < 2) return values.isEmpty ? 0 : 90;
  final mean = values.reduce((a, b) => a + b) / values.length;
  if (mean <= 0) return 0;
  final variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
          values.length;
  final cvPct = (math.sqrt(variance) / mean) * 100.0;
  return (100.0 - cvPct * 1.4).round().clamp(30, 100);
}
