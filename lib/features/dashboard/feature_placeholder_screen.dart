import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';

/// Clean accessible placeholder screen for Phase 3–5 wellness modules.
class FeaturePlaceholderScreen extends ConsumerWidget {
  const FeaturePlaceholderScreen({
    super.key,
    required this.icon,
    required this.featureKey,
  });

  final IconData icon;
  final String featureKey;

  String _titleFor(AppStrings s) {
    switch (featureKey) {
      case 'gait':
        return s.cardGaitTitle;
      case 'cognitive':
        return s.cardCognitiveTitle;
      case 'dual_task':
        return s.cardDualTaskTitle;
      case 'dashboard':
        return s.cardDashboardTitle;
      default:
        return s.appTitle;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProvider);
    final textTheme = Theme.of(context).textTheme;
    final title = _titleFor(s);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: IconButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.home);
            }
          },
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          icon: const Icon(Icons.arrow_back_rounded, size: 28),
        ),
        title: Text(title, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(icon, size: 46, color: AppTheme.primary),
                ),
              ),
              const SizedBox(height: 22),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE6D9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s.comingSoonBadge,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.secondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                s.placeholderBody,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: () => context.go(AppRoutes.home),
                icon: const Icon(Icons.home_rounded, size: 24),
                label: Text(s.backToHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
