import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String buildDefaultEndpoint = String.fromEnvironment(
  'SOLIDTIME_ENDPOINT',
  defaultValue: 'https://app.solidtime.io',
);

const String buildDefaultClientId = String.fromEnvironment(
  'SOLIDTIME_CLIENT_ID',
  defaultValue: '9c994748-c593-4a6d-951b-6849c829bc4e',
);

class StoredSession {
  const StoredSession({this.accessToken, this.refreshToken});

  final String? accessToken;
  final String? refreshToken;

  bool get isAuthenticated =>
      accessToken != null &&
      accessToken!.isNotEmpty &&
      refreshToken != null &&
      refreshToken!.isNotEmpty;
}

class CredentialStore {
  CredentialStore({
    SharedPreferencesAsync? preferences,
    FlutterSecureStorage? secureStorage,
  }) : _preferences = preferences ?? SharedPreferencesAsync(),
       _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _endpointKey = 'instance_endpoint';
  static const _clientIdKey = 'instance_client_id';
  static const _compiledEndpointKey = 'compiled_instance_endpoint';
  static const _compiledClientIdKey = 'compiled_instance_client_id';
  static const _themeKey = 'theme_mode';
  static const _organizationKey = 'current_organization';
  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _pkceVerifierKey = 'pkce_verifier';
  static const _pkceStateKey = 'pkce_state';

  final SharedPreferencesAsync _preferences;
  final FlutterSecureStorage _secureStorage;
  final Map<String, String> _linuxSecrets = <String, String>{};
  bool _linuxSecretsLoaded = false;
  bool get _usesLinuxFileStorage => Platform.isLinux;

  Future<String> readEndpoint() async {
    final compiled = buildDefaultEndpoint.trim().replaceAll(RegExp(r'/+$'), '');
    final previousCompiled = await _preferences.getString(_compiledEndpointKey);
    if (previousCompiled != compiled) {
      await _preferences.setString(_compiledEndpointKey, compiled);
      await _preferences.setString(_endpointKey, compiled);
      return compiled;
    }
    return (await _preferences.getString(_endpointKey)) ?? compiled;
  }

  Future<String> readClientId() async {
    final compiled = buildDefaultClientId.trim();
    final previousCompiled = await _preferences.getString(_compiledClientIdKey);
    if (previousCompiled != compiled) {
      await _preferences.setString(_compiledClientIdKey, compiled);
      await _preferences.setString(_clientIdKey, compiled);
      return compiled;
    }
    return (await _preferences.getString(_clientIdKey)) ?? compiled;
  }

  Future<String> readThemeMode() async =>
      (await _preferences.getString(_themeKey)) ?? 'system';

  Future<String?> readOrganizationId() =>
      _preferences.getString(_organizationKey);

  Future<void> saveEndpoint(String value) => _preferences.setString(
    _endpointKey,
    value.trim().replaceAll(RegExp(r'/+$'), ''),
  );

  Future<void> saveClientId(String value) =>
      _preferences.setString(_clientIdKey, value.trim());

  Future<void> saveThemeMode(String value) =>
      _preferences.setString(_themeKey, value);

  Future<void> saveOrganizationId(String value) =>
      _preferences.setString(_organizationKey, value);

  Future<StoredSession> readSession() async => StoredSession(
    accessToken: await _readSecret(_accessTokenKey),
    refreshToken: await _readSecret(_refreshTokenKey),
  );

  Future<void> saveSession(String accessToken, String refreshToken) async {
    await _writeSecret(_accessTokenKey, accessToken);
    await _writeSecret(_refreshTokenKey, refreshToken);
  }

  Future<void> clearSession() async {
    await _deleteSecret(_accessTokenKey);
    await _deleteSecret(_refreshTokenKey);
  }

  Future<void> savePkce(String verifier, String state) async {
    await _writeSecret(_pkceVerifierKey, verifier);
    await _writeSecret(_pkceStateKey, state);
  }

  Future<({String? verifier, String? state})> readPkce() async => (
    verifier: await _readSecret(_pkceVerifierKey),
    state: await _readSecret(_pkceStateKey),
  );

  Future<void> clearPkce() async {
    await _deleteSecret(_pkceVerifierKey);
    await _deleteSecret(_pkceStateKey);
  }

  Future<String?> _readSecret(String key) async {
    if (_usesLinuxFileStorage) {
      await _loadLinuxSecrets();
      return _linuxSecrets[key];
    }
    try {
      final value = await _secureStorage.read(key: key);
      return value;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSecret(String key, String value) async {
    if (_usesLinuxFileStorage) {
      await _loadLinuxSecrets();
      _linuxSecrets[key] = value;
      await _saveLinuxSecrets();
      return;
    }
    try {
      await _secureStorage.write(key: key, value: value);
    } catch (_) {}
  }

  Future<void> _deleteSecret(String key) async {
    if (_usesLinuxFileStorage) {
      await _loadLinuxSecrets();
      _linuxSecrets.remove(key);
      await _saveLinuxSecrets();
      return;
    }
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {}
  }

  File get _linuxSecretFile {
    final base =
        Platform.environment['XDG_CONFIG_HOME'] ??
        '${Platform.environment['HOME'] ?? '.'}/.config';
    return File('$base/solidtime-native/session.json');
  }

  Future<void> _loadLinuxSecrets() async {
    if (_linuxSecretsLoaded) return;
    _linuxSecretsLoaded = true;
    try {
      final file = _linuxSecretFile;
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map) {
        _linuxSecrets.addAll(
          decoded.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ),
        );
      }
    } catch (_) {
      _linuxSecrets.clear();
    }
  }

  Future<void> _saveLinuxSecrets() async {
    final file = _linuxSecretFile;
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(_linuxSecrets), flush: true);
    try {
      await Process.run('chmod', ['600', file.path]);
    } catch (_) {}
  }
}
