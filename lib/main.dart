import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.create();
  final appLinks = AppLinks();

  try {
    final initialUri = await appLinks.getInitialLink();
    if (initialUri != null) {
      await store.handleDeepLink(initialUri);
    }
  } catch (_) {
    // Deep-link registration is unavailable in some unpackaged dev builds.
  }

  // Kept alive by the stream for the lifetime of the application.
  // ignore: unused_local_variable
  final deepLinkSubscription = appLinks.uriLinkStream.listen(
    store.handleDeepLink,
    onError: (_) {},
  );

  runApp(SolidtimeNativeApp(store: store));
}
