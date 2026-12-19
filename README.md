# Solidtime Native

An unofficial native Solidtime client built with Flutter for **Linux desktop** and
**Android**. It connects directly to the Solidtime REST API and uses the same
Inter typography, dark/light color tokens, sidebar structure, and reporting
conventions as the web application—without embedding a browser.

![Solidtime Native on Linux](docs/screenshot.png)

## Implemented

- OAuth 2.0 with PKCE and deep-link callbacks
- Multiple organizations with native organization switching
- Dashboard with today/week totals, billable value, recent entries, and top clients
- Native timer with project selection, elaboration, billable defaults, and live elapsed time
- Manual time-entry creation, editing, deletion, tags, and billable rates
- Calendar and weekly timesheet views
- Reporting overview with date/client filters, daily chart, client cost breakdown, and totals
- CSV export with start/end time, description/location, project/client, rate, cost, and tags
- Client, project, and tag creation
- Organization member list
- Connection settings, connection test, and light/dark/system themes
- Responsive desktop sidebar and mobile drawer layouts
- Android Keystore-backed credentials; mode-0600 local credential file on Linux

The official web application remains the authoritative interface for features
whose server workflows are web-only or administered by Solidtime extensions:
invoicing, shared reports, the import wizard, SSO, licensing/billing, and some
owner-only administration.

## Build with Nix

```sh
nix build
./result/bin/solidtime-native
```

The flake exposes both `packages.<system>.default` and a configurable package
constructor:

```nix
inputs.solidtime-native.lib.${system}.mkPackage {
  endpoint = "https://solidtime.example.com";
  clientId = "your-public-oauth-client-id";
  redirectUri = "solidtime-native://oauth/callback";
}
```

## Development

```sh
nix develop
flutter pub get
flutter analyze
flutter test
flutter run -d linux
```

For an Android build, point `ANDROID_HOME` at an Android SDK with platform 35+
and use JDK 21:

```sh
flutter build apk --release
```

## Self-hosted OAuth client

Create a public client with the native callback registered:

```sh
docker compose exec scheduler php artisan passport:client \
  --name=solidtime-native \
  --redirect_uri=solidtime-native://oauth/callback \
  --public -n
```

Put the resulting public client ID in the app's **Instance settings**. Personal
server details should be passed with `--dart-define` or through the configurable
Nix package rather than committed to source.

## Linux deep links

The package installs a desktop entry that registers
`x-scheme-handler/solidtime-native`. The official callback
`solidtime://oauth/callback` is also accepted for the public Solidtime cloud
client.

## Security notes

- Android tokens are stored through the platform secure-storage plugin.
- Linux tokens are stored in `~/.config/solidtime-native/session.json` with mode
  `0600` so the app remains usable when no Secret Service keyring is running.
- Cleartext HTTP endpoints are supported for private/VPN-hosted instances. Use
  HTTPS for any server reachable outside a trusted network.

## License

MIT. Solidtime and its visual design belong to their respective authors; this is
an independent, unofficial client.
