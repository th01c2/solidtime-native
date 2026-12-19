import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models.dart';
import '../store.dart';

class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.store, required super.child});

  final AppStore store;

  static AppStore of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this context.');
    return scope!.store;
  }

  @override
  bool updateShouldNotify(covariant AppScope oldWidget) =>
      store != oldWidget.store;
}

String destinationTitle(AppDestination destination) => switch (destination) {
  AppDestination.dashboard => 'Dashboard',
  AppDestination.time => 'Time',
  AppDestination.calendar => 'Calendar',
  AppDestination.timesheet => 'Timesheet',
  AppDestination.reporting ||
  AppDestination.reportingDetailed ||
  AppDestination.reportingShared => 'Reporting',
  AppDestination.projects => 'Projects',
  AppDestination.clients => 'Clients',
  AppDestination.members => 'Members',
  AppDestination.tags => 'Tags',
  AppDestination.importExport => 'Import / Export',
  AppDestination.settings => 'Settings',
};

IconData destinationIcon(AppDestination destination) => switch (destination) {
  AppDestination.dashboard => Icons.home_filled,
  AppDestination.time => Icons.access_time_filled,
  AppDestination.calendar => Icons.calendar_month_rounded,
  AppDestination.timesheet => Icons.grid_on_rounded,
  AppDestination.reporting ||
  AppDestination.reportingDetailed ||
  AppDestination.reportingShared => Icons.bar_chart_rounded,
  AppDestination.projects => Icons.folder_rounded,
  AppDestination.clients => Icons.account_circle_rounded,
  AppDestination.members => Icons.groups_rounded,
  AppDestination.tags => Icons.sell_rounded,
  AppDestination.importExport => Icons.swap_horiz_rounded,
  AppDestination.settings => Icons.settings_rounded,
};

/// The web app's `MainContainer`: 8/16/24 px horizontal gutters at the
/// Tailwind sm/lg breakpoints.
class MainContainer extends StatelessWidget {
  const MainContainer({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    if (padding != null) {
      return Padding(padding: padding!, child: child);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 1024
            ? 24.0
            : constraints.maxWidth >= 640
            ? 16.0
            : 8.0;
        return Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontal),
          child: child,
        );
      },
    );
  }
}

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1024) {
          return Scaffold(
            backgroundColor: SolidPalette.of(context).background,
            body: Row(
              children: [
                SizedBox(
                  width: 230,
                  child: RepaintBoundary(
                    child: SolidSidebar(
                      store: store,
                      onNavigate: store.selectDestination,
                    ),
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(
                          color: SolidPalette.of(context).border,
                        ),
                      ),
                    ),
                    child: _ContentFrame(store: store, child: child),
                  ),
                ),
              ],
            ),
          );
        }
        return _MobileShell(store: store, child: child);
      },
    );
  }
}

class _MobileShell extends StatefulWidget {
  const _MobileShell({required this.store, required this.child});

  final AppStore store;
  final Widget child;

  @override
  State<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<_MobileShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: p.background,
      drawer: Drawer(
        width: 280,
        backgroundColor: p.chrome,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(),
        child: SafeArea(
          child: SolidSidebar(
            store: widget.store,
            onNavigate: (destination) {
              Navigator.of(context).pop();
              widget.store.selectDestination(destination);
            },
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _MobileTopBar(
              store: widget.store,
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            Expanded(
              child: _ContentFrame(store: widget.store, child: widget.child),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({required this.store, required this.onOpenDrawer});

  final AppStore store;
  final VoidCallback onOpenDrawer;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: p.background,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          SolidIconButton(
            tooltip: 'Open navigation',
            icon: Icons.view_sidebar_rounded,
            size: 28,
            iconSize: 17,
            onPressed: onOpenDrawer,
          ),
          const Spacer(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: _OrganizationSwitcher(store: store),
          ),
          const SizedBox(width: 4),
          SolidIconButton(
            tooltip: 'Search',
            icon: Icons.search_rounded,
            size: 28,
            iconSize: 16,
            onPressed: () => _showCommandPalette(
              context,
              store,
              onNavigate: (value) {
                Navigator.of(context).pop();
                store.selectDestination(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ContentFrame extends StatelessWidget {
  const _ContentFrame({required this.store, required this.child});

  final AppStore store;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            if (store.loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(child: child),
          ],
        ),
        if (store.errorMessage != null || store.statusMessage != null)
          Positioned(
            right: 16,
            bottom: 16,
            child: _NotificationToast(
              message: store.errorMessage ?? store.statusMessage!,
              error: store.errorMessage != null,
              onClose: store.clearMessage,
            ),
          ),
      ],
    );
  }
}

class _NotificationToast extends StatelessWidget {
  const _NotificationToast({
    required this.message,
    required this.error,
    required this.onClose,
  });

  final String message;
  final bool error;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final color = error ? p.danger : p.success;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Material(
        color: p.elevated,
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: p.cardBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                error
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  message,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SolidIconButton(
                tooltip: 'Dismiss',
                icon: Icons.close_rounded,
                size: 26,
                iconSize: 15,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SolidSidebar extends StatelessWidget {
  const SolidSidebar({
    super.key,
    required this.store,
    required this.onNavigate,
  });

  final AppStore store;
  final ValueChanged<AppDestination> onNavigate;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Material(
      color: p.chrome,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: _OrganizationSwitcher(store: store)),
                const SizedBox(width: 4),
                SolidIconButton(
                  tooltip: 'Search',
                  icon: Icons.search_rounded,
                  size: 28,
                  iconSize: 16,
                  onPressed: () => _showCommandPalette(
                    context,
                    store,
                    onNavigate: onNavigate,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: p.border),
            _SidebarTimer(store: store, onNavigate: onNavigate),
            Divider(height: 1, color: p.border),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const SizedBox(height: 8),
                  _SidebarItem(
                    title: 'Dashboard',
                    icon: destinationIcon(AppDestination.dashboard),
                    active: store.destination == AppDestination.dashboard,
                    onTap: () => onNavigate(AppDestination.dashboard),
                  ),
                  _SidebarItem(
                    title: 'Time',
                    icon: destinationIcon(AppDestination.time),
                    active: store.destination == AppDestination.time,
                    onTap: () => onNavigate(AppDestination.time),
                  ),
                  _SidebarItem(
                    title: 'Calendar',
                    icon: destinationIcon(AppDestination.calendar),
                    active: store.destination == AppDestination.calendar,
                    onTap: () => onNavigate(AppDestination.calendar),
                  ),
                  _SidebarItem(
                    title: 'Timesheet',
                    icon: destinationIcon(AppDestination.timesheet),
                    active: store.destination == AppDestination.timesheet,
                    onTap: () => onNavigate(AppDestination.timesheet),
                  ),
                  _ReportingNavigation(
                    destination: store.destination,
                    onNavigate: onNavigate,
                  ),
                  const _SidebarSectionLabel('Manage'),
                  _SidebarItem(
                    title: 'Projects',
                    icon: destinationIcon(AppDestination.projects),
                    active: store.destination == AppDestination.projects,
                    onTap: () => onNavigate(AppDestination.projects),
                  ),
                  _SidebarItem(
                    title: 'Clients',
                    icon: destinationIcon(AppDestination.clients),
                    active: store.destination == AppDestination.clients,
                    onTap: () => onNavigate(AppDestination.clients),
                  ),
                  _SidebarItem(
                    title: 'Members',
                    icon: destinationIcon(AppDestination.members),
                    active: store.destination == AppDestination.members,
                    onTap: () => onNavigate(AppDestination.members),
                  ),
                  _SidebarItem(
                    title: 'Tags',
                    icon: destinationIcon(AppDestination.tags),
                    active: store.destination == AppDestination.tags,
                    onTap: () => onNavigate(AppDestination.tags),
                  ),
                  const _SidebarSectionLabel('Admin'),
                  _SidebarItem(
                    title: 'Import / Export',
                    icon: destinationIcon(AppDestination.importExport),
                    active: store.destination == AppDestination.importExport,
                    onTap: () => onNavigate(AppDestination.importExport),
                  ),
                  _SidebarItem(
                    title: 'Settings',
                    icon: destinationIcon(AppDestination.settings),
                    active: store.destination == AppDestination.settings,
                    onTap: () => onNavigate(AppDestination.settings),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: p.border),
            const SizedBox(height: 12),
            _ProfileFooter(store: store, onNavigate: onNavigate),
          ],
        ),
      ),
    );
  }
}

class _OrganizationSwitcher extends StatelessWidget {
  const _OrganizationSwitcher({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final organization = store.organization;
    final name = organization?.name.trim() ?? '';
    return PopupMenuButton<String>(
      tooltip: 'Switch organization',
      offset: const Offset(0, 34),
      onSelected: (value) {
        if (value == '__settings__') {
          store.selectDestination(AppDestination.settings);
          return;
        }
        if (value.startsWith('organization:')) {
          store.selectOrganization(value.substring('organization:'.length));
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Manage Organization',
            style: TextStyle(
              color: p.textTertiary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        PopupMenuItem<String>(
          value: '__settings__',
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Icon(Icons.settings_rounded, size: 18, color: p.textTertiary),
              const SizedBox(width: 9),
              const Text('Organization Settings'),
            ],
          ),
        ),
        if (store.memberships.length > 1) const PopupMenuDivider(),
        if (store.memberships.length > 1)
          PopupMenuItem<String>(
            enabled: false,
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'Switch Organizations',
              style: TextStyle(
                color: p.textTertiary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        if (store.memberships.length > 1)
          for (final membership in store.memberships)
            PopupMenuItem<String>(
              value: 'organization:${membership.organization.id}',
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(
                    membership.organization.id == organization?.id
                        ? Icons.check_circle_rounded
                        : Icons.arrow_forward_rounded,
                    size: 18,
                    color: membership.organization.id == organization?.id
                        ? p.success
                        : p.textTertiary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      membership.organization.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
      ],
      child: SizedBox(
        height: 28,
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A8A),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                name.isEmpty ? 'S' : name[0].toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                name.isEmpty ? 'Solidtime' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 17,
              color: p.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarTimer extends StatefulWidget {
  const _SidebarTimer({required this.store, required this.onNavigate});

  final AppStore store;
  final ValueChanged<AppDestination> onNavigate;

  @override
  State<_SidebarTimer> createState() => _SidebarTimerState();
}

class _SidebarTimerState extends State<_SidebarTimer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.store.activeTimeEntry?.isRunning == true) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final active = widget.store.activeTimeEntry;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current Timer',
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  formatDuration(active?.durationSeconds() ?? 0),
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          _TrackerButton(
            active: active != null,
            size: 32,
            onPressed: widget.store.loading
                ? null
                : () {
                    if (active == null) {
                      if (widget.store.destination == AppDestination.time) {
                        widget.onNavigate(AppDestination.time);
                      } else {
                        widget.store.startTimer(description: '');
                      }
                    } else {
                      widget.store.stopTimer();
                    }
                  },
          ),
        ],
      ),
    );
  }
}

class _ReportingNavigation extends StatefulWidget {
  const _ReportingNavigation({
    required this.destination,
    required this.onNavigate,
  });

  final AppDestination destination;
  final ValueChanged<AppDestination> onNavigate;

  @override
  State<_ReportingNavigation> createState() => _ReportingNavigationState();
}

class _ReportingNavigationState extends State<_ReportingNavigation> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final current =
        widget.destination == AppDestination.reporting ||
        widget.destination == AppDestination.reportingDetailed ||
        widget.destination == AppDestination.reportingShared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SidebarItem(
          title: 'Reporting',
          icon: destinationIcon(AppDestination.reporting),
          active: current && !_expanded,
          trailing: AnimatedRotation(
            turns: _expanded ? 0 : -0.25,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: p.textSecondary,
            ),
          ),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.hardEdge,
          child: _expanded
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(28, 2, 0, 2),
                  child: Container(
                    padding: const EdgeInsets.only(left: 12),
                    decoration: BoxDecoration(
                      border: Border(left: BorderSide(color: p.cardBorder)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SidebarSubItem(
                          title: 'Overview',
                          active:
                              widget.destination == AppDestination.reporting,
                          onTap: () =>
                              widget.onNavigate(AppDestination.reporting),
                        ),
                        _SidebarSubItem(
                          title: 'Detailed',
                          active:
                              widget.destination ==
                              AppDestination.reportingDetailed,
                          onTap: () => widget.onNavigate(
                            AppDestination.reportingDetailed,
                          ),
                        ),
                        _SidebarSubItem(
                          title: 'Shared',
                          active:
                              widget.destination ==
                              AppDestination.reportingShared,
                          onTap: () =>
                              widget.onNavigate(AppDestination.reportingShared),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _SidebarSectionLabel extends StatelessWidget {
  const _SidebarSectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 6),
      child: Text(
        label,
        style: TextStyle(
          color: p.textTertiary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.title,
    required this.icon,
    required this.active,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: active ? p.tertiary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(6),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            hoverColor: p.tertiary.withValues(alpha: 0.76),
            child: SizedBox(
              height: 28,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: active ? p.textTertiary : p.textQuaternary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: active ? p.textPrimary : p.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    trailing ?? const SizedBox.shrink(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarSubItem extends StatelessWidget {
  const _SidebarSubItem({
    required this.title,
    required this.active,
    required this.onTap,
  });

  final String title;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: active ? p.tertiary : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          hoverColor: p.tertiary.withValues(alpha: 0.76),
          child: SizedBox(
            height: 26,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: TextStyle(
                    color: active ? p.textPrimary : p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileFooter extends StatelessWidget {
  const _ProfileFooter({required this.store, required this.onNavigate});

  final AppStore store;
  final ValueChanged<AppDestination> onNavigate;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final user = store.user;
    return Row(
      children: [
        PopupMenuButton<String>(
          tooltip: 'Manage account',
          offset: const Offset(0, -92),
          onSelected: (value) {
            if (value == 'profile') {
              onNavigate(AppDestination.settings);
            } else if (value == 'logout') {
              store.logout();
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              enabled: false,
              height: 30,
              child: Text(
                'Manage Account',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
            PopupMenuItem(
              value: 'profile',
              height: 36,
              child: Row(
                children: [
                  Icon(
                    Icons.account_circle_rounded,
                    size: 18,
                    color: p.textTertiary,
                  ),
                  const SizedBox(width: 9),
                  const Text('Profile Settings'),
                ],
              ),
            ),
            PopupMenuDivider(height: 8),
            PopupMenuItem(
              value: 'logout',
              height: 36,
              child: Row(
                children: [
                  Icon(Icons.logout_rounded, size: 18, color: p.textTertiary),
                  const SizedBox(width: 9),
                  const Text('Log Out'),
                ],
              ),
            ),
          ],
          child: _UserAvatar(user: user, size: 28),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              hoverColor: p.tertiary.withValues(alpha: 0.7),
              onTap: () => onNavigate(AppDestination.settings),
              child: SizedBox(
                height: 28,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Profile Settings',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.settings_rounded,
                      size: 16,
                      color: p.textQuaternary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar({required this.user, required this.size});

  final SolidtimeUser? user;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rawUrl = user?.profilePhotoUrl ?? '';
    final name = user?.name ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 2),
      child: SizedBox.square(
        dimension: size,
        child: rawUrl.isNotEmpty
            ? Image.network(
                rawUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    _InitialsAvatar(name: name, size: size),
              )
            : _InitialsAvatar(name: name, size: size),
      ),
    );
  }
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.name, required this.size});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return ColoredBox(
      color: p.quaternary,
      child: Center(
        child: Text(
          name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
          style: TextStyle(
            color: p.textPrimary,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

Future<void> _showCommandPalette(
  BuildContext context,
  AppStore store, {
  required ValueChanged<AppDestination> onNavigate,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CommandPalette(store: store, onNavigate: onNavigate),
  );
}

class _CommandPalette extends StatefulWidget {
  const _CommandPalette({required this.store, required this.onNavigate});

  final AppStore store;
  final ValueChanged<AppDestination> onNavigate;

  @override
  State<_CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<_CommandPalette> {
  final _controller = TextEditingController();

  static const _destinations = <AppDestination>[
    AppDestination.dashboard,
    AppDestination.time,
    AppDestination.calendar,
    AppDestination.timesheet,
    AppDestination.reporting,
    AppDestination.reportingDetailed,
    AppDestination.projects,
    AppDestination.clients,
    AppDestination.members,
    AppDestination.tags,
    AppDestination.importExport,
    AppDestination.settings,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final query = _controller.text.trim().toLowerCase();
    final results = _destinations
        .where((destination) {
          final title = destinationTitle(destination).toLowerCase();
          return query.isEmpty || title.contains(query);
        })
        .toList(growable: false);
    return Dialog(
      alignment: Alignment.topCenter,
      insetPadding: const EdgeInsets.fromLTRB(16, 72, 16, 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.cardBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 540),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: TextField(
                controller: _controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Jump to…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide(color: p.cardBorder),
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: p.cardBorder),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 4),
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final destination = results[index];
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      hoverColor: p.tertiary,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onNavigate(destination);
                      },
                      child: SizedBox(
                        height: 40,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              Icon(
                                destinationIcon(destination),
                                size: 17,
                                color: p.textTertiary,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                destination == AppDestination.reporting
                                    ? 'Reporting · Overview'
                                    : destination ==
                                          AppDestination.reportingDetailed
                                    ? 'Reporting · Detailed'
                                    : destinationTitle(destination),
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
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
}

class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: p.textTertiary),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class SolidPageTopBar extends StatelessWidget {
  const SolidPageTopBar({
    super.key,
    required this.child,
    this.bottomBorder = true,
    this.verticalPadding = 20,
  });

  final Widget child;
  final bool bottomBorder;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.background,
        border: bottomBorder
            ? Border(bottom: BorderSide(color: p.border))
            : null,
      ),
      child: MainContainer(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: verticalPadding),
          child: child,
        ),
      ),
    );
  }
}

class SolidTabBar extends StatelessWidget {
  const SolidTabBar({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 4, runSpacing: 4, children: children);
  }
}

class SolidTabItem extends StatelessWidget {
  const SolidTabItem({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: active ? p.card : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: active ? p.inputBorder : p.cardBorder),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          hoverColor: p.tertiary,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 130),
              curve: Curves.easeOutCubic,
              style: TextStyle(
                color: active ? p.textPrimary : p.textTertiary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              child: Text(label),
            ),
          ),
        ),
      ),
    );
  }
}

class PageCanvas extends StatelessWidget {
  const PageCanvas({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    required this.child,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth < 650 ? 16.0 : 28.0;
        return SingleChildScrollView(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1500),
              child: Padding(
                padding: EdgeInsets.fromLTRB(horizontal, 24, horizontal, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 20,
                                  height: 28 / 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle!,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (actions.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            children: actions,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 20),
                    child,
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class AdaptiveMetricGrid extends StatelessWidget {
  const AdaptiveMetricGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth >= 1080
            ? 4
            : constraints.maxWidth >= 600
            ? 2
            : 1;
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing * (count - 1)) / count;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.radius = 8,
    this.shadow = false,
    this.border = true,
    this.background,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool shadow;
  final bool border;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background ?? p.card,
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: p.cardBorder) : null,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.15 : 0.025),
                  blurRadius: dark ? 7 : 6,
                  offset: Offset(0, dark ? 4 : 3),
                ),
                if (!dark)
                  const BoxShadow(
                    color: Color(0x0B000000),
                    blurRadius: 1,
                    offset: Offset(0, 1),
                  ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

class SolidCardTitle extends StatelessWidget {
  const SolidCardTitle({
    super.key,
    required this.title,
    this.icon,
    this.actions,
  });

  final String title;
  final IconData? icon;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: p.textTertiary),
            const SizedBox(width: 8),
          ],
          Text(
            title,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          ...?actions,
        ],
      ),
    );
  }
}

class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.compact = false,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool compact;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final disabled = onPressed == null || loading;
    final height = compact ? 32.0 : 36.0;
    return FilledButton(
      onPressed: disabled ? null : onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.primaryButtonBorder)),
        foregroundColor: WidgetStatePropertyAll(p.primaryButtonText),
        textStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Inter',
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return p.primaryButtonBackground.withValues(alpha: 0.45);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)) {
            return p.primaryButtonBackgroundHover;
          }
          return p.primaryButtonBackground;
        }),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: p.primaryButtonText,
              ),
            )
          else if (icon != null)
            Icon(icon, size: 16),
          if (loading || icon != null) const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}

class SecondaryActionButton extends StatelessWidget {
  const SecondaryActionButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.compact = false,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool compact;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final height = compact ? 32.0 : 36.0;
    return OutlinedButton(
      onPressed: onPressed == null || loading ? null : onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: compact ? 10 : 12),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.cardBorder)),
        foregroundColor: WidgetStatePropertyAll(p.textPrimary),
        textStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Inter',
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.pressed)) {
            return p.tertiary;
          }
          return p.card;
        }),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 1.8),
            )
          else if (icon != null)
            Icon(icon, size: 16, color: p.textTertiary),
          if (loading || icon != null) const SizedBox(width: 6),
          Text(label),
        ],
      ),
    );
  }
}

class GhostActionButton extends StatelessWidget {
  const GhostActionButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: p.textSecondary,
        minimumSize: Size(0, compact ? 30 : 34),
        padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: compact ? 12 : 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: p.textTertiary),
            const SizedBox(width: 6),
          ],
          Text(label),
        ],
      ),
    );
  }
}

class SolidIconButton extends StatelessWidget {
  const SolidIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 36,
    this.iconSize = 17,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: iconSize, color: color ?? p.textTertiary),
      padding: EdgeInsets.zero,
      constraints: BoxConstraints.tightFor(width: size, height: size),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        hoverColor: p.tertiary,
      ),
    );
  }
}

class _TrackerButton extends StatelessWidget {
  const _TrackerButton({
    required this.active,
    required this.size,
    required this.onPressed,
  });

  final bool active;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Material(
      color: p.quaternary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        hoverColor: p.tertiary,
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            active ? Icons.stop_rounded : Icons.play_arrow_rounded,
            size: size * 0.45,
            color: p.textTertiary,
          ),
        ),
      ),
    );
  }
}

class SolidBadge extends StatelessWidget {
  const SolidBadge({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final foreground = color ?? p.textPrimary;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 6 : 8,
        vertical: dense ? 2 : 4,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: p.inputBorder),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: dense ? 11 : 13, color: p.textTertiary),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: dense ? 11 : 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class ProjectDot extends StatelessWidget {
  const ProjectDot({super.key, required this.color, this.size = 10});

  final String color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final parsed = int.tryParse(color.replaceFirst('#', ''), radix: 16);
    final resolved = parsed == null
        ? SolidPalette.of(context).textTertiary
        : Color(parsed | 0xFF000000);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: resolved,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: resolved.withValues(alpha: 0.2), spreadRadius: 2),
        ],
      ),
    );
  }
}

class SolidProjectBadge extends StatelessWidget {
  const SolidProjectBadge({
    super.key,
    required this.name,
    this.color,
    this.clientName,
    this.taskName,
  });

  final String name;
  final String? color;
  final String? clientName;
  final String? taskName;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: p.inputBorder),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProjectDot(color: color ?? '#717171', size: 9),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (taskName != null) ...[
            const SizedBox(width: 2),
            Icon(Icons.chevron_right_rounded, size: 14, color: p.textSecondary),
            Flexible(
              child: Text(
                taskName!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ] else if (clientName != null) ...[
            const SizedBox(width: 6),
            Text(
              '· $clientName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.textTertiary, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.caption,
    this.accent,
  });

  final String label;
  final String value;
  final IconData? icon;
  final String? caption;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (icon != null)
                Icon(icon, size: 16, color: accent ?? p.textQuaternary),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  value,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 20,
                    height: 28 / 20,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              if (caption != null)
                Text(
                  caption!,
                  style: TextStyle(color: p.textTertiary, fontSize: 11),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class SolidPill extends StatelessWidget {
  const SolidPill({
    super.key,
    required this.label,
    this.icon,
    this.active = false,
    this.trailing,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool active;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final content = Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? p.tertiary : p.card,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.inputBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: active ? p.accent : p.textQuaternary),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: active ? p.textPrimary : p.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 5), trailing!],
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        hoverColor: p.tertiary,
        onTap: onTap,
        child: content,
      ),
    );
  }
}

class SolidCheckbox extends StatelessWidget {
  const SolidCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
        onTap: () => onChanged(!value),
        child: SizedBox.square(
          dimension: 16,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: value ? p.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: value ? p.accent : p.inputBorder),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 100),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: animation,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: value
                  ? Icon(
                      Icons.check_rounded,
                      key: const ValueKey('checked'),
                      size: 13,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? const Color(0xFF0F0F0F)
                          : Colors.white,
                    )
                  : const SizedBox.shrink(key: ValueKey('unchecked')),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: p.textQuaternary),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 3),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      ),
    );
  }
}

void showAppDialog({
  required BuildContext context,
  required Widget child,
  double maxWidth = 520,
}) {
  showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    ),
  );
}
