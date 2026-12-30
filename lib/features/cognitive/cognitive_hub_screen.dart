import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import 'cognitive_models.dart';
import 'cognitive_result_view.dart';
import 'digit_span_game.dart';
import 'reaction_time_game.dart';

enum _CogFlow { hub, reaction, digitSpan, result }

/// Cognitive Mini-Games Hub mounted at `/cognitive`.
class CognitiveHubScreen extends ConsumerStatefulWidget {
  const CognitiveHubScreen({super.key});

  @override
  ConsumerState<CognitiveHubScreen> createState() => _CognitiveHubScreenState();
}

class _CognitiveHubScreenState extends ConsumerState<CognitiveHubScreen> {
  _CogFlow _flow = _CogFlow.hub;
  bool _combinedMode = false;
  ReactionTimeResult? _rtResult;
  DigitSpanResult? _dsResult;

  void _resetToHub() {
    setState(() {
      _flow = _CogFlow.hub;
      _combinedMode = false;
      _rtResult = null;
      _dsResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(
          context,
          customBack: _flow == _CogFlow.hub ? null : _resetToHub,
        ),
        title: Row(
          children: [
            Hero(
              tag: 'hero-cognitive',
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.pastelLavender,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.psychology_alt_rounded,
                  color: AppTheme.textPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.cogHubTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: switch (_flow) {
          _CogFlow.hub => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.cogHubIntro, style: textTheme.bodyLarge),
                  const SizedBox(height: 18),
                  _CogCard(
                    icon: Icons.play_circle_filled_rounded,
                    iconBg: AppTheme.pastelLavender,
                    iconColor: AppTheme.forestPine,
                    title: s.cogCombinedTitle,
                    subtitle: s.cogCombinedSubtitle,
                    highlighted: true,
                    onTap: () => setState(() {
                      _combinedMode = true;
                      _rtResult = null;
                      _dsResult = null;
                      _flow = _CogFlow.reaction;
                    }),
                  ),
                  const SizedBox(height: 14),
                  _CogCard(
                    icon: Icons.flash_on_rounded,
                    iconBg: AppTheme.pastelMint,
                    iconColor: AppTheme.forestPine,
                    title: s.cogReactionTitle,
                    subtitle: s.cogReactionSubtitle,
                    onTap: () => setState(() {
                      _combinedMode = false;
                      _rtResult = null;
                      _dsResult = null;
                      _flow = _CogFlow.reaction;
                    }),
                  ),
                  const SizedBox(height: 14),
                  _CogCard(
                    icon: Icons.dialpad_rounded,
                    iconBg: AppTheme.pastelPeach,
                    iconColor: AppTheme.textPrimary,
                    title: s.cogDigitTitle,
                    subtitle: s.cogDigitSubtitle,
                    onTap: () => setState(() {
                      _combinedMode = false;
                      _rtResult = null;
                      _dsResult = null;
                      _flow = _CogFlow.digitSpan;
                    }),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    s.disclaimerFooter,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          _CogFlow.reaction => ReactionTimeGame(
              onComplete: (res) {
                setState(() {
                  _rtResult = res;
                  _flow = _combinedMode ? _CogFlow.digitSpan : _CogFlow.result;
                });
              },
            ),
          _CogFlow.digitSpan => DigitSpanGame(
              onComplete: (res) {
                setState(() {
                  _dsResult = res;
                  _flow = _CogFlow.result;
                });
              },
            ),
          _CogFlow.result => CognitiveResultView(
              result: CognitiveResult(
                reactionTime: _rtResult,
                digitSpan: _dsResult,
              ),
              onRunAgain: _resetToHub,
            ),
        },
      ),
    );
  }
}

class _CogCard extends StatelessWidget {
  const _CogCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return BentoCard(
      color: highlighted ? AppTheme.pastelLavender : AppTheme.surface,
      borderColor: highlighted ? Colors.transparent : AppTheme.border,
      padding: const EdgeInsets.all(18),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: highlighted
                    ? Colors.white.withValues(alpha: 0.9)
                    : iconBg,
                borderRadius: BorderRadius.circular(AppTheme.iconSquareRadius),
              ),
              child: Icon(icon, color: iconColor, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(subtitle, style: textTheme.bodyMedium),
                ],
              ),
            ),
            const Icon(
              Icons.north_east_rounded,
              size: 22,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
