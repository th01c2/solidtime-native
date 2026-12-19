import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../data/solidtime_api.dart';
import '../../store.dart';
import '../common.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.store});

  final AppStore store;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _endpoint;
  late final TextEditingController _clientId;
  bool _initialized = false;
  bool _testing = false;
  bool _saving = false;
  bool? _testResult;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _endpoint = TextEditingController(text: widget.store.endpoint);
    _clientId = TextEditingController(text: widget.store.clientId);
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _clientId.dispose();
    super.dispose();
  }

  Future<void> _saveConnection() async {
    setState(() => _saving = true);
    await widget.store.saveConnectionSettings(
      endpoint: _endpoint.text,
      clientId: _clientId.text,
    );
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    await widget.store.saveConnectionSettings(
      endpoint: _endpoint.text,
      clientId: _clientId.text,
    );
    final result = await widget.store.testConnection();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final store = widget.store;
    final user = store.user;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: p.background,
              border: Border(bottom: BorderSide(color: p.border)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: Theme.of(context).brightness == Brightness.dark
                        ? 0.18
                        : 0.035,
                  ),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: MainContainer(
              child: Padding(
                padding: const EdgeInsets.only(top: 30, bottom: 12),
                child: Text(
                  'Settings',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 20,
                    height: 28 / 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 36, 24, 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsSection(
                      title: 'Account',
                      description: 'The Solidtime account currently authorized on this device.',
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              width: 48,
                              height: 48,
                              color: p.tertiary,
                              alignment: Alignment.center,
                              child: Text(
                                (user?.name.trim().isNotEmpty ?? false)
                                    ? user!.name.trim()[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.name ?? 'Unknown user',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  user?.email ?? '',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SecondaryActionButton(
                            label: 'Log Out',
                            icon: Icons.logout_rounded,
                            compact: true,
                            onPressed: store.logout,
                          ),
                        ],
                      ),
                    ),
                    const _SettingsDivider(),
                    _SettingsSection(
                      title: 'Connection',
                      description: 'The Solidtime server and OAuth client used by this native app.',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _endpoint,
                            keyboardType: TextInputType.url,
                            decoration: const InputDecoration(
                              labelText: 'Server endpoint',
                              hintText: 'https://app.solidtime.io',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _clientId,
                            decoration: const InputDecoration(
                              labelText: 'OAuth client ID',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'OAuth callback: $oauthRedirectUri',
                            style: TextStyle(
                              color: p.textTertiary,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              PrimaryActionButton(
                                label: _saving ? 'Saving…' : 'Save connection',
                                loading: _saving,
                                onPressed: _saving ? null : _saveConnection,
                              ),
                              SecondaryActionButton(
                                label: _testing
                                    ? 'Testing…'
                                    : 'Test connection',
                                icon: Icons.wifi_tethering_rounded,
                                loading: _testing,
                                onPressed: _testing ? null : _test,
                              ),
                              if (_testResult != null)
                                Text(
                                  _testResult!
                                      ? 'Server reachable'
                                      : 'Connection failed',
                                  style: TextStyle(
                                    color: _testResult! ? p.success : p.danger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const _SettingsDivider(),
                    _SettingsSection(
                      title: 'Theme',
                      description: 'Choose how Solidtime looks on this device.',
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: DropdownButtonFormField<String>(
                          initialValue: store.themeMode,
                          decoration: const InputDecoration(labelText: 'Theme'),
                          items: const [
                            DropdownMenuItem(
                              value: 'system',
                              child: Text('System'),
                            ),
                            DropdownMenuItem(
                              value: 'light',
                              child: Text('Light'),
                            ),
                            DropdownMenuItem(
                              value: 'dark',
                              child: Text('Dark'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) store.setThemeMode(value);
                          },
                        ),
                      ),
                    ),
                    const _SettingsDivider(),
                    _SettingsSection(
                      title: 'Organization',
                      description:
                          'The organization currently selected in the sidebar.',
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E3A8A),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              (store.organization?.name.trim().isNotEmpty ??
                                      false)
                                  ? store.organization!.name
                                        .trim()[0]
                                        .toUpperCase()
                                  : 'S',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  store.organization?.name ?? 'Solidtime',
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '${store.organization?.currency ?? 'EUR'} · ${store.currentMembership?.role ?? 'member'}',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const _SettingsDivider(),
                    _SettingsSection(
                      title: 'About',
                      description:
                          'Native client information and data ownership.',
                      child: Text(
                        'Solidtime 1.0.0 · Community Flutter client. Your data remains on your Solidtime server. The interface is ported from Solidtime v0.25.0.',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.description,
    required this.child,
  });

  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.4),
        ),
      ],
    );
    final content = SurfaceCard(
      padding: const EdgeInsets.all(24),
      shadow: true,
      border: false,
      child: child,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 768) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [heading, const SizedBox(height: 18), content],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 1, child: heading),
            const SizedBox(width: 24),
            Expanded(flex: 2, child: content),
          ],
        );
      },
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  const _SettingsDivider();

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Divider(height: 1, color: p.border),
    );
  }
}
