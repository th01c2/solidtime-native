import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../store.dart';

class AppScope extends InheritedNotifier<AppStore> {
  const AppScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this context.');
    return scope!.notifier!;
  }
}

String destinationTitle(AppDestination destination) => switch (destination) {
  AppDestination.dashboard => 'Dashboard',
  AppDestination.time => 'Time',
  AppDestination.calendar => 'Calendar',
  AppDestination.timesheet => 'Timesheet',
  AppDestination.reporting => 'Reporting',
  AppDestination.projects => 'Projects',
  AppDestination.clients => 'Clients',
  AppDestination.tags => 'Tags',
  AppDestination.members => 'Members',
  AppDestination.settings => 'Settings',
};

IconData destinationIcon(AppDestination destination) => switch (destination) {
  AppDestination.dashboard => Icons.space_dashboard_outlined,
  AppDestination.time => Icons.schedule_rounded,
  AppDestination.calendar => Icons.calendar_month_outlined,
  AppDestination.timesheet => Icons.table_chart_outlined,
  AppDestination.reporting => Icons.bar_chart_rounded,
  AppDestination.projects => Icons.folder_outlined,
  AppDestination.clients => Icons.business_outlined,
  AppDestination.tags => Icons.sell_outlined,
  AppDestination.members => Icons.group_outlined,
  AppDestination.settings => Icons.settings_outlined,
};

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final palette = SolidPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 1050;
        if (desktop) {
          return Scaffold(
            backgroundColor: palette.surface,
            body: Row(
              children: [
                SizedBox(
                  width: 230,
                  child: SolidSidebar(
                    store: store,
                    onNavigate: store.selectDestination,
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      if (store.loading)
                        const LinearProgressIndicator(minHeight: 2),
                      Expanded(
                        child: _MessageHost(store: store, child: child),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          backgroundColor: palette.surface,
          appBar: AppBar(
            backgroundColor: palette.background,
            foregroundColor: palette.textPrimary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 0,
            title: Text(
              destinationTitle(store.destination),
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh',
                onPressed: store.loading ? null : store.refresh,
                icon: store.loading
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
              const SizedBox(width: 6),
            ],
          ),
          drawer: Drawer(
            width: 280,
            backgroundColor: palette.background,
            child: SolidSidebar(
              store: store,
              onNavigate: (value) {
                Navigator.of(context).pop();
                store.selectDestination(value);
              },
            ),
          ),
          body: Column(
            children: [
              if (store.loading) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: _MessageHost(store: store, child: child),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MessageHost extends StatelessWidget {
  const _MessageHost({required this.store, required this.child});

  final AppStore store;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = SolidPalette.of(context);
    final message = store.errorMessage ?? store.statusMessage;
    if (message == null) return child;
    final isError = store.errorMessage != null;
    return Column(
      children: [
        Material(
          color: isError
              ? palette.danger.withValues(alpha: 0.16)
              : palette.accent.withValues(alpha: 0.14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              children: [
                Icon(
                  isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: isError ? palette.danger : palette.accent,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: store.clearMessage,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: palette.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: child),
      ],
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
    return Container(
      color: p.background,
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      child: Column(
        children: [
          _OrganizationSwitcher(store: store),
          const SizedBox(height: 8),
          Divider(height: 1, color: p.border),
          const SizedBox(height: 10),
          _SidebarTimer(store: store),
          Divider(height: 1, color: p.border),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _SidebarItem(
                  title: 'Dashboard',
                  icon: Icons.space_dashboard_outlined,
                  active: store.destination == AppDestination.dashboard,
                  onTap: () => onNavigate(AppDestination.dashboard),
                ),
                _SidebarItem(
                  title: 'Time',
                  icon: Icons.schedule_rounded,
                  active: store.destination == AppDestination.time,
                  onTap: () => onNavigate(AppDestination.time),
                ),
                _SidebarItem(
                  title: 'Calendar',
                  icon: Icons.calendar_month_outlined,
                  active: store.destination == AppDestination.calendar,
                  onTap: () => onNavigate(AppDestination.calendar),
                ),
                _SidebarItem(
                  title: 'Timesheet',
                  icon: Icons.table_chart_outlined,
                  active: store.destination == AppDestination.timesheet,
                  onTap: () => onNavigate(AppDestination.timesheet),
                ),
                _SidebarItem(
                  title: 'Reporting',
                  icon: Icons.bar_chart_rounded,
                  active: store.destination == AppDestination.reporting,
                  onTap: () => onNavigate(AppDestination.reporting),
                ),
                const SizedBox(height: 12),
                _SidebarSectionLabel(label: 'Manage'),
                _SidebarItem(
                  title: 'Projects',
                  icon: Icons.folder_outlined,
                  active: store.destination == AppDestination.projects,
                  onTap: () => onNavigate(AppDestination.projects),
                ),
                _SidebarItem(
                  title: 'Clients',
                  icon: Icons.business_outlined,
                  active: store.destination == AppDestination.clients,
                  onTap: () => onNavigate(AppDestination.clients),
                ),
                _SidebarItem(
                  title: 'Tags',
                  icon: Icons.sell_outlined,
                  active: store.destination == AppDestination.tags,
                  onTap: () => onNavigate(AppDestination.tags),
                ),
                _SidebarItem(
                  title: 'Members',
                  icon: Icons.group_outlined,
                  active: store.destination == AppDestination.members,
                  onTap: () => onNavigate(AppDestination.members),
                ),
                const SizedBox(height: 12),
                _SidebarSectionLabel(label: 'Admin'),
                _SidebarItem(
                  title: 'Settings',
                  icon: Icons.settings_outlined,
                  active: store.destination == AppDestination.settings,
                  onTap: () => onNavigate(AppDestination.settings),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _UserTile(store: store),
        ],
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
    return PopupMenuButton<String>(
      tooltip: 'Switch organization',
      onSelected: store.selectOrganization,
      itemBuilder: (context) => [
        for (final membership in store.memberships)
          PopupMenuItem(
            value: membership.organization.id,
            child: Row(
              children: [
                Icon(
                  membership.organization.id == organization?.id
                      ? Icons.check_rounded
                      : Icons.business_rounded,
                  size: 17,
                  color: p.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(membership.organization.name)),
              ],
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                (organization?.name.trim().isNotEmpty ?? false)
                    ? organization!.name.trim()[0].toUpperCase()
                    : 'S',
                style: TextStyle(
                  color: p.accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                organization?.name ?? 'Solidtime',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.unfold_more_rounded, size: 17, color: p.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _SidebarTimer extends StatefulWidget {
  const _SidebarTimer({required this.store});

  final AppStore store;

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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active == null ? 'Current Timer' : 'Timer running',
                  style: TextStyle(
                    color: p.textTertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatDuration(active?.durationSeconds() ?? 0),
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          _RoundActionButton(
            active: active != null,
            onPressed: widget.store.loading
                ? null
                : () {
                    if (active == null) {
                      widget.store.selectDestination(AppDestination.time);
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

class _RoundActionButton extends StatelessWidget {
  const _RoundActionButton({required this.active, required this.onPressed});

  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Material(
      color: active ? p.danger.withValues(alpha: 0.18) : p.tertiary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 34,
          child: Icon(
            active ? Icons.stop_rounded : Icons.play_arrow_rounded,
            size: 20,
            color: active ? p.danger : p.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SidebarSectionLabel extends StatelessWidget {
  const _SidebarSectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: p.textTertiary,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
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
  });

  final String title;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: active ? p.tertiary : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          hoverColor: p.tertiary.withValues(alpha: 0.7),
          onTap: onTap,
          child: SizedBox(
            height: 34,
            child: Row(
              children: [
                const SizedBox(width: 9),
                Icon(
                  icon,
                  size: 17,
                  color: active ? p.textPrimary : p.textTertiary,
                ),
                const SizedBox(width: 9),
                Text(
                  title,
                  style: TextStyle(
                    color: active ? p.textPrimary : p.textSecondary,
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final user = store.user;
    return Row(
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: p.tertiary,
          child: Text(
            (user?.name.trim().isNotEmpty ?? false)
                ? user!.name.trim()[0].toUpperCase()
                : '?',
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user?.name ?? 'Not signed in',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                user?.email ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.textTertiary, fontSize: 10.5),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Settings',
          visualDensity: VisualDensity.compact,
          onPressed: () => store.selectDestination(AppDestination.settings),
          icon: Icon(Icons.tune_rounded, size: 17, color: p.textTertiary),
        ),
      ],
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
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  subtitle!,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (actions.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          Wrap(spacing: 8, children: actions),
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

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 10,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.border),
        boxShadow: [
          if (Theme.of(context).brightness == Brightness.dark)
            const BoxShadow(
              color: Color(0x26000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
        ],
      ),
      child: child,
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
    this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? caption;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final color = accent ?? p.accent;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const Spacer(),
              if (caption != null)
                Text(caption!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            label,
            style: TextStyle(
              color: p.textTertiary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class PrimaryActionButton extends StatelessWidget {
  const PrimaryActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF042635)
            : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }
}

class SecondaryActionButton extends StatelessWidget {
  const SecondaryActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        side: BorderSide(color: p.borderStrong),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }
}

class SolidBadge extends StatelessWidget {
  const SolidBadge({super.key, required this.label, this.color, this.icon});

  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final c = color ?? p.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: c.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: c),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: c,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: p.tertiary,
              shape: BoxShape.circle,
              border: Border.all(color: p.borderStrong),
            ),
            child: Icon(icon, color: p.textTertiary, size: 22),
          ),
          const SizedBox(height: 13),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    );
  }
}

class ProjectDot extends StatelessWidget {
  const ProjectDot({super.key, required this.color, this.size = 9});

  final String color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final parsed = int.tryParse(color.replaceFirst('#', ''), radix: 16);
    final c = parsed == null
        ? SolidPalette.of(context).accent
        : Color(parsed | 0xFF000000);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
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
