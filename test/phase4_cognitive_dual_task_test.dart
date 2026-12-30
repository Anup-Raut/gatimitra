import 'package:flutter_test/flutter_test.dart';
import 'package:gatimitra/features/cognitive/cognitive_models.dart';
import 'package:gatimitra/features/dual_task/dual_task_calculator.dart';
import 'package:gatimitra/features/gait/gait_feature_extractor.dart';

void main() {
  test('computeMedian and computeConsistencyScore return expected metrics', () {
    expect(computeMedian([500, 320, 410, 390, 450]), 410);
    expect(computeMedian([300, 400]), 350);
    expect(computeConsistencyScore([400, 405, 395, 402]), greaterThan(90));
  });

  test('CognitiveResult emits mode cognitive_only with numeric fields', () {
    final rt = ReactionTimeResult.fromSamples([350, 380, 400, 390, 420]);
    const ds = DigitSpanResult(
      digitSpanMax: 5,
      accuracyPct: 80.0,
      totalAttempts: 5,
      correctAttempts: 4,
    );
    final res = CognitiveResult(reactionTime: rt, digitSpan: ds);
    final payload = res.toSessionJson('u-1');

    expect(payload['mode'], 'cognitive_only');
    expect(payload['user_id'], 'u-1');
    expect(payload['reaction_ms'], 390.0);
    expect(payload['digit_span_max'], 5);
    expect(payload['wellness_score'], inInclusiveRange(0, 100));
  });

  test('DualTaskCalculator computes exact DTC % and guards edge cases', () {
    final dtc = DualTaskCalculator.computeDualTaskCostPct(
      singleTaskSpeed: 1.0,
      dualTaskSpeed: 0.8,
    );
    expect(dtc, closeTo(20.0, 0.001));

    // Zero baseline guard
    expect(
      DualTaskCalculator.computeDualTaskCostPct(
        singleTaskSpeed: 0.0,
        dualTaskSpeed: 0.8,
      ),
      0.0,
    );
  });

  test('DualTaskResult emits mode dual_task with all numeric columns', () {
    const dualGait = GaitResult(
      mode: 'camera_walk',
      gaitSpeedMps: 0.85,
      cadenceSpm: 96.0,
      stepSymmetryPct: 91.0,
      strideVariabilityCvPct: 4.2,
      stabilityScore: 84,
      stepCount: 8,
      durationSec: 5.0,
    );

    final res = DualTaskCalculator.buildWalkingResult(
      singleTaskSpeedMps: 1.0,
      dualGaitResult: dualGait,
      correctAnswers: 3,
      missedAnswers: 1,
    );

    expect(res.dualTaskCostPct, closeTo(15.0, 0.01));
    expect(res.cognitiveAccuracyPct, closeTo(75.0, 0.01));
    expect(res.isLowLoad, isTrue);

    final json = res.toSessionJson('u-2');
    expect(json['mode'], 'dual_task');
    expect(json['gait_speed_mps'], 0.85);
    expect(json['cadence_spm'], 96.0);
    expect(json['symmetry_pct'], 91.0);
    expect(json['stride_cv_pct'], 4.2);
    expect(json['dual_task_cost_pct'], 15.0);
  });
}
