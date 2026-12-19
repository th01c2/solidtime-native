import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'store.dart';
import 'ui/branding.dart';
import 'ui/common.dart';
import 'ui/login_page.dart';
import 'ui/pages.dart';

class SolidtimeNativeApp extends StatelessWidget {
  const SolidtimeNativeApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final themeMode = switch (store.themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp(
      title: 'Solidtime',
      debugShowCheckedModeBanner: false,
      theme: buildSolidtimeTheme(Brightness.light),
      darkTheme: buildSolidtimeTheme(Brightness.dark),
      themeMode: themeMode,
      home: AppScope(
        store: store,
        child: AnimatedBuilder(
          animation: store,
          builder: (context, _) {
            if (!store.initialized) return const _BootScreen();
            if (!store.authenticated) return const LoginPage();
            return AppShell(child: _DestinationView(store: store));
          },
        ),
      ),
    );
  }
}

class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Scaffold(
      backgroundColor: p.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SolidtimeLogo(height: 48),
            const SizedBox(height: 16),
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DestinationView extends StatelessWidget {
  const _DestinationView({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final page = switch (store.destination) {
      AppDestination.dashboard => DashboardPage(store: store),
      AppDestination.time => TimePage(store: store),
      AppDestination.calendar => CalendarPage(store: store),
      AppDestination.timesheet => TimesheetPage(store: store),
      AppDestination.reporting => ReportingPage(
        store: store,
        initialTab: ReportingTab.overview,
      ),
      AppDestination.reportingDetailed => ReportingPage(
        store: store,
        initialTab: ReportingTab.detailed,
      ),
      AppDestination.reportingShared => ReportingPage(
        store: store,
        initialTab: ReportingTab.shared,
      ),
      AppDestination.projects => ProjectsPage(store: store),
      AppDestination.clients => ClientsPage(store: store),
      AppDestination.members => MembersPage(store: store),
      AppDestination.tags => TagsPage(store: store),
      AppDestination.importExport => ImportExportPage(store: store),
      AppDestination.settings => SettingsPage(store: store),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 120),
      switchInCurve: const Cubic(0.2, 0, 0, 1),
      switchOutCurve: const Cubic(0.4, 0, 1, 1),
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topLeft,
        fit: StackFit.expand,
        children: [...previousChildren, ?currentChild],
      ),
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: const Cubic(0.2, 0, 0, 1),
          reverseCurve: const Cubic(0.4, 0, 1, 1),
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.012),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
      child: RepaintBoundary(key: ValueKey(store.destination), child: page),
    );
  }
}
