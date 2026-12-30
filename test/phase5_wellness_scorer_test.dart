import 'package:flutter_test/flutter_test.dart';
import 'package:gatimitra/core/services/wellness_scorer_service.dart';

void main() {
  test('WellnessScorerService scores steady profile high and handles nulls', () {
    final scorer = WellnessScorerService.fallback();

    final steady = scorer.scoreSession({
      'gait_speed_mps': 1.08,
      'cadence_spm': 108.0,
      'symmetry_pct': 95.0,
      'stride_cv_pct': 2.8,
      'reaction_ms': 380.0,
      'digit_span_max': 6,
      'dual_task_cost_pct': 7.5,
    });

    expect(steady.score, greaterThanOrEqualTo(75));
    expect(steady.tier, 'Baseline Steady');
    expect(steady.factors.length, 3);

    // Null features default to feature mean (z = 0, no penalty).
    final sparse = scorer.scoreSession({
      'gait_speed_mps': 1.05,
    });
    expect(sparse.score, inInclusiveRange(45, 95));
    expect(sparse.factors.length, 1);
  });

  test('buildCompositeMaps merges mixed-mode sessions earliest vs latest', () {
    final sessions = [
      {
        'created_at': '2026-12-27T08:00:00Z',
        'mode': 'camera_walk',
        'gait_speed_mps': 1.0,
      },
      {
        'created_at': '2026-12-27T09:00:00Z',
        'mode': 'cognitive_only',
        'reaction_ms': 420.0,
        'digit_span_max': 5,
      },
      {
        'created_at': '2026-12-27T10:00:00Z',
        'mode': 'dual_task',
        'gait_speed_mps': 0.85,
        'dual_task_cost_pct': 15.0,
      },
    ];

    final composites = WellnessScorerService.buildCompositeMaps(sessions);
    expect(composites.baseline['gait_speed_mps'], 1.0);
    expect(composites.latest['gait_speed_mps'], 0.85);
    expect(composites.baseline['reaction_ms'], 420.0);
    expect(composites.latest['dual_task_cost_pct'], 15.0);
  });
}
