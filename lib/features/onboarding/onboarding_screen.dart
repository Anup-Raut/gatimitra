import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/app_router.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import '../../core/widgets/gatimitra_brand.dart';

/// Calm Bento onboarding flow:
/// - Step 0: Editorial Onboarding Splash with live `EN / हिं / म` switcher
/// - Step 1: Explicit DPDP Opt-In Consent (`POST /api/consent`)
/// - Step 2: Profile Setup (`POST /api/profiles`) + **1-Tap Demo Guest**
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0; // 0 = splash, 1 = consent, 2 = profile
  bool _consentChecked = false;
  bool _isBusy = false;
  String? _errorMessage;

  final _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  String _role = 'senior';

  void _goToStep(int step) {
    HapticFeedback.selectionClick();
    setState(() {
      _step = step;
      _errorMessage = null;
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  Future<void> _handleConsentContinue() async {
    final s = ref.read(appStringsProvider);
    if (!_consentChecked) {
      setState(() => _errorMessage = s.consentRequiredHint);
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final synced =
          await ref.read(activeSessionProvider.notifier).recordConsent();
      if (!mounted) return;
      if (!synced) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.consentOfflineNote)),
        );
      }
      setState(() => _isBusy = false);
      _goToStep(2);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = s.genericError;
      });
    }
  }

  Future<void> _handleSaveProfile() async {
    final s = ref.read(appStringsProvider);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await ref.read(activeSessionProvider.notifier).saveProfile(
            fullName: _nameController.text,
            age: int.parse(_ageController.text.trim()),
            heightCm: double.parse(_heightController.text.trim()),
            role: _role,
          );
      if (!mounted) return;
      context.go(AppRoutes.home);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = s.genericError;
      });
    }
  }

  Future<void> _handleDemoGuest() async {
    final s = ref.read(appStringsProvider);
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await ref.read(activeSessionProvider.notifier).createDemoGuest();
      if (!mounted) return;
      context.go(AppRoutes.home);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _errorMessage = s.genericError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final activeLang = ref.watch(localeProvider);
    final textTheme = Theme.of(context).textTheme;

    if (_step == 0) {
      return _buildSplashScreen(s, activeLang, textTheme);
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(
          context,
          customBack: () => _goToStep(_step - 1),
        ),
        title: Text(s.appTitle, overflow: TextOverflow.ellipsis),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppTheme.pastelMint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${s.stepOf} ${_step + 1} / 3',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.forestPine,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Subtle pill step progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_step + 1) / 3,
                  minHeight: 6,
                  backgroundColor: AppTheme.border,
                  valueColor:
                      const AlwaysStoppedAnimation(AppTheme.forestPine),
                ),
              ),
              const SizedBox(height: 22),

              if (_step == 1) _buildConsentStep(s, textTheme),
              if (_step == 2) _buildProfileStep(s, textTheme),

              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                BentoCard(
                  color: AppTheme.statusAlertBg,
                  borderColor: AppTheme.statusAlertBorder,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.statusAlertFg,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Step 0 — Organic sage/peach Bento Onboarding Splash with live language chip.
  Widget _buildSplashScreen(
    AppStrings s,
    AppLanguage activeLang,
    TextTheme textTheme,
  ) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.welcomePeach, AppTheme.welcomeSage],
          ),
        ),
        child: Stack(
          children: [
            // Soft organic abstract circles
            Positioned(
              top: -70,
              right: -60,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.pastelMint.withValues(alpha: 0.72),
                ),
              ),
            ),
            Positioned(
              bottom: 120,
              left: -80,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.pastelPeach.withValues(alpha: 0.65),
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 42,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top brand lockup + compact EN / हिंदी / मराठी toggle chip
                          Row(
                            children: [
                              const Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: GatiMitraLockup(height: 40),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _LanguageToggleChip(
                                activeLang: activeLang,
                                onSelect: (lang) {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(localeProvider.notifier)
                                      .setLanguage(lang);
                                },
                              ),
                            ],
                          ),

                          const SizedBox(height: 36),

                          // Editorial headline & calm subcopy
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppTheme.forestPine,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        s.wellnessIndexTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.forestPine,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                s.splashHeadline,
                                style: const TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800,
                                  height: 1.12,
                                  letterSpacing: -0.8,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                s.splashSubcopy,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: AppTheme.textSecondary,
                                  height: 1.48,
                                ),
                              ),
                              const SizedBox(height: 26),
                              Row(
                                children: [
                                  Expanded(
                                    child: BentoCard(
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
                                      borderColor: Colors.transparent,
                                      padding: const EdgeInsets.all(16),
                                      radius: 22,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            Icons.directions_walk_rounded,
                                            color: AppTheme.forestPine,
                                            size: 26,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            s.splashHighlightWalk,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: BentoCard(
                                      color:
                                          Colors.white.withValues(alpha: 0.92),
                                      borderColor: Colors.transparent,
                                      padding: const EdgeInsets.all(16),
                                      radius: 22,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Icon(
                                            Icons.favorite_outline_rounded,
                                            color: AppTheme.forestPine,
                                            size: 26,
                                          ),
                                          const SizedBox(height: 10),
                                          Text(
                                            s.splashHighlightFamily,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),

                          const SizedBox(height: 36),

                          // Full-width pill "Get Started" with dark circular arrow badge
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                elevation: 0,
                                child: InkWell(
                                  onTap: () => _goToStep(1),
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 64),
                                    padding: const EdgeInsets.fromLTRB(
                                        26, 8, 8, 8),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: const [
                                        AppTheme.floatingNavShadow,
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            s.getStarted,
                                            style: const TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: const BoxDecoration(
                                            color: AppTheme.darkCharcoal,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.arrow_forward_rounded,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.splashPrivacyFootnote,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConsentStep(AppStrings s, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.consentTitle, style: textTheme.headlineMedium),
        const SizedBox(height: 16),
        BentoCard(
          color: AppTheme.pastelMint,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.verified_user_rounded,
                    color: AppTheme.forestPine,
                    size: 28,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'DPDP Privacy Promise',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.forestPine,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.consentDisclosure,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                s.consentDetails,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        BentoCard(
          borderColor:
              _consentChecked ? AppTheme.forestPine : AppTheme.border,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: () {
            setState(() {
              _consentChecked = !_consentChecked;
              if (_consentChecked) _errorMessage = null;
            });
          },
          child: Row(
            children: [
              Checkbox(
                value: _consentChecked,
                activeColor: AppTheme.forestPine,
                onChanged: (value) {
                  setState(() {
                    _consentChecked = value ?? false;
                    if (_consentChecked) _errorMessage = null;
                  });
                },
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.consentCheckboxLabel,
                  style: textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          onPressed: _isBusy ? null : _handleConsentContinue,
          icon: const Icon(Icons.check_rounded, size: 22),
          label: Text(_isBusy ? s.saving : s.consentAgreeAndContinue),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : () => _goToStep(0),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
          label: Text(s.back),
        ),
      ],
    );
  }

  Widget _buildProfileStep(AppStrings s, TextTheme textTheme) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.profileSetupTitle, style: textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            s.profileSetupSubtitle,
            style: textTheme.bodyLarge?.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 18),

          // 1-Tap Demo Guest card (Blush Peach Bento)
          BentoCard(
            color: AppTheme.pastelPeach,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.darkCharcoal,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 56),
                  ),
                  onPressed: _isBusy ? null : _handleDemoGuest,
                  icon: const Icon(Icons.flash_on_rounded, size: 22),
                  label: Text(_isBusy ? s.saving : s.demoGuestButton),
                ),
                const SizedBox(height: 8),
                Text(
                  s.demoGuestSubtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: Divider(color: AppTheme.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  s.orDivider,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Expanded(child: Divider(color: AppTheme.border)),
            ],
          ),
          const SizedBox(height: 18),

          TextFormField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            style: const TextStyle(fontSize: 18, color: AppTheme.textPrimary),
            decoration: _inputDecoration(
              label: s.fullNameLabel,
              hint: s.fullNameHint,
              icon: Icons.person_outline_rounded,
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return s.validationName;
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            style: const TextStyle(fontSize: 18, color: AppTheme.textPrimary),
            decoration: _inputDecoration(
              label: s.ageLabel,
              hint: s.ageHint,
              icon: Icons.cake_outlined,
            ),
            validator: (value) {
              final age = int.tryParse((value ?? '').trim());
              if (age == null || age < 18 || age > 110) {
                return s.validationAge;
              }
              return null;
            },
          ),
          const SizedBox(height: 14),

          TextFormField(
            controller: _heightController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 18, color: AppTheme.textPrimary),
            decoration: _inputDecoration(
              label: s.heightLabel,
              hint: 'e.g. 158',
              helper: s.heightHelper,
              icon: Icons.height_rounded,
            ),
            validator: (value) {
              final height = double.tryParse((value ?? '').trim());
              if (height == null || height < 100 || height > 220) {
                return s.validationHeight;
              }
              return null;
            },
          ),
          const SizedBox(height: 18),

          Text(s.roleLabel, style: textTheme.titleMedium),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _RoleToggleButton(
                  label: s.roleSenior,
                  icon: Icons.elderly_rounded,
                  selected: _role == 'senior',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _role = 'senior');
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RoleToggleButton(
                  label: s.roleCaregiver,
                  icon: Icons.volunteer_activism_rounded,
                  selected: _role == 'caregiver',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _role = 'caregiver');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          FilledButton.icon(
            onPressed: _isBusy ? null : _handleSaveProfile,
            icon: const Icon(Icons.check_circle_outline_rounded, size: 22),
            label: Text(_isBusy ? s.saving : s.saveAndStart),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _isBusy ? null : () => _goToStep(1),
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            label: Text(s.back),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    String? helper,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      helperStyle: const TextStyle(
        fontSize: 15,
        color: AppTheme.textSecondary,
        fontWeight: FontWeight.w500,
      ),
      labelStyle: const TextStyle(fontSize: 17, color: AppTheme.textSecondary),
      prefixIcon: Icon(icon, color: AppTheme.forestPine, size: 22),
      filled: true,
      fillColor: AppTheme.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppTheme.border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppTheme.border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppTheme.forestPine, width: 2.0),
      ),
      errorStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    );
  }
}

class _LanguageToggleChip extends StatelessWidget {
  const _LanguageToggleChip({
    required this.activeLang,
    required this.onSelect,
  });

  final AppLanguage activeLang;
  final ValueChanged<AppLanguage> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.border, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: AppLanguage.values.map((lang) {
          final selected = lang == activeLang;
          return GestureDetector(
            onTap: () => onSelect(lang),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: selected ? AppTheme.darkCharcoal : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                lang.shortLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _RoleToggleButton extends StatelessWidget {
  const _RoleToggleButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.forestPine : AppTheme.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppTheme.forestPine : AppTheme.border,
              width: 1.2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: selected ? Colors.white : AppTheme.forestPine,
                size: 22,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
