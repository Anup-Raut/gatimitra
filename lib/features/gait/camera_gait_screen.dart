import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import 'gait_feature_extractor.dart';
import 'gait_result_view.dart';
import 'pose_frame_bridge.dart';
import 'pose_overlay_painter.dart';
import 'sample_gait_stream.dart';

enum _WalkPhase { idle, countdown, walking, complete }

/// Mode A — Live Camera Walk Check with `mediapipe_vision` (CPU delegate on
/// Android, zero-copy Web `ImageBitmap` capture on Web — never calls
/// `cameraController.startImageStream()` on Web), plus a toggleable
/// **Test with Sample Walk Stream** mode feeding realistic 33-landmark frames
/// through the exact same `CustomPainter` and `GaitFeatureExtractor` pipeline.
class CameraGaitScreen extends ConsumerStatefulWidget {
  const CameraGaitScreen({
    super.key,
    required this.useSampleStream,
    this.initialAutoStart = false,
    this.onResult,
    this.onWalkPhaseChanged,
    this.startButtonLabel,
  });

  final bool useSampleStream;
  final bool initialAutoStart;
  final ValueChanged<GaitResult>? onResult;
  final ValueChanged<bool>? onWalkPhaseChanged;
  final String? startButtonLabel;

  @override
  ConsumerState<CameraGaitScreen> createState() => _CameraGaitScreenState();
}

class _CameraGaitScreenState extends ConsumerState<CameraGaitScreen> {
  static const int _prepSeconds = 3;
  static const int _walkSeconds = 5;

  CameraController? _cameraController;
  bool _cameraReady = false;
  bool _cameraFailed = false;

  PoseLandmarker? _landmarker;
  StreamSubscription<PoseLandmarkerResult>? _poseSub;
  Timer? _webFrameTimer;
  bool _webFrameBusy = false;
  int _lastTimestampMs = -1;

  Timer? _sampleTimer;
  Timer? _phaseTimer;
  final Stopwatch _sessionWatch = Stopwatch();

  late final GaitFeatureExtractor _extractor;
  final FlutterTts _tts = FlutterTts();

  List<PoseLandmarkPoint>? _currentLandmarks;
  bool _isFullBodyFramed = false;
  _WalkPhase _phase = _WalkPhase.idle;
  int _countdownRemaining = _prepSeconds;
  int _walkRemaining = _walkSeconds;
  GaitResult? _result;

  @override
  void initState() {
    super.initState();
    final heightCm = ref.read(activeSessionProvider).profile?.heightCm ?? 160.0;
    _extractor = GaitFeatureExtractor(heightCm: heightCm);
    if (!widget.useSampleStream) {
      _initCameraAndPose();
    } else {
      _startSamplePreviewLoop();
      if (widget.initialAutoStart) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _startWalkCheck());
      }
    }
  }

  @override
  void didUpdateWidget(covariant CameraGaitScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.useSampleStream != widget.useSampleStream) {
      _stopAllStreams();
      setState(() {
        _phase = _WalkPhase.idle;
        _result = null;
        _currentLandmarks = null;
        _isFullBodyFramed = false;
      });
      _extractor.reset();
      if (widget.useSampleStream) {
        _disposeCameraAndPose();
        _startSamplePreviewLoop();
      } else {
        _initCameraAndPose();
      }
    }
  }

  @override
  void dispose() {
    _stopAllStreams();
    _disposeCameraAndPose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _speak(String text) async {
    try {
      final lang = ref.read(localeProvider);
      final ttsLocale = switch (lang) {
        AppLanguage.hi => 'hi-IN',
        AppLanguage.mr => 'mr-IN',
        AppLanguage.en => 'en-IN',
      };
      await _tts.awaitSpeakCompletion(false);
      await _tts.setLanguage(ttsLocale);
      await _tts.setSpeechRate(kIsWeb ? 0.95 : 0.45);
      await _tts.speak(text);
    } catch (_) {
      // TTS is optional enhancement; never block assessment flow.
    }
  }

  Future<void> _initCameraAndPose() async {
    setState(() {
      _cameraReady = false;
      _cameraFailed = false;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() => _cameraFailed = true);
        return;
      }

      final preferred = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        preferred,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _cameraController = controller;
      setState(() => _cameraReady = true);

      // Initialize MediaPipe PoseLandmarker (always CPU delegate on Android).
      final landmarker = await PoseFrameBridge.createPoseLandmarker();
      if (!mounted) {
        await landmarker.dispose();
        return;
      }
      _landmarker = landmarker;

      _poseSub = landmarker.results.listen((poseResult) {
        final frame = PoseFrameBridge.toPoseFrame(poseResult);
        if (frame != null && mounted) {
          _onIncomingPoseFrame(frame);
        }
      });

      if (kIsWeb) {
        // CRITICAL WEB FIX: Do NOT call cameraController.startImageStream() on Web.
        _webFrameTimer = Timer.periodic(
          const Duration(milliseconds: 67),
          (_) => _captureWebFrame(),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _cameraFailed = true);
      }
    }
  }

  Future<void> _captureWebFrame() async {
    final landmarker = _landmarker;
    if (!mounted || landmarker == null || _webFrameBusy) return;
    _webFrameBusy = true;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      final ts = now > _lastTimestampMs ? now : _lastTimestampMs + 1;
      _lastTimestampMs = ts;
      await PoseFrameBridge.submitWebFrame(landmarker, ts);
    } catch (_) {
      // Ignore transient frame read failures while video initializes.
    } finally {
      _webFrameBusy = false;
    }
  }

  void _startSamplePreviewLoop() {
    _sampleTimer?.cancel();
    _sessionWatch
      ..reset()
      ..start();
    _sampleTimer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!mounted) return;
      final frame = SampleGaitStream.buildWalkFrame(
        _sessionWatch.elapsedMilliseconds,
      );
      _onIncomingPoseFrame(frame);
    });
  }

  void _onIncomingPoseFrame(PoseFrame raw) {
    final processed = _phase == _WalkPhase.walking
        ? _extractor.processFrame(raw)
        : raw;
    final framed = GaitFeatureExtractor.isFullBodyFramed(processed.landmarks);

    if (!mounted) return;
    setState(() {
      _currentLandmarks = processed.landmarks;
      _isFullBodyFramed = framed;
    });
  }

  void _startWalkCheck() {
    final s = ref.read(appStringsProvider);
    _phaseTimer?.cancel();
    _extractor.reset();

    setState(() {
      _result = null;
      _phase = _WalkPhase.countdown;
      _countdownRemaining = _prepSeconds;
      _walkRemaining = _walkSeconds;
    });
    _speak(s.ttsWalkReady);

    _phaseTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_phase == _WalkPhase.countdown) {
        if (_countdownRemaining > 1) {
          setState(() => _countdownRemaining--);
        } else {
          setState(() {
            _phase = _WalkPhase.walking;
            _walkRemaining = _walkSeconds;
          });
          widget.onWalkPhaseChanged?.call(true);
          _speak(s.ttsWalkStart);
        }
      } else if (_phase == _WalkPhase.walking) {
        if (_walkRemaining > 1) {
          setState(() => _walkRemaining--);
        } else {
          timer.cancel();
          _finishWalkCheck();
        }
      }
    });
  }

  void _finishWalkCheck() {
    final s = ref.read(appStringsProvider);
    final res = _extractor.finalize(usedSampleData: widget.useSampleStream);
    widget.onWalkPhaseChanged?.call(false);
    if (widget.onResult != null) {
      widget.onResult!(res);
      return;
    }
    _speak(s.ttsWalkDone);
    setState(() {
      _phase = _WalkPhase.complete;
      _result = res;
    });
  }

  void _stopWalkCheck() {
    _phaseTimer?.cancel();
    _tts.stop();
    widget.onWalkPhaseChanged?.call(false);
    setState(() {
      _phase = _WalkPhase.idle;
      _countdownRemaining = _prepSeconds;
      _walkRemaining = _walkSeconds;
    });
  }

  void _stopAllStreams() {
    _phaseTimer?.cancel();
    _sampleTimer?.cancel();
    _webFrameTimer?.cancel();
    _sessionWatch.stop();
  }

  Future<void> _disposeCameraAndPose() async {
    await _poseSub?.cancel();
    _poseSub = null;
    await _landmarker?.dispose();
    _landmarker = null;
    await _cameraController?.dispose();
    _cameraController = null;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    if (_phase == _WalkPhase.complete && _result != null) {
      return GaitResultView(
        result: _result!,
        onRunAgain: () {
          setState(() {
            _phase = _WalkPhase.idle;
            _result = null;
          });
          _extractor.reset();
        },
      );
    }

    final isRunning =
        _phase == _WalkPhase.countdown || _phase == _WalkPhase.walking;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Centered Privacy badge ("On-device AI • No video saved")
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppTheme.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.videocam_off_outlined,
                    color: AppTheme.forestPine,
                    size: 17,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    s.privacyAiBadge,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Rounded 24px camera preview frame + glowing breathing silhouette overlay
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.useSampleStream)
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF1A2825), Color(0xFF101917)],
                        ),
                      ),
                    )
                  else if (_cameraReady && _cameraController != null)
                    CameraPreview(_cameraController!)
                  else
                    Container(
                      color: const Color(0xFF1A2422),
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _cameraFailed
                                ? Icons.videocam_off_rounded
                                : Icons.videocam_rounded,
                            color: Colors.white70,
                            size: 48,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _cameraFailed
                                ? s.cameraUnavailable
                                : s.backendChecking,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_cameraFailed) ...[
                            const SizedBox(height: 8),
                            Text(
                              s.useSampleStreamHint,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                  // Glowing skeleton & silhouette framing overlay with calm breathing pulse
                  BreathingPulse(
                    active: !isRunning && !_isFullBodyFramed,
                    minScale: 0.985,
                    maxScale: 1.015,
                    duration: const Duration(milliseconds: 2200),
                    child: CustomPaint(
                      painter: PoseOverlayPainter(
                        landmarks: _currentLandmarks,
                        isFullBodyFramed: _isFullBodyFramed,
                      ),
                    ),
                  ),

                  // Framing status pill
                  Positioned(
                    bottom: isRunning ? 88 : 16,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _isFullBodyFramed
                                    ? const Color(0xFF1A8E4B)
                                    : AppTheme.forestPine,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _isFullBodyFramed
                                    ? s.fullBodyInFrame
                                    : s.framingHint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Countdown / walk timer overlay
                  if (isRunning)
                    Positioned(
                      bottom: 14,
                      left: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.darkCharcoal.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _phase == _WalkPhase.countdown
                                    ? s.getReadyLabel
                                    : s.walkNowLabel,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              _phase == _WalkPhase.countdown
                                  ? '$_countdownRemaining'
                                  : '${_walkRemaining}s',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF5CFFB8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          Text(
            s.placePhoneGuide,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 14),

          if (widget.useSampleStream)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                s.sampleStreamActive,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

          if (!isRunning)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.forestPine,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 58),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                _startWalkCheck();
              },
              icon: const Icon(Icons.play_arrow_rounded, size: 26),
              label: Text(widget.startButtonLabel ?? s.startWalkCheck),
            )
          else
            OutlinedButton.icon(
              onPressed: () {
                HapticFeedback.selectionClick();
                _stopWalkCheck();
              },
              icon: const Icon(Icons.stop_rounded, size: 24),
              label: Text(s.stopCheck),
            ),
        ],
      ),
    );
  }
}
