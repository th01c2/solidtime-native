import 'package:material_ui/material_ui.dart';

import 'core/app_theme.dart';
import 'store.dart';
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
      title: 'Solidtime Native',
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
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.timelapse_rounded,
                color: Color(0xFF062534),
              ),
            ),
            const SizedBox(height: 16),
            const CircularProgressIndicator(strokeWidth: 2),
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
      AppDestination.reporting => ReportingPage(store: store),
      AppDestination.projects => ProjectsPage(store: store),
      AppDestination.clients => ClientsPage(store: store),
      AppDestination.tags => TagsPage(store: store),
      AppDestination.members => MembersPage(store: store),
      AppDestination.settings => SettingsPage(store: store),
    };
    return KeyedSubtree(key: ValueKey(store.destination), child: page);
  }
}
