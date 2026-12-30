import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import 'cognitive_models.dart';

enum _RtState { intro, waiting, go, tooEarly }

/// Game A — 5-round Reaction Time check with a large high-contrast circular
/// tap zone and randomized 1.5s–3.5s wait delay.
class ReactionTimeGame extends ConsumerStatefulWidget {
  const ReactionTimeGame({
    super.key,
    required this.onComplete,
    this.totalRounds = 5,
  });

  final ValueChanged<ReactionTimeResult> onComplete;
  final int totalRounds;

  @override
  ConsumerState<ReactionTimeGame> createState() => _ReactionTimeGameState();
}

class _ReactionTimeGameState extends ConsumerState<ReactionTimeGame> {
  final Random _random = Random();
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _waitTimer;

  _RtState _state = _RtState.intro;
  final List<double> _samplesMs = [];
  int _prematureTaps = 0;

  @override
  void dispose() {
    _waitTimer?.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  void _scheduleGo() {
    _waitTimer?.cancel();
    _stopwatch.reset();
    setState(() => _state = _RtState.waiting);

    final delayMs = 1500 + _random.nextInt(2001); // 1500..3500 ms
    _waitTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      _stopwatch
        ..reset()
        ..start();
      setState(() => _state = _RtState.go);
    });
  }

  void _handleZoneTap() {
    HapticFeedback.selectionClick();
    switch (_state) {
      case _RtState.intro:
        _scheduleGo();
      case _RtState.waiting:
        _waitTimer?.cancel();
        _prematureTaps++;
        setState(() => _state = _RtState.tooEarly);
        _waitTimer = Timer(const Duration(milliseconds: 1100), () {
          if (mounted) _scheduleGo();
        });
      case _RtState.tooEarly:
        // Ignore frantic double-taps during warning
        break;
      case _RtState.go:
        _stopwatch.stop();
        final elapsedMs = _stopwatch.elapsedMicroseconds / 1000.0;
        _samplesMs.add(elapsedMs.clamp(80.0, 5000.0));
        if (_samplesMs.length >= widget.totalRounds) {
          widget.onComplete(
            ReactionTimeResult.fromSamples(
              _samplesMs,
              prematureTaps: _prematureTaps,
            ),
          );
        } else {
          _scheduleGo();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;
    final roundNumber = (_samplesMs.length + 1).clamp(1, widget.totalRounds);

    final (Color bg, Color fg, Color border, String label, IconData icon) =
        switch (_state) {
      _RtState.intro => (
          AppTheme.primaryContainer,
          AppTheme.primary,
          AppTheme.primary,
          s.rtStartButton,
          Icons.touch_app_rounded,
        ),
      _RtState.waiting => (
          AppTheme.statusOfflineBg,
          AppTheme.statusOfflineFg,
          AppTheme.statusOfflineBorder,
          s.rtWaitLabel,
          Icons.hourglass_top_rounded,
        ),
      _RtState.tooEarly => (
          const Color(0xFFFDE6D9),
          const Color(0xFF7D2A05),
          AppTheme.secondary,
          s.rtTooEarlyLabel,
          Icons.front_hand_rounded,
        ),
      _RtState.go => (
          const Color(0xFF1A8E4B),
          Colors.white,
          const Color(0xFF0E5A2B),
          s.rtTapNowLabel,
          Icons.flash_on_rounded,
        ),
    };

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          s.cogReactionTitle,
                          style: textTheme.headlineMedium,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${s.rtRoundLabel} $roundNumber / ${widget.totalRounds}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(s.rtInstruction, style: textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 30),

          // Large high-contrast circular tap zone with calm breathing pulse when waiting
          Center(
            child: BreathingPulse(
              active: _state == _RtState.waiting,
              minScale: 0.96,
              maxScale: 1.04,
              duration: const Duration(milliseconds: 1200),
              child: Material(
                color: bg,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: _handleZoneTap,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 248,
                    height: 248,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: border, width: 6),
                      boxShadow: _state == _RtState.go
                          ? [
                              BoxShadow(
                                color: const Color(0xFF1A8E4B)
                                    .withValues(alpha: 0.40),
                                blurRadius: 28,
                                spreadRadius: 4,
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, color: fg, size: 46),
                        const SizedBox(height: 12),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: _state == _RtState.go ? 28 : 22,
                            fontWeight: FontWeight.w800,
                            color: fg,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Round progress dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.totalRounds, (index) {
              final done = index < _samplesMs.length;
              return Container(
                width: 18,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? AppTheme.primary : AppTheme.border,
                ),
              );
            }),
          ),
          if (_samplesMs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '${s.metricMedianReaction}: ${computeMedian(_samplesMs).round()} ${s.unitMs}',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(color: AppTheme.primary),
            ),
          ],
        ],
      ),
    );
  }
}
