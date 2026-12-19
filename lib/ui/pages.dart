import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../data/solidtime_api.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = store.report(start: startOfDay(now), end: endOfDay(now));
    final week = store.report(start: startOfWeek(now), end: endOfDay(now));
    final currency = store.organization?.currency ?? 'EUR';

    return PageCanvas(
      title: 'Dashboard',
      subtitle: 'A clear view of your tracked time and billable value.',
      actions: [
        SecondaryActionButton(
          label: 'Refresh',
          icon: Icons.refresh_rounded,
          onPressed: store.loading ? null : store.refresh,
        ),
        PrimaryActionButton(
          label: 'Track time',
          icon: Icons.play_arrow_rounded,
          onPressed: () => store.selectDestination(AppDestination.time),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (store.activeTimeEntry != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _RunningEntryBanner(
                store: store,
                entry: store.activeTimeEntry!,
              ),
            ),
          _AdaptiveMetricGrid(
            children: [
              MetricCard(
                label: 'Tracked today',
                value: formatDuration(today.totalSeconds),
                icon: Icons.today_rounded,
              ),
              MetricCard(
                label: 'Tracked this week',
                value: formatDuration(week.totalSeconds),
                icon: Icons.date_range_rounded,
              ),
              MetricCard(
                label: 'Billable this week',
                value: formatDuration(week.billableSeconds),
                icon: Icons.verified_rounded,
                accent: SolidPalette.of(context).success,
              ),
              MetricCard(
                label: 'Billable value',
                value: formatMoney(week.costCents, currency),
                icon: Icons.payments_outlined,
                accent: SolidPalette.of(context).warning,
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final recent = _RecentEntries(store: store);
              final clients = _TopClients(
                groups: week.byClient.take(6).toList(growable: false),
                currency: currency,
              );
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: recent),
                    const SizedBox(width: 14),
                    Expanded(flex: 2, child: clients),
                  ],
                );
              }
              return Column(
                children: [recent, const SizedBox(height: 14), clients],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AdaptiveMetricGrid extends StatelessWidget {
  const _AdaptiveMetricGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = constraints.maxWidth >= 1080
            ? 4
            : constraints.maxWidth >= 600
            ? 2
            : 1;
        final spacing = 12.0;
        final width = (constraints.maxWidth - spacing * (count - 1)) / count;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _RecentEntries extends StatelessWidget {
  const _RecentEntries({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final entries = store.timeEntries.take(6).toList(growable: false);
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Recent time entries',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              TextButton(
                onPressed: () => store.selectDestination(AppDestination.time),
                child: const Text('View all'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (entries.isEmpty)
            const EmptyState(
              icon: Icons.schedule_rounded,
              title: 'No time entries yet',
              message:
                  'Start the timer or add a completed entry to see it here.',
            )
          else
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: EntryRow(store: store, entry: entry, dense: true),
              ),
        ],
      ),
    );
  }
}

class _TopClients extends StatelessWidget {
  const _TopClients({required this.groups, required this.currency});

  final List<ReportGroup> groups;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final maximum = groups.fold<int>(
      0,
      (value, item) => math.max(value, item.seconds),
    );
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Top clients', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('This week', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 15),
          if (groups.isEmpty)
            const EmptyState(
              icon: Icons.business_outlined,
              title: 'No client activity',
              message: 'Track time against a project to see client totals.',
            )
          else
            for (final group in groups) ...[
              Row(
                children: [
                  ProjectDot(color: group.color ?? '#38bdf8'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    formatDuration(group.seconds),
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 68,
                    child: Text(
                      formatMoney(group.costCents, currency),
                      textAlign: TextAlign.right,
                      style: TextStyle(color: p.textTertiary, fontSize: 11.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 4,
                  value: maximum == 0 ? 0 : group.seconds / maximum,
                  backgroundColor: p.tertiary,
                  color: p.accent,
                ),
              ),
              const SizedBox(height: 13),
            ],
        ],
      ),
    );
  }
}

class TimePage extends StatefulWidget {
  const TimePage({super.key, required this.store});

  final AppStore store;

  @override
  State<TimePage> createState() => _TimePageState();
}

class _TimePageState extends State<TimePage> {
  final _descriptionController = TextEditingController();
  String? _projectId;
  bool _billable = false;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _startTimer() async {
    await widget.store.startTimer(
      description: _descriptionController.text.trim(),
      projectId: _projectId,
      billable: _billable,
    );
    if (!mounted || widget.store.errorMessage != null) return;
    _descriptionController.clear();
  }

  Future<void> _openEditor([TimeEntryModel? entry]) async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _TimeEntryEditorDialog(store: widget.store, original: entry),
    );
  }

  Future<void> _delete(TimeEntryModel entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete time entry?'),
        content: Text(
          'This permanently removes “${entry.description.isEmpty ? 'Untitled entry' : entry.description}”.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.store.deleteTimeEntry(entry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final active = store.activeTimeEntry;
    final groups = <String, List<TimeEntryModel>>{};
    for (final entry in store.timeEntries) {
      groups.putIfAbsent(dateKey(entry.start), () => []).add(entry);
    }
    final projectItems = store.projects
        .where((project) => !project.isArchived)
        .toList(growable: false);

    return PageCanvas(
      title: 'Time',
      subtitle: 'Start, stop, review, and correct your tracked time.',
      actions: [
        SecondaryActionButton(
          label: 'Manual entry',
          icon: Icons.add_rounded,
          onPressed: () => _openEditor(),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (active != null)
            _RunningTimerPanel(store: store, entry: active)
          else
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'Start a timer',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      SolidBadge(
                        label: store.organization?.breaksEnabled ?? false
                            ? 'Breaks enabled'
                            : 'No break deduction',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 460,
                        child: TextField(
                          controller: _descriptionController,
                          decoration: const InputDecoration(
                            labelText: 'What are you working on?',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 230,
                        child: DropdownButtonFormField<String?>(
                          key: ValueKey(
                            'timer-project-${_projectId ?? 'none'}',
                          ),
                          initialValue: _projectId,
                          decoration: const InputDecoration(
                            labelText: 'Project',
                            prefixIcon: Icon(Icons.folder_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('No project'),
                            ),
                            for (final project in projectItems)
                              DropdownMenuItem<String?>(
                                value: project.id,
                                child: Row(
                                  children: [
                                    ProjectDot(color: project.color),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        project.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _projectId = value;
                              final project = store.projectById(value);
                              if (project != null) {
                                _billable = project.isBillable;
                              }
                            });
                          },
                        ),
                      ),
                      FilterChip(
                        selected: _billable,
                        label: const Text('Billable'),
                        avatar: Icon(
                          _billable
                              ? Icons.verified_rounded
                              : Icons.verified_outlined,
                          size: 16,
                        ),
                        onSelected: (value) =>
                            setState(() => _billable = value),
                      ),
                      PrimaryActionButton(
                        label: 'Start timer',
                        icon: Icons.play_arrow_rounded,
                        onPressed: store.loading ? null : _startTimer,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (groups.isEmpty)
            const SurfaceCard(
              child: EmptyState(
                icon: Icons.history_rounded,
                title: 'No time entries found',
                message: 'Start the timer or add a manual entry to begin building your history.',
              ),
            )
          else
            for (final group in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(3, 7, 3, 7),
                child: Row(
                  children: [
                    Text(
                      formatDateTime(group.value.first.start.toLocal()),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const Spacer(),
                    Text(
                      formatDuration(
                        group.value.fold<int>(
                          0,
                          (total, entry) =>
                              total +
                              (entry.isBreak ? 0 : entry.durationSeconds()),
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              SurfaceCard(
                padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                child: Column(
                  children: [
                    for (final entry in group.value)
                      EntryRow(
                        store: store,
                        entry: entry,
                        onEdit: entry.isRunning
                            ? null
                            : () => _openEditor(entry),
                        onDelete: () => _delete(entry),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ],
        ],
      ),
    );
  }
}

class _RunningTimerPanel extends StatelessWidget {
  const _RunningTimerPanel({required this.store, required this.entry});

  final AppStore store;
  final TimeEntryModel entry;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: _LiveDurationBuilder(
        entry: entry,
        builder: (context, duration) {
          final project = store.projectById(entry.projectId);
          return Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: SolidPalette.of(context).accent
                      .withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.graphic_eq_rounded,
                  color: SolidPalette.of(context).accent,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.description.isEmpty
                          ? 'Untitled timer'
                          : entry.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (project != null) project.name,
                        'Started ${formatClock(entry.start)}',
                        if (entry.billable) 'Billable',
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Text(
                formatDuration(duration),
                style: TextStyle(
                  color: SolidPalette.of(context).textPrimary,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(width: 14),
              FilledButton.icon(
                onPressed: store.loading ? null : store.stopTimer,
                style: FilledButton.styleFrom(
                  backgroundColor: SolidPalette.of(context).danger,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.stop_rounded, size: 18),
                label: const Text('Stop'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RunningEntryBanner extends StatelessWidget {
  const _RunningEntryBanner({required this.store, required this.entry});

  final AppStore store;
  final TimeEntryModel entry;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final project = store.projectById(entry.projectId);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: p.accentSoft.withValues(
          alpha: Theme.of(context).brightness == Brightness.dark ? 0.7 : 0.85,
        ),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: p.accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: p.success,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: p.success.withValues(alpha: 0.5),
                  blurRadius: 7,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${entry.description.isEmpty ? 'Timer running' : entry.description}${project == null ? '' : ' · ${project.name}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          _LiveDurationBuilder(
            entry: entry,
            builder: (context, duration) => Text(
              formatDuration(duration),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          TextButton(
            onPressed: () => store.selectDestination(AppDestination.time),
            child: const Text('Open timer'),
          ),
        ],
      ),
    );
  }
}

class _LiveDurationBuilder extends StatefulWidget {
  const _LiveDurationBuilder({required this.entry, required this.builder});

  final TimeEntryModel entry;
  final Widget Function(BuildContext context, int seconds) builder;

  @override
  State<_LiveDurationBuilder> createState() => _LiveDurationBuilderState();
}

class _LiveDurationBuilderState extends State<_LiveDurationBuilder> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.entry.isRunning) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, widget.entry.durationSeconds());
}

class EntryRow extends StatelessWidget {
  const EntryRow({
    super.key,
    required this.store,
    required this.entry,
    this.dense = false,
    this.onEdit,
    this.onDelete,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final bool dense;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final project = store.projectById(entry.projectId);
    final client = store.clientById(project?.clientId);
    final currency = store.organization?.currency ?? 'EUR';
    final end = entry.end;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        hoverColor: p.tertiary.withValues(alpha: 0.5),
        onTap: onEdit,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 3 : 7,
            vertical: dense ? 8 : 10,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: p.tertiary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: entry.isRunning
                    ? Icon(Icons.graphic_eq_rounded, size: 17, color: p.accent)
                    : project == null
                    ? Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: p.textTertiary,
                      )
                    : ProjectDot(color: project.color, size: 10),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.description.isEmpty
                          ? 'Untitled entry'
                          : entry.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: dense ? 12.5 : 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (project != null) project.name,
                        if (client != null) client.name,
                        '${formatClock(entry.start)}–${end == null ? 'now' : formatClock(end)}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textTertiary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (entry.billable)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: SolidBadge(
                    label: dense
                        ? formatMoney(store.costForEntry(entry), currency)
                        : 'Billable',
                    color: p.success,
                  ),
                ),
              const SizedBox(width: 12),
              SizedBox(
                width: dense ? 64 : 78,
                child: Text(
                  formatDuration(entry.durationSeconds()),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: dense ? 12 : 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!dense && (onEdit != null || onDelete != null))
                PopupMenuButton<String>(
                  tooltip: 'Entry options',
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  icon: Icon(Icons.more_vert_rounded, color: p.textTertiary),
                  onSelected: (value) {
                    if (value == 'edit') onEdit?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (context) => [
                    if (onEdit != null)
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 17),
                            SizedBox(width: 8),
                            Text('Edit'),
                          ],
                        ),
                      ),
                    if (onDelete != null)
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 17,
                              color: p.danger,
                            ),
                            const SizedBox(width: 8),
                            Text('Delete', style: TextStyle(color: p.danger)),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeEntryEditorDialog extends StatefulWidget {
  const _TimeEntryEditorDialog({required this.store, this.original});

  final AppStore store;
  final TimeEntryModel? original;

  @override
  State<_TimeEntryEditorDialog> createState() => _TimeEntryEditorDialogState();
}

class _TimeEntryEditorDialogState extends State<_TimeEntryEditorDialog> {
  late final TextEditingController _description;
  late DateTime _start;
  late DateTime _end;
  String? _projectId;
  bool _billable = false;
  late Set<String> _tagIds;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    _description = TextEditingController(text: original?.description ?? '');
    final now = DateTime.now();
    _start =
        original?.start.toLocal() ?? DateTime(now.year, now.month, now.day, 9);
    _end =
        original?.end?.toLocal() ?? DateTime(now.year, now.month, now.day, 17);
    _projectId = original?.projectId;
    _billable = original?.billable ?? false;
    _tagIds = {...?original?.tags};
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _save() async {
    if (!_end.isAfter(_start)) {
      setState(() => _error = 'The end time must be after the start time.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final original = widget.original;
    if (original == null) {
      await widget.store.createTimeEntry(
        start: _start,
        end: _end,
        description: _description.text.trim(),
        projectId: _projectId,
        billable: _billable,
        tagIds: _tagIds.toList(growable: false),
      );
    } else {
      await widget.store.updateTimeEntry(
        original: original,
        start: _start,
        end: _end,
        description: _description.text.trim(),
        projectId: _projectId,
        billable: _billable,
        tagIds: _tagIds.toList(growable: false),
      );
    }
    if (!mounted) return;
    if (widget.store.errorMessage != null) {
      setState(() {
        _saving = false;
        _error = widget.store.errorMessage;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final projects = widget.store.projects
        .where((project) => !project.isArchived)
        .toList(growable: false);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      widget.original == null
                          ? 'Add time entry'
                          : 'Edit time entry',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                TextField(
                  controller: _description,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Description / location details',
                    prefixIcon: Icon(Icons.notes_rounded),
                  ),
                ),
                const SizedBox(height: 11),
                DropdownButtonFormField<String?>(
                  initialValue: _projectId,
                  decoration: const InputDecoration(
                    labelText: 'Project',
                    prefixIcon: Icon(Icons.folder_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No project'),
                    ),
                    for (final project in projects)
                      DropdownMenuItem<String?>(
                        value: project.id,
                        child: Row(
                          children: [
                            ProjectDot(color: project.color),
                            const SizedBox(width: 8),
                            Text(project.name),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _projectId = value;
                      final project = widget.store.projectById(value);
                      if (project != null && project.isBillable) {
                        _billable = true;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateButton(
                        label: 'Start',
                        value: _start,
                        onTap: () async {
                          final picked = await _pickDateTime(_start);
                          if (picked != null) setState(() => _start = picked);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DateButton(
                        label: 'End',
                        value: _end,
                        onTap: () async {
                          final picked = await _pickDateTime(_end);
                          if (picked != null) setState(() => _end = picked);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Billable'),
                  subtitle: const Text(
                    'Use this project’s configured hourly rate.',
                  ),
                  value: _billable,
                  onChanged: (value) => setState(() => _billable = value),
                ),
                if (widget.store.tags.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text('Tags', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final tag in widget.store.tags)
                        FilterChip(
                          label: Text(tag.name),
                          selected: _tagIds.contains(tag.id),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _tagIds.add(tag.id);
                              } else {
                                _tagIds.remove(tag.id);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: TextStyle(color: p.danger, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving…' : 'Save entry'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined),
        ),
        child: Text(
          '${formatShortDate(value)} · ${formatClock(value)}',
          style: TextStyle(
            color: SolidPalette.of(context).textPrimary,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final earliest = startOfDay(now.subtract(const Duration(days: 90)));
    final groups = <String, List<TimeEntryModel>>{};
    for (final entry in store.timeEntries) {
      final local = entry.start.toLocal();
      if (local.isBefore(earliest)) continue;
      groups.putIfAbsent(dateKey(local), () => []).add(entry);
    }

    return PageCanvas(
      title: 'Calendar',
      subtitle: 'Review tracked work by day. The web-style month grid is paired with a native fast list.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SurfaceCard(
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  color: SolidPalette.of(context).accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${groups.length} active days in the last 90 days',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      store.selectDestination(AppDestination.reporting),
                  child: const Text('Open reports'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (groups.isEmpty)
            const SurfaceCard(
              child: EmptyState(
                icon: Icons.calendar_month_outlined,
                title: 'No calendar activity',
                message: 'Tracked entries will appear here by day.',
              ),
            )
          else
            for (final group in groups.entries) ...[
              SurfaceCard(
                padding: const EdgeInsets.fromLTRB(11, 10, 11, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          formatDateTime(group.value.first.start.toLocal()),
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const Spacer(),
                        SolidBadge(
                          label: formatDuration(
                            group.value.fold<int>(
                              0,
                              (sum, item) =>
                                  sum +
                                  (item.isBreak ? 0 : item.durationSeconds()),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (final entry in group.value)
                      EntryRow(store: store, entry: entry, dense: true),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class TimesheetPage extends StatelessWidget {
  const TimesheetPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monday = startOfWeek(now);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final totals = [
      for (final day in days)
        store.report(start: day, end: endOfDay(day)).totalSeconds,
    ];
    final weekSeconds = totals.fold<int>(0, (sum, value) => sum + value);
    final p = SolidPalette.of(context);

    return PageCanvas(
      title: 'Timesheet',
      subtitle: 'Weekly overview with daily totals and client breakdowns.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SurfaceCard(
            child: Row(
              children: [
                Text(
                  'Week of ${formatShortDate(monday)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                Text(
                  formatDuration(weekSeconds),
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            padding: const EdgeInsets.all(0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: math.max(800, MediaQuery.sizeOf(context).width - 300),
                child: Column(
                  children: [
                    Container(
                      color: p.tertiary.withValues(alpha: 0.55),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < days.length; i++)
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    [
                                      'Mon',
                                      'Tue',
                                      'Wed',
                                      'Thu',
                                      'Fri',
                                      'Sat',
                                      'Sun',
                                    ][i],
                                    style: TextStyle(
                                      color: p.textTertiary,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    days[i].day.toString(),
                                    style: TextStyle(
                                      color: i == now.weekday - 1
                                          ? p.accent
                                          : p.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          for (final seconds in totals)
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    seconds == 0
                                        ? '—'
                                        : formatHoursDecimal(seconds),
                                    style: TextStyle(
                                      color: seconds == 0
                                          ? p.textTertiary
                                          : p.textPrimary,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    height: 4,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.tertiary,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: (seconds / 36000).clamp(
                                        0,
                                        1,
                                      ),
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: p.accent,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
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

class ReportingPage extends StatefulWidget {
  const ReportingPage({super.key, required this.store});

  final AppStore store;

  @override
  State<ReportingPage> createState() => _ReportingPageState();
}

class _ReportingPageState extends State<ReportingPage> {
  int _rangeDays = 30;
  String? _clientId;
  bool _exporting = false;

  ({DateTime start, DateTime end}) get _range {
    final now = DateTime.now();
    final start = _rangeDays == 0
        ? DateTime(2020)
        : startOfDay(now.subtract(Duration(days: _rangeDays - 1)));
    return (start: start, end: endOfDay(now));
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    final range = _range;
    try {
      await widget.store.exportDetailedCsv(
        start: range.start,
        end: range.end,
        clientId: _clientId,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = SolidPalette.of(context);
    final range = _range;
    final summary = store.report(
      start: range.start,
      end: range.end,
      clientId: _clientId,
    );
    final currency = store.organization?.currency ?? 'EUR';
    final byDay = summary.byDay.reversed.toList(growable: false);

    return PageCanvas(
      title: 'Reporting',
      subtitle: 'Overview',
      actions: [
        DropdownButton<int>(
          value: _rangeDays,
          underline: const SizedBox.shrink(),
          items: const [
            DropdownMenuItem(value: 7, child: Text('Last 7 days')),
            DropdownMenuItem(value: 30, child: Text('Last 30 days')),
            DropdownMenuItem(value: 90, child: Text('Last 90 days')),
            DropdownMenuItem(value: 0, child: Text('All time')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _rangeDays = value);
          },
        ),
        DropdownButton<String?>(
          value: _clientId,
          underline: const SizedBox.shrink(),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('All clients'),
            ),
            for (final client in store.clients)
              DropdownMenuItem<String?>(
                value: client.id,
                child: Text(client.name),
              ),
          ],
          onChanged: (value) => setState(() => _clientId = value),
        ),
        SecondaryActionButton(
          label: _exporting ? 'Exporting…' : 'Export CSV',
          icon: Icons.download_rounded,
          onPressed: _exporting ? null : _export,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AdaptiveMetricGrid(
            children: [
              MetricCard(
                label: 'Total tracked',
                value: formatDuration(summary.totalSeconds),
                icon: Icons.schedule_rounded,
              ),
              MetricCard(
                label: 'Billable time',
                value: formatDuration(summary.billableSeconds),
                icon: Icons.verified_rounded,
                accent: p.success,
              ),
              MetricCard(
                label: 'Total cost',
                value: formatMoney(summary.costCents, currency),
                icon: Icons.payments_outlined,
                accent: p.warning,
              ),
              MetricCard(
                label: 'Entries',
                value: summary.byDay
                    .fold<int>(0, (sum, _) => sum + 1)
                    .toString(),
                icon: Icons.list_alt_rounded,
              ),
            ],
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'Tracked time over time',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const Spacer(),
                    Text(
                      '${formatShortDate(range.start)} – ${formatShortDate(range.end)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 185,
                  child: byDay.isEmpty
                      ? const EmptyState(
                          icon: Icons.bar_chart_rounded,
                          title: 'No entries in this range',
                          message: 'Choose a wider date range or add time.',
                        )
                      : CustomPaint(
                          painter: _BarChartPainter(
                            values: byDay
                                .map((item) => item.seconds.toDouble())
                                .toList(growable: false),
                            barColor: p.accent,
                            gridColor: p.border,
                          ),
                          child: const SizedBox.expand(),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Cost by client',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (summary.byClient.isEmpty)
                  const EmptyState(
                    icon: Icons.business_outlined,
                    title: 'No client totals',
                    message:
                        'Time entries assigned to clients will appear here.',
                  )
                else ...[
                  _ReportTableHeader(),
                  for (final group in summary.byClient)
                    _ClientReportRow(
                      group: group,
                      totalSeconds: summary.totalSeconds,
                      currency: currency,
                    ),
                  Divider(color: p.border, height: 22),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Total',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            formatDuration(summary.totalSeconds),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: Text(
                            formatMoney(summary.costCents, currency),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportTableHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Client',
              style: TextStyle(color: p.textTertiary, fontSize: 11),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              'Duration',
              textAlign: TextAlign.right,
              style: TextStyle(color: p.textTertiary, fontSize: 11),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              'Cost',
              textAlign: TextAlign.right,
              style: TextStyle(color: p.textTertiary, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientReportRow extends StatelessWidget {
  const _ClientReportRow({
    required this.group,
    required this.totalSeconds,
    required this.currency,
  });

  final ReportGroup group;
  final int totalSeconds;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                ProjectDot(color: group.color ?? '#38bdf8'),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        totalSeconds == 0
                            ? '0%'
                            : '${(group.seconds / totalSeconds * 100).toStringAsFixed(1)}%',
                        style: TextStyle(color: p.textTertiary, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              formatDuration(group.seconds),
              textAlign: TextAlign.right,
              style: TextStyle(color: p.textSecondary, fontSize: 12.5),
            ),
          ),
          SizedBox(
            width: 130,
            child: Text(
              formatMoney(group.costCents, currency),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.values,
    required this.barColor,
    required this.gridColor,
  });

  final List<double> values;
  final Color barColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;
    final maxValue = values.fold<double>(0, math.max);
    final barSpace = size.width / values.length;
    final barWidth = math.min(24.0, math.max(3.0, barSpace * 0.55));
    final paint = Paint()..color = barColor;
    for (var i = 0; i < values.length; i++) {
      final normalized = maxValue == 0 ? 0.0 : values[i] / maxValue;
      final barHeight = normalized * (size.height - 12);
      final left = barSpace * i + (barSpace - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - barHeight, barWidth, barHeight),
          const Radius.circular(3),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.barColor != barColor ||
      oldDelegate.gridColor != gridColor;
}

class ClientsPage extends StatelessWidget {
  const ClientsPage({super.key, required this.store});

  final AppStore store;

  Future<void> _create(BuildContext context) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create client'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Client name',
              prefixIcon: Icon(Icons.business_outlined),
            ),
            onSubmitted: (value) async {
              await store.createClient(value);
              if (context.mounted && store.errorMessage == null) {
                Navigator.pop(context);
              }
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await store.createClient(controller.text);
              if (context.mounted && store.errorMessage == null) {
                Navigator.pop(context);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PageCanvas(
      title: 'Clients',
      subtitle: 'Clients group projects and make reporting easier.',
      actions: [
        PrimaryActionButton(
          label: 'Add client',
          icon: Icons.add_rounded,
          onPressed: () => _create(context),
        ),
      ],
      child: SurfaceCard(
        padding: const EdgeInsets.all(0),
        child: store.clients.isEmpty
            ? const EmptyState(
                icon: Icons.business_outlined,
                title: 'No clients yet',
                message: 'Create a client before assigning projects.',
              )
            : Column(
                children: [
                  for (var i = 0; i < store.clients.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.tertiary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              store.clients[i].name.isEmpty
                                  ? '?'
                                  : store.clients[i].name[0].toUpperCase(),
                              style: TextStyle(
                                color: p.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text(
                              store.clients[i].name,
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '${store.projects.where((project) => project.clientId == store.clients[i].id).length} projects',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (i < store.clients.length - 1)
                      Divider(height: 1, color: p.border),
                  ],
                ],
              ),
      ),
    );
  }
}

class ProjectsPage extends StatelessWidget {
  const ProjectsPage({super.key, required this.store});

  final AppStore store;

  Future<void> _create(BuildContext context) async {
    final name = TextEditingController();
    final rate = TextEditingController();
    String? clientId;
    bool billable = true;
    String color = '#38bdf8';
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Create project'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Project name',
                    prefixIcon: Icon(Icons.folder_outlined),
                  ),
                ),
                const SizedBox(height: 11),
                DropdownButtonFormField<String?>(
                  initialValue: clientId,
                  decoration: const InputDecoration(
                    labelText: 'Client',
                    prefixIcon: Icon(Icons.business_outlined),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('No client'),
                    ),
                    for (final client in store.clients)
                      DropdownMenuItem<String?>(
                        value: client.id,
                        child: Text(client.name),
                      ),
                  ],
                  onChanged: (value) => setDialogState(() => clientId = value),
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: rate,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: 'Hourly rate',
                          prefixText:
                              '${store.organization?.currencySymbol ?? '€'} ',
                          suffixText: '/ hour',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Billable'),
                      value: billable,
                      onChanged: (value) =>
                          setDialogState(() => billable = value),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('Color'),
                    const SizedBox(width: 12),
                    for (final value in const [
                      '#38bdf8',
                      '#34d399',
                      '#fbbf24',
                      '#fb7185',
                      '#a78bfa',
                      '#fb923c',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setDialogState(() => color = value),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: _parseProjectColor(value),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: color == value
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final parsedRate = double.tryParse(
                  rate.text.trim().replaceAll(',', '.'),
                );
                await store.createProject(
                  name: name.text,
                  color: color,
                  clientId: clientId,
                  billable: billable,
                  billableRate: parsedRate == null
                      ? null
                      : (parsedRate * 100).round(),
                );
                if (context.mounted && store.errorMessage == null) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Create project'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    rate.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final currency = store.organization?.currency ?? 'EUR';
    return PageCanvas(
      title: 'Projects',
      subtitle: 'Projects carry clients, billable status, and hourly rates.',
      actions: [
        PrimaryActionButton(
          label: 'Add project',
          icon: Icons.add_rounded,
          onPressed: () => _create(context),
        ),
      ],
      child: SurfaceCard(
        padding: const EdgeInsets.all(0),
        child: store.projects.isEmpty
            ? const EmptyState(
                icon: Icons.folder_outlined,
                title: 'No projects yet',
                message:
                    'Create a project and optionally attach an hourly rate.',
              )
            : Column(
                children: [
                  for (var i = 0; i < store.projects.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          ProjectDot(color: store.projects[i].color, size: 11),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  store.projects[i].name,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  store
                                          .clientById(
                                            store.projects[i].clientId,
                                          )
                                          ?.name ??
                                      'No client',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatDuration(store.projects[i].spentTime),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(width: 22),
                          if (store.projects[i].billableRate != null)
                            SolidBadge(
                              label:
                                  '${formatMoney(store.projects[i].billableRate!, currency)}/h',
                              color: p.success,
                            ),
                        ],
                      ),
                    ),
                    if (i < store.projects.length - 1)
                      Divider(height: 1, color: p.border),
                  ],
                ],
              ),
      ),
    );
  }
}

class TagsPage extends StatelessWidget {
  const TagsPage({super.key, required this.store});

  final AppStore store;

  Future<void> _create(BuildContext context) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create tag'),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Tag name',
              prefixIcon: Icon(Icons.sell_outlined),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              await store.createTag(controller.text);
              if (context.mounted && store.errorMessage == null) {
                Navigator.pop(context);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageCanvas(
      title: 'Tags',
      subtitle: 'Tags add flexible context to entries and reports.',
      actions: [
        PrimaryActionButton(
          label: 'Add tag',
          icon: Icons.add_rounded,
          onPressed: () => _create(context),
        ),
      ],
      child: SurfaceCard(
        child: store.tags.isEmpty
            ? const EmptyState(
                icon: Icons.sell_outlined,
                title: 'No tags yet',
                message: 'Create tags such as remote, urgent, or travel.',
              )
            : Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in store.tags)
                    Chip(
                      avatar: const Icon(Icons.sell_outlined, size: 15),
                      label: Text(tag.name),
                    ),
                ],
              ),
      ),
    );
  }
}

class MembersPage extends StatelessWidget {
  const MembersPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PageCanvas(
      title: 'Members',
      subtitle: 'People who can access this organization.',
      child: SurfaceCard(
        padding: const EdgeInsets.all(0),
        child: Column(
          children: [
            for (var i = 0; i < store.members.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: p.tertiary,
                      child: Text(
                        store.members[i].name.isEmpty
                            ? '?'
                            : store.members[i].name[0].toUpperCase(),
                        style: TextStyle(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            store.members[i].name.isEmpty
                                ? store.members[i].userId
                                : store.members[i].name,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          if (store.members[i].email.isNotEmpty)
                            Text(
                              store.members[i].email,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    if (store.members[i].role.isNotEmpty)
                      SolidBadge(label: store.members[i].role),
                  ],
                ),
              ),
              if (i < store.members.length - 1)
                Divider(height: 1, color: p.border),
            ],
          ],
        ),
      ),
    );
  }
}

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
    await widget.store.saveConnectionSettings(
      endpoint: _endpoint.text,
      clientId: _clientId.text,
    );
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
    final store = widget.store;
    final p = SolidPalette.of(context);
    final user = store.user;
    return PageCanvas(
      title: 'Settings',
      subtitle: 'Connection, account, and appearance.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: p.accentSoft,
                      child: Text(
                        (user?.name.trim().isNotEmpty ?? false)
                            ? user!.name.trim()[0].toUpperCase()
                            : '?',
                        style: TextStyle(
                          color: p.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Unknown user',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            user?.email ?? '',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    SecondaryActionButton(
                      label: 'Sign out',
                      icon: Icons.logout_rounded,
                      onPressed: store.logout,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Connection',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Changing the endpoint signs you out so account data stays isolated.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _endpoint,
                  decoration: const InputDecoration(
                    labelText: 'Server endpoint',
                    prefixIcon: Icon(Icons.link_rounded),
                  ),
                ),
                const SizedBox(height: 11),
                TextField(
                  controller: _clientId,
                  decoration: const InputDecoration(
                    labelText: 'OAuth client ID',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'OAuth callback: $oauthRedirectUri',
                  style: TextStyle(color: p.textTertiary, fontSize: 11),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    PrimaryActionButton(
                      label: 'Save connection',
                      icon: Icons.save_outlined,
                      onPressed: _saveConnection,
                    ),
                    SecondaryActionButton(
                      label: _testing ? 'Testing…' : 'Test connection',
                      icon: Icons.wifi_tethering_rounded,
                      onPressed: _testing ? null : _test,
                    ),
                    if (_testResult != null)
                      Center(
                        child: Text(
                          _testResult!
                              ? 'Server reachable'
                              : 'Connection failed',
                          style: TextStyle(
                            color: _testResult! ? p.success : p.danger,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appearance',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Match the Solidtime web app or follow your system theme.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'system',
                      label: Text('System'),
                      icon: Icon(Icons.brightness_auto_rounded, size: 16),
                    ),
                    ButtonSegment(
                      value: 'light',
                      label: Text('Light'),
                      icon: Icon(Icons.light_mode_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 'dark',
                      label: Text('Dark'),
                      icon: Icon(Icons.dark_mode_outlined, size: 16),
                    ),
                  ],
                  selected: {store.themeMode},
                  onSelectionChanged: (value) =>
                      store.setThemeMode(value.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SurfaceCard(
            child: Row(
              children: [
                Icon(Icons.favorite_outline_rounded, color: p.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Solidtime Native 1.0.0 · Unofficial Flutter client. Data is stored on your Solidtime server.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _parseProjectColor(String value) {
  final parsed = int.tryParse(value.replaceFirst('#', ''), radix: 16);
  return parsed == null ? const Color(0xFF38BDF8) : Color(parsed | 0xFF000000);
}
