import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../store.dart';
import '../common.dart';

class ImportExportPage extends StatefulWidget {
  const ImportExportPage({super.key, required this.store});

  final AppStore store;

  @override
  State<ImportExportPage> createState() => _ImportExportPageState();
}

class _ImportExportPageState extends State<ImportExportPage> {
  bool _exporting = false;

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await widget.store.exportDetailedCsv(
        start: DateTime(2020),
        end: endOfDay(DateTime.now()),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _openWebImport() async {
    final uri = Uri.parse('${widget.store.endpoint}/import');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SolidPageTopBar(
            child: PageTitle(
              icon: Icons.swap_horiz_rounded,
              title: 'Import / Export',
            ),
          ),
          MainContainer(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final import = _ImportCard(onOpenWeb: _openWebImport);
                  final export = _ExportCard(
                    store: widget.store,
                    exporting: _exporting,
                    onExport: _export,
                  );
                  if (constraints.maxWidth < 900) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [import, const SizedBox(height: 24), export],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: import),
                      const SizedBox(width: 24),
                      Expanded(child: export),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportCard extends StatelessWidget {
  const _ImportCard({required this.onOpenWeb});

  final VoidCallback onOpenWeb;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SolidCardTitle(
          title: 'Import Data',
          icon: Icons.download_for_offline_outlined,
        ),
        const SizedBox(height: 4),
        SurfaceCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                'Import clients, projects, and time entries from another time tracker.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final source in const [
                    ('Toggl', Icons.circle_outlined),
                    ('Clockify', Icons.schedule_rounded),
                    ('Harvest', Icons.grass_rounded),
                    ('CSV', Icons.description_outlined),
                  ])
                    SolidPill(label: source.$1, icon: source.$2),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Solidtime runs the full import wizard in the web app. Opening it here keeps the import on the same self-hosted server and organization.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              PrimaryActionButton(
                label: 'Open Import in Solidtime',
                icon: Icons.open_in_new_rounded,
                onPressed: onOpenWeb,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExportCard extends StatelessWidget {
  const _ExportCard({
    required this.store,
    required this.exporting,
    required this.onExport,
  });

  final AppStore store;
  final bool exporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SolidCardTitle(
          title: 'Export Data',
          icon: Icons.upload_file_outlined,
        ),
        const SizedBox(height: 4),
        SurfaceCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                'The following organization will be exported:',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 3),
              Text(
                store.organization?.name ?? 'Solidtime',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 20),
              PrimaryActionButton(
                label: exporting
                    ? 'Preparing export…'
                    : 'Export Organization Data',
                loading: exporting,
                onPressed: exporting ? null : onExport,
              ),
              const SizedBox(height: 18),
              Text(
                'Exports a CSV containing all clients, projects, descriptions and location details, users, start and end times, durations, billable status, tags, rates, and costs for this organization only.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
