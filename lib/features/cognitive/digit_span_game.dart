import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'cognitive_models.dart';

enum _DsPhase { intro, presenting, recalling, feedback }

/// Game B — Digit Span Memory check (3 to 7 digits, up to 2 attempts per
/// length, stops gracefully after 2 misses at the same length).
///
/// Uses `flutter_tts` in EN/HI/MR PLUS large visual digits displayed for 1s each.
class DigitSpanGame extends ConsumerStatefulWidget {
  const DigitSpanGame({
    super.key,
    required this.onComplete,
  });

  final ValueChanged<DigitSpanResult> onComplete;

  @override
  ConsumerState<DigitSpanGame> createState() => _DigitSpanGameState();
}

class _DigitSpanGameState extends ConsumerState<DigitSpanGame> {
  static const int _minLength = 3;
  static const int _maxLength = 7;
  static const Duration _stepDuration = Duration(milliseconds: 1400);
  static const Duration _digitVisibleDuration = Duration(milliseconds: 1200);

  final Random _random = Random();
  final FlutterTts _tts = FlutterTts();
  Timer? _stepTimer;
  Timer? _blankTimer;
  int _sequenceToken = 0;

  _DsPhase _phase = _DsPhase.intro;
  int _currentLength = _minLength;
  int _attemptAtLength = 1; // 1 or 2
  int _maxCorrectSpan = 0;
  int _totalAttempts = 0;
  int _correctAttempts = 0;

  List<int> _targetSequence = [];
  int? _visibleDigit;
  String _input = '';
  bool _lastCorrect = false;

  @override
  void dispose() {
    _sequenceToken++;
    _stepTimer?.cancel();
    _blankTimer?.cancel();
    _tts.stop();
    super.dispose();
  }

  Future<void> _prepareTtsForSequence() async {
    try {
      final lang = ref.read(localeProvider);
      final ttsLocale = switch (lang) {
        AppLanguage.hi => 'hi-IN',
        AppLanguage.mr => 'mr-IN',
        AppLanguage.en => 'en-IN',
      };
      // Stop once before a new sequence (never per-digit on Chrome Web Speech API).
      await _tts.stop();
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!mounted) return;
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(ttsLocale);
      await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.45);
    } catch (_) {
      // Visual display continues even if TTS is unavailable.
    }
  }

  void _speakDigit(int digit) {
    // Fire-and-forget: never call stop() before speak() inside the loop.
    unawaited(
      _tts.speak('$digit').catchError((Object _) => null),
    );
  }

  List<int> _generateSequence(int length) {
    final seq = <int>[];
    while (seq.length < length) {
      final next = _random.nextInt(10);
      // Avoid immediate repeated digits for clearer recall
      if (seq.isEmpty || seq.last != next) {
        seq.add(next);
      }
    }
    return seq;
  }

  Future<void> _startTrial() async {
    final token = ++_sequenceToken;
    _stepTimer?.cancel();
    _blankTimer?.cancel();
    _targetSequence = _generateSequence(_currentLength);
    _input = '';

    setState(() {
      _phase = _DsPhase.presenting;
      _visibleDigit = null;
    });

    await _prepareTtsForSequence();
    if (!mounted || token != _sequenceToken) return;

    var idx = 0;
    void showDigit(int digitIndex) {
      if (!mounted || token != _sequenceToken) return;
      setState(() => _visibleDigit = _targetSequence[digitIndex]);
      _speakDigit(_targetSequence[digitIndex]);

      _blankTimer?.cancel();
      _blankTimer = Timer(_digitVisibleDuration, () {
        if (!mounted || token != _sequenceToken) return;
        setState(() => _visibleDigit = null);
      });
    }

    showDigit(0);

    _stepTimer = Timer.periodic(_stepDuration, (timer) {
      if (!mounted || token != _sequenceToken) {
        timer.cancel();
        return;
      }
      idx++;
      if (idx < _targetSequence.length) {
        showDigit(idx);
      } else {
        timer.cancel();
        _blankTimer?.cancel();
        setState(() {
          _visibleDigit = null;
          _phase = _DsPhase.recalling;
        });
      }
    });
  }

  void _onDigitTap(int d) {
    if (_phase != _DsPhase.recalling) return;
    if (_input.length >= _currentLength + 1) return;
    HapticFeedback.selectionClick();
    setState(() => _input = '$_input$d');
  }

  void _onBackspace() {
    if (_phase != _DsPhase.recalling || _input.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _onSubmit() {
    if (_phase != _DsPhase.recalling || _input.isEmpty) return;
    final targetStr = _targetSequence.join();
    final correct = _input == targetStr;

    _totalAttempts++;
    if (correct) {
      _correctAttempts++;
      if (_currentLength > _maxCorrectSpan) {
        _maxCorrectSpan = _currentLength;
      }
    }

    setState(() {
      _lastCorrect = correct;
      _phase = _DsPhase.feedback;
    });

    _stepTimer?.cancel();
    _stepTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      if (correct) {
        if (_currentLength >= _maxLength) {
          _finishGame();
        } else {
          setState(() {
            _currentLength++;
            _attemptAtLength = 1;
          });
          _startTrial();
        }
      } else {
        if (_attemptAtLength < 2) {
          setState(() => _attemptAtLength = 2);
          _startTrial();
        } else {
          _finishGame();
        }
      }
    });
  }

  void _finishGame() {
    final accuracy = _totalAttempts > 0
        ? (_correctAttempts / _totalAttempts) * 100.0
        : 0.0;
    widget.onComplete(
      DigitSpanResult(
        digitSpanMax: _maxCorrectSpan,
        accuracyPct: accuracy,
        totalAttempts: _totalAttempts,
        correctAttempts: _correctAttempts,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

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
                  Text(s.cogDigitTitle, style: textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _Pill(
                        label: '${s.dsLengthLabel}: $_currentLength',
                        bg: AppTheme.primaryContainer,
                        fg: AppTheme.primary,
                      ),
                      _Pill(
                        label: '${s.dsAttemptLabel}: $_attemptAtLength / 2',
                        bg: const Color(0xFFFDE6D9),
                        fg: AppTheme.secondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(s.dsInstruction, style: textTheme.bodyLarge),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          if (_phase == _DsPhase.intro)
            FilledButton.icon(
              onPressed: _startTrial,
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
              label: Text(s.dsStartButton),
            ),

          if (_phase == _DsPhase.presenting)
            Card(
              color: AppTheme.primaryContainer,
              child: SizedBox(
                height: 180,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      s.dsWatchListen,
                      style: textTheme.titleMedium?.copyWith(
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _visibleDigit?.toString() ?? '',
                      style: const TextStyle(
                        fontSize: 78,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_phase == _DsPhase.feedback)
            Card(
              color: _lastCorrect
                  ? AppTheme.statusConnectedBg
                  : AppTheme.statusOfflineBg,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      _lastCorrect
                          ? Icons.check_circle_rounded
                          : Icons.info_outline_rounded,
                      size: 46,
                      color: _lastCorrect
                          ? AppTheme.statusConnectedFg
                          : AppTheme.statusOfflineFg,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _lastCorrect
                          ? s.dsCorrectFeedback
                          : s.dsTryAgainFeedback,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: _lastCorrect
                            ? AppTheme.statusConnectedFg
                            : AppTheme.statusOfflineFg,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_phase == _DsPhase.recalling) ...[
            Text(
              s.dsEnterDigits,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Container(
              height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.primary, width: 2),
              ),
              child: Text(
                _input.isEmpty ? '• ' * _currentLength : _input.split('').join(' '),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Large accessible 3x4 numeric keypad
            for (final row in const [
              [1, 2, 3],
              [4, 5, 6],
              [7, 8, 9],
            ]) ...[
              Row(
                children: [
                  for (final d in row) ...[
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: SizedBox(
                          height: 60,
                          child: OutlinedButton(
                            onPressed: () => _onDigitTap(d),
                            child: Text(
                              '$d',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: SizedBox(
                      height: 60,
                      child: OutlinedButton(
                        onPressed: _onBackspace,
                        child: const Icon(Icons.backspace_outlined, size: 26),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: SizedBox(
                      height: 60,
                      child: OutlinedButton(
                        onPressed: () => _onDigitTap(0),
                        child: const Text(
                          '0',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: SizedBox(
                      height: 60,
                      child: FilledButton(
                        onPressed: _input.isEmpty ? null : _onSubmit,
                        child: const Icon(Icons.check_rounded, size: 28),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.bg, required this.fg});
  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
