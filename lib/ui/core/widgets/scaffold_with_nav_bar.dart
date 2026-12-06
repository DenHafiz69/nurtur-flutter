import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/app_state/app_view_model.dart';
import '../../features/quick_log/views/quick_log_sheet.dart';
import '../../features/tracking/view_models/tracking_view_model.dart';
import '../theme/nurtur_colors.dart';
import 'dot_pattern_background.dart';

/// Persistent 5-tab bottom navigation shell with a floating Quick Log (+) FAB.
class ScaffoldWithNavBar extends StatelessWidget {
  const ScaffoldWithNavBar({
    required this.navigationShell,
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final StatefulNavigationShell navigationShell;
  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  void _goBranch(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _openQuickLog(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => QuickLogSheet(
        appViewModel: appViewModel,
        trackingViewModel: trackingViewModel,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;

    return ListenableBuilder(
      listenable: appViewModel,
      builder: (context, _) {
        final isDemo = appViewModel.settings.isDemoMode;
        return Scaffold(
          backgroundColor: colors.bg,
          floatingActionButton: navigationShell.currentIndex == 0
              ? FloatingActionButton(
                  key: const Key('quick_log_fab'),
                  onPressed: () => _openQuickLog(context),
                  tooltip: 'Quick log',
                  backgroundColor: colors.coral,
                  foregroundColor: colors.onCoral,
                  elevation: 3,
                  shape: const CircleBorder(),
                  child: const Icon(Icons.add_rounded, size: 30),
                )
              : null,
          body: DotPatternBackground(
            child: Column(
              children: [
                if (isDemo)
                  SafeArea(
                    bottom: false,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.butter,
                        border: Border(
                          bottom: BorderSide(color: colors.line),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Demo mode active',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: colors.ink),
                            ),
                          ),
                          TextButton(
                            onPressed: appViewModel.exitDemoMode,
                            style: TextButton.styleFrom(
                              foregroundColor: colors.coral,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              minimumSize: const Size(48, 36),
                            ),
                            child: const Text('Exit demo'),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(child: navigationShell),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.line)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  _NavItem(
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                    label: 'Home',
                    selected: navigationShell.currentIndex == 0,
                    onTap: () => _goBranch(0),
                  ),
                  _NavItem(
                    icon: Icons.photo_camera_outlined,
                    selectedIcon: Icons.photo_camera_rounded,
                    label: 'Album',
                    selected: navigationShell.currentIndex == 1,
                    onTap: () => _goBranch(1),
                  ),
                  _NavItem(
                    icon: Icons.history_rounded,
                    selectedIcon: Icons.history_rounded,
                    label: 'History',
                    selected: navigationShell.currentIndex == 2,
                    onTap: () => _goBranch(2),
                  ),
                  _NavItem(
                    icon: Icons.trending_up_rounded,
                    selectedIcon: Icons.trending_up_rounded,
                    label: 'Trends',
                    selected: navigationShell.currentIndex == 3,
                    onTap: () => _goBranch(3),
                  ),
                  _NavItem(
                    icon: Icons.tune_rounded,
                    selectedIcon: Icons.tune_rounded,
                    label: 'Settings',
                    selected: navigationShell.currentIndex == 4,
                    onTap: () => _goBranch(4),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final fg = selected ? colors.coral : colors.inkSoft;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? colors.surfaceSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? selectedIcon : icon, color: fg, size: 22),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
