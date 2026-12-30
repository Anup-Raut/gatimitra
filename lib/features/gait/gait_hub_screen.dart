import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bento_widgets.dart';
import 'camera_gait_screen.dart';
import 'imu_sway_screen.dart';

/// Unified Bento Gait & Balance hub mounted at `/gait`.
class GaitHubScreen extends ConsumerStatefulWidget {
  const GaitHubScreen({
    super.key,
    this.initialMode = 0,
  });

  final int initialMode;

  @override
  ConsumerState<GaitHubScreen> createState() => _GaitHubScreenState();
}

class _GaitHubScreenState extends ConsumerState<GaitHubScreen> {
  late int _selectedMode;
  bool _useSampleStream = false;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialMode;
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        toolbarHeight: 68,
        leading: buildSafeBackButton(context),
        title: Row(
          children: [
            Hero(
              tag: 'hero-gait',
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppTheme.pastelMint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.directions_walk_rounded,
                  color: AppTheme.forestPine,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                s.gaitHubTitle,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (_selectedMode == 0)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: _useSampleStream
                      ? AppTheme.secondary
                      : AppTheme.forestPine,
                  minimumSize: const Size(48, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _useSampleStream = !_useSampleStream);
                },
                icon: Icon(
                  _useSampleStream
                      ? Icons.stop_circle_outlined
                      : Icons.science_rounded,
                  size: 20,
                ),
                label: Text(
                  _useSampleStream ? 'ON' : 'Sample',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sleek Bento pill switcher (Camera Walk | Balance Sway)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _PillTab(
                        icon: Icons.videocam_rounded,
                        label: s.modeCameraTab,
                        selected: _selectedMode == 0,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedMode = 0);
                        },
                      ),
                    ),
                    Expanded(
                      child: _PillTab(
                        icon: Icons.balance_rounded,
                        label: s.modeImuTab,
                        selected: _selectedMode == 1,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedMode = 1);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_selectedMode == 0 && !_useSampleStream)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.secondary,
                    minimumSize: const Size(double.infinity, 48),
                    side: const BorderSide(
                      color: AppTheme.secondary,
                      width: 1.4,
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _useSampleStream = true);
                  },
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  label: Text(
                    s.sampleStreamButton,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              ),

            Expanded(
              child: _selectedMode == 0
                  ? CameraGaitScreen(useSampleStream: _useSampleStream)
                  : const ImuSwayScreen(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  const _PillTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppTheme.darkCharcoal : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? Colors.white : AppTheme.textSecondary,
              size: 19,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppTheme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
