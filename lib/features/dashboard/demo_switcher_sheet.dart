import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';

/// Opens the Hackathon Demo Switcher modal bottom sheet.
Future<void> showDemoSwitcherSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => const SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: DemoSwitcherContent(closeSheetOnDone: true),
      ),
    ),
  );
}

/// Reusable 1-tap 30-day Demo Profile Switcher card / bottom-sheet body.
class DemoSwitcherContent extends ConsumerStatefulWidget {
  const DemoSwitcherContent({
    super.key,
    this.closeSheetOnDone = false,
  });

  final bool closeSheetOnDone;

  @override
  ConsumerState<DemoSwitcherContent> createState() =>
      _DemoSwitcherContentState();
}

class _DemoSwitcherContentState extends ConsumerState<DemoSwitcherContent> {
  String? _loadingPreset;

  Future<void> _loadPreset(String preset) async {
    final s = ref.read(appStringsProvider);
    setState(() => _loadingPreset = preset);

    try {
      final profile =
          await ref.read(apiServiceProvider).seedDemoPreset(preset);
      await ref.read(activeSessionProvider.notifier).switchToProfile(profile);
      ref.invalidate(userSessionsProvider);
      if (!mounted) return;
      if (widget.closeSheetOnDone) {
        Navigator.of(context).pop();
      }
      context.go(AppRoutes.dashboard);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.genericError,
            style: const TextStyle(fontSize: 18),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingPreset = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.auto_graph_rounded,
                color: AppTheme.primary, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(s.demoSwitcherTitle, style: textTheme.titleLarge),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(s.demoSwitcherSubtitle, style: textTheme.bodyMedium),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF0E5A2B),
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 56),
          ),
          onPressed: _loadingPreset != null ? null : () => _loadPreset('stable'),
          icon: const Icon(Icons.verified_rounded, size: 24),
          label: Text(
            _loadingPreset == 'stable' ? s.saving : s.demoStableButton,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.secondary,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 56),
          ),
          onPressed: _loadingPreset != null ? null : () => _loadPreset('drift'),
          icon: const Icon(Icons.trending_down_rounded, size: 24),
          label: Text(
            _loadingPreset == 'drift' ? s.saving : s.demoDriftButton,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
