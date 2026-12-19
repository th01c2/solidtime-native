import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';
import '../time_tracker.dart';
import 'time_entry_editor.dart';

class TimePage extends StatefulWidget {
  const TimePage({super.key, required this.store});

  final AppStore store;

  @override
  State<TimePage> createState() => _TimePageState();
}

class _TimePageState extends State<TimePage> {
  final Set<String> _selectedIds = <String>{};
  bool _deleting = false;

  Future<void> _deleteEntry(TimeEntryModel entry) async {
    await _deleteEntries([entry]);
  }

  Future<void> _deleteEntries(List<TimeEntryModel> entries) async {
    if (entries.isEmpty || _deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          entries.length == 1
              ? 'Delete time entry?'
              : 'Delete ${entries.length} time entries?',
        ),
        content: Text(
          entries.length == 1
              ? 'This permanently removes “${entries.first.description.isEmpty ? 'No description' : entries.first.description}”.'
              : 'The selected time entries will be permanently deleted.',
        ),
        actions: [
          GhostActionButton(
            label: 'Cancel',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          PrimaryActionButton(
            label: 'Delete',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _deleting = true);
    for (final entry in entries) {
      await widget.store.deleteTimeEntry(entry);
      if (mounted) setState(() => _selectedIds.remove(entry.id));
    }
    if (mounted) setState(() => _deleting = false);
  }

  Future<void> _continueEntry(TimeEntryModel entry) async {
    if (widget.store.activeTimeEntry != null) {
      await widget.store.stopTimer();
    }
    await widget.store.startTimer(
      description: entry.description,
      projectId: entry.projectId,
      taskId: entry.taskId,
      billable: entry.billable,
      tagIds: entry.tags,
    );
  }

  Future<void> _deleteSelected(List<TimeEntryModel> entries) async {
    await _deleteEntries(
      entries
          .where((entry) => _selectedIds.contains(entry.id))
          .toList(growable: false),
    );
  }

  void _toggleGroup(_DayEntryGroup group, bool selected) {
    setState(() {
      for (final entry in group.entries) {
        if (selected) {
          _selectedIds.add(entry.id);
        } else {
          _selectedIds.remove(entry.id);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = SolidPalette.of(context);
    final large = MediaQuery.sizeOf(context).width >= 1024;
    final entries = store.timeEntries
        .where((entry) => !entry.isRunning)
        .toList(growable: false);
    final byDay = <String, List<TimeEntryModel>>{};
    for (final entry in entries) {
      byDay.putIfAbsent(dateKey(entry.start), () => []).add(entry);
    }
    final dayKeys = byDay.keys.toList(growable: false)
      ..sort((a, b) => b.compareTo(a));
    final groupedDays = [
      for (final key in dayKeys) _DayEntries.fromEntries(byDay[key]!),
    ];
    final rows = <Object>[];
    for (final day in groupedDays) {
      rows.add(day);
      rows.addAll(day.groups);
    }

    return CustomScrollView(
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: MainContainer(
            child: Padding(
              padding: EdgeInsets.only(
                top: large ? 32 : 20,
                bottom: large ? 24 : 16,
              ),
              child: SolidTimeTracker(store: store),
            ),
          ),
        ),
        if (_selectedIds.isNotEmpty)
          SliverToBoxAdapter(
            child: _MassActionBar(
              count: _selectedIds.length,
              busy: _deleting,
              onClear: () => setState(_selectedIds.clear),
              onDelete: () => _deleteSelected(entries),
            ),
          ),
        if (groupedDays.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.access_time_filled,
              title: 'No time entries found',
              message: 'Create your first time entry now!',
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = rows[index];
                if (item is _DayEntries) {
                  return _DayHeading(
                    day: item.day,
                    workSeconds: item.workSeconds,
                    breakSeconds: item.breakSeconds,
                    selected:
                        item.groups.isNotEmpty &&
                        item.entries.every(
                          (entry) => _selectedIds.contains(entry.id),
                        ),
                    onSelected: (value) {
                      setState(() {
                        for (final entry in item.entries) {
                          if (value) {
                            _selectedIds.add(entry.id);
                          } else {
                            _selectedIds.remove(entry.id);
                          }
                        }
                      });
                    },
                  );
                }
                final group = item as _DayEntryGroup;
                return _TimeEntryRow(
                  store: store,
                  group: group,
                  selected: group.entries.every(
                    (entry) => _selectedIds.contains(entry.id),
                  ),
                  onSelected: (value) => _toggleGroup(group, value),
                  onEdit: () => showTimeEntryEditor(
                    context,
                    store,
                    original: group.entries.first,
                  ),
                  onContinue: group.entries.length == 1
                      ? () => _continueEntry(group.entries.first)
                      : null,
                  onDelete: group.entries.length == 1
                      ? () => _deleteEntry(group.entries.first)
                      : () => _deleteEntries(group.entries),
                );
              },
              childCount: rows.length,
              addAutomaticKeepAlives: false,
              addRepaintBoundaries: true,
            ),
          ),
        if (entries.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'All time entries are loaded!',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textTertiary, fontSize: 13),
              ),
            ),
          ),
      ],
    );
  }
}

class _DayEntries {
  const _DayEntries({
    required this.day,
    required this.entries,
    required this.groups,
    required this.workSeconds,
    required this.breakSeconds,
  });

  final DateTime day;
  final List<TimeEntryModel> entries;
  final List<_DayEntryGroup> groups;
  final int workSeconds;
  final int breakSeconds;

  factory _DayEntries.fromEntries(List<TimeEntryModel> entries) {
    final groups = <_DayEntryGroup>[];
    for (final entry in entries) {
      final index = groups.indexWhere((group) => group.matches(entry));
      if (index == -1) {
        groups.add(_DayEntryGroup([entry]));
      } else {
        groups[index].add(entry);
      }
    }
    final work = entries
        .where((entry) => !entry.isBreak)
        .fold<int>(0, (sum, entry) => sum + entry.durationSeconds());
    final breaks = entries
        .where((entry) => entry.isBreak)
        .fold<int>(0, (sum, entry) => sum + entry.durationSeconds());
    return _DayEntries(
      day: entryDay(entries.first.start),
      entries: entries,
      groups: groups,
      workSeconds: work,
      breakSeconds: breaks,
    );
  }
}

class _DayEntryGroup {
  _DayEntryGroup(this.entries) {
    start = entries
        .map((entry) => entry.start)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    end = entries
        .map((entry) => entry.end ?? entry.start)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    seconds = entries.fold<int>(
      0,
      (sum, entry) => sum + entry.durationSeconds(),
    );
  }

  final List<TimeEntryModel> entries;
  late DateTime start;
  late DateTime end;
  late int seconds;

  TimeEntryModel get first => entries.first;

  bool matches(TimeEntryModel entry) {
    final representative = entries.first;
    return representative.projectId == entry.projectId &&
        representative.description == entry.description &&
        representative.billable == entry.billable &&
        representative.type == entry.type;
  }

  void add(TimeEntryModel entry) {
    entries.add(entry);
    if (entry.start.isBefore(start)) start = entry.start;
    final entryEnd = entry.end ?? entry.start;
    if (entryEnd.isAfter(end)) end = entryEnd;
    seconds += entry.durationSeconds();
  }
}

DateTime entryDay(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({
    required this.day,
    required this.workSeconds,
    required this.breakSeconds,
    required this.selected,
    required this.onSelected,
  });

  final DateTime day;
  final int workSeconds;
  final int breakSeconds;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? p.secondary
            : p.background,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: MainContainer(
        child: Row(
          children: [
            SolidCheckbox(value: selected, onChanged: onSelected),
            const SizedBox(width: 10),
            Text(
              formatDayHeading(day),
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            Text(
              breakSeconds == 0
                  ? formatHumanDuration(workSeconds)
                  : '${formatHumanDuration(workSeconds)} work',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (breakSeconds > 0)
              Text(
                ' · ${formatHumanDuration(breakSeconds)} break',
                style: TextStyle(color: p.textSecondary, fontSize: 13),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimeEntryRow extends StatelessWidget {
  const _TimeEntryRow({
    required this.store,
    required this.group,
    required this.selected,
    required this.onSelected,
    required this.onEdit,
    required this.onDelete,
    this.onContinue,
  });

  final AppStore store;
  final _DayEntryGroup group;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final VoidCallback onEdit;
  final VoidCallback? onContinue;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final entry = group.first;
    final project = store.projectById(entry.projectId);
    final taskMatches = store.tasks
        .where((item) => item.id == entry.taskId)
        .toList(growable: false);
    return Container(
      decoration: BoxDecoration(
        color: p.background,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: MainContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 820;
            final description = InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                child: Text(
                  entry.isBreak
                      ? 'Break'
                      : entry.description.isEmpty
                      ? 'No description'
                      : entry.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: entry.description.isEmpty || entry.isBreak
                        ? p.textSecondary
                        : p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
            );
            final projectBadge = entry.isBreak
                ? SolidBadge(
                    label: 'Break',
                    icon: Icons.coffee_rounded,
                    dense: true,
                  )
                : SolidProjectBadge(
                    name: project?.name ?? 'No Project',
                    color: project?.color,
                    taskName: taskMatches.isEmpty
                        ? null
                        : taskMatches.first.name,
                  );
            final range = Text(
              '${formatClock(group.start)} - ${formatClock(group.end)}',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            );
            final duration = SizedBox(
              width: 86,
              child: Text(
                formatHumanDuration(group.seconds),
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            );
            final actions = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (group.entries.length > 1)
                  SolidBadge(label: '${group.entries.length}', dense: true),
                if (!entry.isBreak)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: SolidIconButton(
                      tooltip: entry.billable ? 'Billable' : 'Non Billable',
                      icon: entry.billable
                          ? Icons.verified_rounded
                          : Icons.verified_outlined,
                      color: entry.billable ? p.accent : p.textQuaternary,
                      size: 28,
                      iconSize: 16,
                      onPressed: onEdit,
                    ),
                  ),
                if (onContinue != null)
                  SolidIconButton(
                    tooltip: 'Continue',
                    icon: Icons.play_arrow_rounded,
                    size: 28,
                    iconSize: 16,
                    onPressed: onContinue,
                  ),
                PopupMenuButton<String>(
                  tooltip: 'More options',
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: p.textTertiary,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      height: 34,
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: p.textTertiary,
                          ),
                          const SizedBox(width: 9),
                          const Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      height: 34,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 16,
                            color: p.danger,
                          ),
                          const SizedBox(width: 9),
                          Text('Delete', style: TextStyle(color: p.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );

            if (desktop) {
              return SizedBox(
                height: 48,
                child: Row(
                  children: [
                    SolidCheckbox(value: selected, onChanged: onSelected),
                    const SizedBox(width: 10),
                    Expanded(flex: 4, child: description),
                    const SizedBox(width: 12),
                    Flexible(flex: 3, child: projectBadge),
                    const Spacer(),
                    range,
                    const SizedBox(width: 14),
                    duration,
                    const SizedBox(width: 6),
                    actions,
                  ],
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      SolidCheckbox(value: selected, onChanged: onSelected),
                      const SizedBox(width: 8),
                      Expanded(child: description),
                      duration,
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 24),
                        child: projectBadge,
                      ),
                      const Spacer(),
                      actions,
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MassActionBar extends StatelessWidget {
  const _MassActionBar({
    required this.count,
    required this.busy,
    required this.onClear,
    required this.onDelete,
  });

  final int count;
  final bool busy;
  final VoidCallback onClear;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.secondary,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: MainContainer(
        child: SizedBox(
          height: 42,
          child: Row(
            children: [
              Text(
                '$count selected',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              GhostActionButton(
                label: 'Clear',
                compact: true,
                onPressed: busy ? null : onClear,
              ),
              const SizedBox(width: 4),
              SecondaryActionButton(
                label: busy ? 'Deleting…' : 'Delete',
                icon: Icons.delete_outline_rounded,
                compact: true,
                loading: busy,
                onPressed: busy ? null : onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
