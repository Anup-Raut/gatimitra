import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/gatimitra_brand.dart';
import 'demo_switcher_sheet.dart';

/// Settings screen with active profile summary, live Language Switcher
/// (EN / हिंदी / मराठी), and DPDP Right to Erasure ("Delete All My Data").
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isDeleting = false;

  Future<void> _confirmAndDelete() async {
    final s = ref.read(appStringsProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            s.deleteConfirmTitle,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          content: Text(
            s.deleteConfirmBody,
            style: const TextStyle(fontSize: 18, height: 1.45),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB3261E),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 56),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: Text(s.deleteConfirmAction),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(s.cancel),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    await ref.read(activeSessionProvider.notifier).eraseAllData();
    if (!mounted) return;
    context.go(AppRoutes.onboarding);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final activeLang = ref.watch(localeProvider);
    final profile = ref.watch(activeSessionProvider).profile;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(context),
        title: Text(
          s.settingsTitle,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Active profile summary
              if (profile != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.activeProfileTitle, style: textTheme.titleLarge),
                        const SizedBox(height: 10),
                        Text(
                          profile.fullName,
                          style: textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${profile.age} ${s.yearsOld}  •  '
                          '${profile.heightCm.round()} ${s.cmUnit}  •  '
                          '${profile.role == 'caregiver' ? s.roleCaregiver : s.roleSenior}',
                          style: textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Live Language Switcher
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.languageSwitcherTitle, style: textTheme.titleLarge),
                      const SizedBox(height: 14),
                      for (final lang in AppLanguage.values) ...[
                        _LanguageRowButton(
                          language: lang,
                          selected: lang == activeLang,
                          onTap: () => ref
                              .read(localeProvider.notifier)
                              .setLanguage(lang),
                        ),
                        if (lang != AppLanguage.values.last)
                          const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Privacy card (Soft Mint Bento)
              BentoCard(
                color: AppTheme.pastelMint,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          color: AppTheme.forestPine,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            s.privacyTitle,
                            style: textTheme.titleLarge?.copyWith(
                              color: AppTheme.forestPine,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.privacyBody,
                      style: textTheme.bodyLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Hackathon 30-day Demo Switcher card
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: DemoSwitcherContent(),
                ),
              ),
              const SizedBox(height: 22),

              // Red Delete All My Data button (DPDP Right to Erasure)
              Text(
                s.deleteDataDescription,
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFB3261E),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 58),
                ),
                onPressed: _isDeleting ? null : _confirmAndDelete,
                icon: const Icon(Icons.delete_forever_rounded, size: 26),
                label: Text(_isDeleting ? s.saving : s.deleteDataButton),
              ),
              const SizedBox(height: 22),

              // Quiet About / Brand footer card
              BentoCard(
                color: AppTheme.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const GatiMitraLockup(height: 28),
                    const SizedBox(height: 8),
                    Text(
                      'Version 1.0.0  •  Preventive Wellness Companion',
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 15,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Privacy-first: camera frames are processed strictly in memory and never stored or uploaded.',
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 14,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageRowButton extends StatelessWidget {
  const _LanguageRowButton({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.primaryContainer : AppTheme.background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border,
              width: selected ? 2.0 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  language.nativeName,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppTheme.primary : AppTheme.textPrimary,
                  ),
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? AppTheme.primary : AppTheme.textSecondary,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
