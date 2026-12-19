import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import 'common.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _endpointController;
  late final TextEditingController _clientIdController;
  bool _showAdvanced = true;
  bool? _connectionResult;
  bool _testing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
    return Scaffold(
      backgroundColor: p.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -1.1),
                  radius: 1.25,
                  colors: [
                    p.accent.withValues(
                      alpha: Theme.of(context).brightness == Brightness.dark
                          ? 0.12
                          : 0.09,
                    ),
                    p.background.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 470),
                  child: SurfaceCard(
                    padding: const EdgeInsets.fromLTRB(28, 30, 28, 26),
                    radius: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.timelapse_rounded,
                                color: Color(0xFF062534),
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'solidtime',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 26),
                        Text(
                          'Welcome back',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 7),
                        Text(
                          'Sign in with your Solidtime account. The native client connects directly to your instance.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.dns_outlined,
                                size: 15,
                                color: p.accent,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  store.endpoint,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (store.errorMessage != null) ...[
                          const SizedBox(height: 18),
                          _InlineNotice(
                            error: true,
                            message: store.errorMessage!,
                          ),
                        ] else if (store.statusMessage != null) ...[
                          const SizedBox(height: 18),
                          _InlineNotice(
                            error: false,
                            message: store.statusMessage!,
                          ),
                        ],
                        const SizedBox(height: 22),
                        FilledButton.icon(
                          onPressed: store.authenticating ? null : _login,
                          style: FilledButton.styleFrom(
                            backgroundColor: p.accent,
                            foregroundColor:
                                Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF042635)
                                : Colors.white,
                            minimumSize: const Size.fromHeight(46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          icon: store.authenticating
                              ? const SizedBox.square(
                                  dimension: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 18),
                          label: Text(
                            store.authenticating
                                ? 'Waiting for browser…'
                                : 'Log in with Solidtime',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {
                            setState(() => _showAdvanced = !_showAdvanced);
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Instance settings',
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                _showAdvanced
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: p.textTertiary,
                              ),
                            ],
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 180),
                          alignment: Alignment.topCenter,
                          child: _showAdvanced
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Column(
                                    children: [
                                      TextField(
                                        controller: _endpointController,
                                        decoration: const InputDecoration(
                                          labelText: 'Server endpoint',
                                          hintText: 'https://app.solidtime.io',
                                          prefixIcon: Icon(Icons.link_rounded),
                                        ),
                                      ),
                                      const SizedBox(height: 11),
                                      TextField(
                                        controller: _clientIdController,
                                        decoration: const InputDecoration(
                                          labelText: 'OAuth client ID',
                                          prefixIcon: Icon(Icons.key_rounded),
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
                                            onPressed: _testing
                                                ? null
                                                : _testConnection,
                                          ),
                                          const SizedBox(width: 9),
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
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(height: 18),
                        Divider(color: p.border),
                        const SizedBox(height: 12),
                        Text(
                          'OAuth 2.0 + PKCE · Native Linux and Android client',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: p.textTertiary,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.error, required this.message});

  final bool error;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final color = error ? p.danger : p.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            size: 17,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
