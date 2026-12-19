import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../data/solidtime_api.dart';
import 'branding.dart';
import 'common.dart';

/// Port of Solidtime's `AuthenticationCard`/`Login.vue` layout.
///
/// Solidtime's web login uses first-party email and password. This native
/// client keeps the same page structure but uses Solidtime's OAuth + PKCE
/// authorization flow, so the self-hosted endpoint and OAuth client remain
/// configurable below the card.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _endpointController;
  late final TextEditingController _clientIdController;
  bool _initialized = false;
  bool _showInstanceSettings = false;
  bool? _connectionResult;
  bool _testing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final store = AppScope.of(context);
    _endpointController = TextEditingController(text: store.endpoint);
    _clientIdController = TextEditingController(text: store.clientId);
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _clientIdController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final store = AppScope.of(context);
    await store.saveConnectionSettings(
      endpoint: _endpointController.text,
      clientId: _clientIdController.text,
    );
    if (store.errorMessage != null) return;
    await store.beginLogin();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _connectionResult = null;
    });
    final store = AppScope.of(context);
    await store.saveConnectionSettings(
      endpoint: _endpointController.text,
      clientId: _clientIdController.text,
    );
    final result = await store.testConnection();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _connectionResult = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final p = SolidPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cardRadius = constraints.maxWidth >= 640 ? 8.0 : 0.0;
            return SingleChildScrollView(
              padding: EdgeInsets.only(
                top: constraints.maxWidth >= 640 ? 0 : 24,
                bottom: 24,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SolidtimeLogo(height: 48),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: SurfaceCard(
                            radius: cardRadius,
                            shadow: true,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Log in to Solidtime',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Authorize this device in your browser to connect to your Solidtime account.',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 13,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.secondary,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: p.cardBorder),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.dns_outlined,
                                        size: 15,
                                        color: p.textTertiary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          store.endpoint,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: p.textSecondary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (store.errorMessage != null) ...[
                                  const SizedBox(height: 14),
                                  _LoginNotice(
                                    message: store.errorMessage!,
                                    error: true,
                                  ),
                                ] else if (store.statusMessage != null) ...[
                                  const SizedBox(height: 14),
                                  _LoginNotice(
                                    message: store.statusMessage!,
                                    error: false,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    PrimaryActionButton(
                                      label: store.authenticating
                                          ? 'Waiting for browser…'
                                          : 'Log in',
                                      icon: store.authenticating
                                          ? null
                                          : Icons.login_rounded,
                                      loading: store.authenticating,
                                      onPressed: _login,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: TextButton(
                            onPressed: () {
                              setState(() {
                                _showInstanceSettings = !_showInstanceSettings;
                              });
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: p.textSecondary,
                              textStyle: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text('Instance settings'),
                                const SizedBox(width: 3),
                                Icon(
                                  _showInstanceSettings
                                      ? Icons.expand_less_rounded
                                      : Icons.expand_more_rounded,
                                  size: 17,
                                  color: p.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          alignment: Alignment.topCenter,
                          child: _showInstanceSettings
                              ? SurfaceCard(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      TextField(
                                        controller: _endpointController,
                                        keyboardType: TextInputType.url,
                                        decoration: const InputDecoration(
                                          labelText: 'Server endpoint',
                                          hintText: 'https://app.solidtime.io',
                                          prefixIcon: Icon(
                                            Icons.link_rounded,
                                            size: 17,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      TextField(
                                        controller: _clientIdController,
                                        decoration: const InputDecoration(
                                          labelText: 'OAuth client ID',
                                          prefixIcon: Icon(
                                            Icons.key_rounded,
                                            size: 17,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          SecondaryActionButton(
                                            label: _testing
                                                ? 'Testing…'
                                                : 'Test connection',
                                            icon: Icons.wifi_tethering_rounded,
                                            compact: true,
                                            loading: _testing,
                                            onPressed: _testing
                                                ? null
                                                : _testConnection,
                                          ),
                                          const SizedBox(width: 10),
                                          if (_connectionResult != null)
                                            Expanded(
                                              child: Text(
                                                _connectionResult!
                                                    ? 'Server reachable'
                                                    : 'Could not reach server',
                                                style: TextStyle(
                                                  color: _connectionResult!
                                                      ? p.success
                                                      : p.danger,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'OAuth callback: $oauthRedirectUri',
                                        style: TextStyle(
                                          color: p.textTertiary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        if (_showInstanceSettings)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              dark
                                  ? 'Custom endpoint · Native Linux and Android client'
                                  : 'Custom endpoint · Native Linux and Android client',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.textQuaternary,
                                fontSize: 11,
                              ),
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
    );
  }
}

class _LoginNotice extends StatelessWidget {
  const _LoginNotice({required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: (error ? p.danger : p.success).withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: (error ? p.danger : p.success).withValues(alpha: 0.22),
        ),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: error ? p.danger : p.success,
          fontSize: 12,
          height: 1.35,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
