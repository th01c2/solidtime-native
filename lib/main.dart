import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await AppStore.create();

  if (Platform.isLinux) {
    const channel = MethodChannel(
      'io.github.th01c2.solidtime_native/deep_links',
    );
    channel.setMethodCallHandler((call) async {
      if (call.method == 'link' && call.arguments is String) {
        await store.handleDeepLink(Uri.parse(call.arguments as String));
      }
      return null;
    });
    runApp(SolidtimeNativeApp(store: store));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final initial = await channel.invokeMethod<String>('getInitialLink');
      if (initial != null && initial.isNotEmpty) {
        await store.handleDeepLink(Uri.parse(initial));
      }
    });
    return;
  }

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
