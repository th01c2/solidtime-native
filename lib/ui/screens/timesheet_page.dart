import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';
import 'time_entry_editor.dart';

class TimesheetPage extends StatefulWidget {
  const TimesheetPage({super.key, required this.store});

  final AppStore store;

  @override
  State<TimesheetPage> createState() => _TimesheetPageState();
}

class _TimesheetPageState extends State<TimesheetPage> {
  late DateTime _anchor = startOfDay(DateTime.now());
  final Set<String> _emptyRows = <String>{};
  bool _copying = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.store.activeTimeEntry != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  DateTime get _weekStart =>
      _weekStartFor(_anchor, widget.store.user?.weekStart);

  List<DateTime> get _weekDays => [
    for (var i = 0; i < 7; i++) _weekStart.add(Duration(days: i)),
  ];

  void _moveWeek(int direction) {
    setState(() {
      _anchor = _weekStart.add(Duration(days: direction * 7));
      _emptyRows.clear();
    });
  }

  void _currentWeek() {
    setState(() {
      _anchor = startOfDay(DateTime.now());
      _emptyRows.clear();
    });
  }

  Future<void> _openCell(_TimesheetRowData row, int dayIndex) async {
    final day = _weekDays[dayIndex];
    final existing = widget.store.timeEntries
        .where((entry) {
          final local = entry.start.toLocal();
          final sortedEntryTags = [...entry.tags]..sort();
          return dateKey(local) == dateKey(day) &&
              entry.projectId == row.projectId &&
              (entry.taskId ?? '') == (row.taskId ?? '') &&
              entry.billable == row.billable &&
              sortedEntryTags.join(',') == row.tags.join(',') &&
              entry.type == row.type;
        })
        .toList(growable: false);
    await showTimeEntryEditor(
      context,
      widget.store,
      original: existing.isEmpty ? null : existing.first,
      initialStart: day.add(const Duration(hours: 9)),
      initialEnd: day.add(const Duration(hours: 17)),
      initialProjectId: row.projectId,
      initialTaskId: row.taskId,
      initialBillable: row.billable,
    );
  }

  Future<void> _addRowWithProject(String? projectId, String? taskId) async {
    final day = _weekDays.first;
    await showTimeEntryEditor(
      context,
      widget.store,
      initialStart: day.add(const Duration(hours: 9)),
      initialEnd: day.add(const Duration(hours: 17)),
      initialProjectId: projectId,
      initialTaskId: taskId,
    );
  }

  Future<void> _copyLastWeek({required bool withTime}) async {
    if (_copying) return;
    final previousStart = _weekStart.subtract(const Duration(days: 7));
    final previousEnd = endOfDay(previousStart.add(const Duration(days: 6)));
    final previousEntries = widget.store.timeEntries
        .where((entry) {
          final local = entry.start.toLocal();
          return !entry.isRunning &&
              !local.isBefore(previousStart) &&
              !local.isAfter(previousEnd);
        })
        .toList(growable: false);
    if (previousEntries.isEmpty) return;
    if (withTime) {
      setState(() => _copying = true);
      for (final entry in previousEntries) {
        await widget.store.createTimeEntry(
          start: entry.start.add(const Duration(days: 7)),
          end: entry.end!.add(const Duration(days: 7)),
          description: entry.description,
          projectId: entry.projectId,
          taskId: entry.taskId,
          billable: entry.billable,
          tagIds: entry.tags,
        );
      }
      if (mounted) setState(() => _copying = false);
      return;
    }
    setState(() {
      for (final entry in previousEntries) {
        if (entry.type == 'break') continue;
        _emptyRows.add(
          _rowKey(
            entry.projectId,
            entry.taskId,
            entry.billable,
            entry.tags,
            entry.type,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final store = widget.store;
    final large = MediaQuery.sizeOf(context).width >= 1024;
    final viewport = MediaQuery.sizeOf(context).width;
    final horizontal = viewport >= 1024
        ? 24.0
        : viewport >= 640
        ? 16.0
        : 8.0;
    final days = _weekDays;
    final weekStart = _weekStart;
    final weekEnd = endOfDay(weekStart.add(const Duration(days: 6)));
    final entries = widget.store.timeEntries
        .where((entry) {
          final local = entry.start.toLocal();
          return !local.isBefore(weekStart) && !local.isAfter(weekEnd);
        })
        .toList(growable: false);

    final rowsByKey = <String, _TimesheetRowData>{};
    for (final entry in entries) {
      final key = _rowKey(
        entry.projectId,
        entry.taskId,
        entry.billable,
        entry.tags,
        entry.type,
      );
      final dayIndex = startOfDay(entry.start.toLocal())
          .difference(weekStart)
          .inDays;
      if (dayIndex < 0 || dayIndex > 6) continue;
      rowsByKey
          .putIfAbsent(
            key,
            () => _TimesheetRowData(
              key: key,
              projectId: entry.projectId,
              taskId: entry.taskId,
              type: entry.type,
              billable: entry.billable,
              tags: entry.tags,
            ),
          )
          .add(dayIndex, entry.durationSeconds(), running: entry.isRunning);
    }
    for (final key in _emptyRows) {
      if (rowsByKey.containsKey(key)) continue;
      final decoded = jsonDecode(key) as List<dynamic>;
      final projectId = decoded[0] as String?;
      final taskId = decoded[1] as String?;
      final billable = decoded[2] as bool;
      final tags = (decoded[3] as List<dynamic>).cast<String>();
      final type = decoded[4] as String;
      rowsByKey[key] = _TimesheetRowData(
        key: key,
        projectId: projectId,
        taskId: taskId,
        type: type,
        billable: billable,
        tags: tags,
      );
    }
    final permanentBreakKey = _rowKey(
      null,
      null,
      false,
      const <String>[],
      'break',
    );
    if ((widget.store.organization?.breaksEnabled ?? false) &&
        !rowsByKey.containsKey(permanentBreakKey)) {
      rowsByKey[permanentBreakKey] = _TimesheetRowData(
        key: permanentBreakKey,
        projectId: null,
        taskId: null,
        type: 'break',
        billable: false,
        tags: const [],
      );
    }
    final userKeys = _emptyRows.where(rowsByKey.containsKey).toSet();
    final workRows =
        rowsByKey.values
            .where((row) => row.type != 'break' && !userKeys.contains(row.key))
            .toList(growable: false)
          ..sort((a, b) {
            final projectA = store.projectById(a.projectId)?.name ?? '';
            final projectB = store.projectById(b.projectId)?.name ?? '';
            final projectOrder = projectA.toLowerCase().compareTo(
              projectB.toLowerCase(),
            );
            if (projectOrder != 0) return projectOrder;
            final taskA = _taskName(store.tasks, a.taskId);
            final taskB = _taskName(store.tasks, b.taskId);
            final taskOrder = taskA.toLowerCase().compareTo(
              taskB.toLowerCase(),
            );
            if (taskOrder != 0) return taskOrder;
            if (a.billable != b.billable) return a.billable ? -1 : 1;
            return a.tags.join(',').compareTo(b.tags.join(','));
          });
    final userRows = <_TimesheetRowData>[];
    for (final key in _emptyRows) {
      final row = rowsByKey[key];
      if (row != null) userRows.add(row);
    }
    final breakRows = rowsByKey.values
        .where((row) => row.type == 'break')
        .toList(growable: false);
    final rows = [...workRows, ...userRows, ...breakRows];
    final dayTotals = List<int>.filled(7, 0);
    final dayBreakTotals = List<int>.filled(7, 0);
    for (final row in rows) {
      for (var i = 0; i < 7; i++) {
        if (row.type == 'break') {
          dayBreakTotals[i] += row.seconds[i];
        } else {
          dayTotals[i] += row.seconds[i];
        }
      }
    }
    final weekTotal = dayTotals.fold<int>(0, (sum, value) => sum + value);
    final weekNumber = _isoWeekNumber(weekStart);
    final result = _TimesheetResult(
      days: days,
      rows: rows,
      dayTotals: dayTotals,
      dayBreakTotals: dayBreakTotals,
      weekTotal: weekTotal,
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: large ? 32 : 20),
          Padding(
            padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Row(
                  children: [
                    _TimesheetNavigator(
                      label: formatRangeLabel(days.first, days.last),
                      secondary: 'W$weekNumber',
                      onPrevious: () => _moveWeek(-1),
                      onNext: () => _moveWeek(1),
                      onCurrent: _currentWeek,
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'WEEK TOTAL',
                          style: TextStyle(
                            color: p.textTertiary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          formatHumanDuration(weekTotal),
                          style: TextStyle(
                            color: p.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          _TimesheetGrid(
            store: widget.store,
            result: result,
            onCellTap: _openCell,
            onAddRow: _addRowWithProject,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            child: Align(
              alignment: Alignment.centerLeft,
              child: PopupMenuButton<bool>(
                tooltip: 'Copy last week',
                offset: const Offset(0, 34),
                onSelected: (withTime) => _copyLastWeek(withTime: withTime),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: false,
                    height: 38,
                    child: Row(
                      children: [
                        Icon(
                          Icons.list_rounded,
                          size: 18,
                          color: p.textTertiary,
                        ),
                        const SizedBox(width: 9),
                        const Text('Copy rows only'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: true,
                    height: 38,
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time_filled,
                          size: 18,
                          color: p.textTertiary,
                        ),
                        const SizedBox(width: 9),
                        const Text('Copy rows and time entries'),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_copying)
                        const SizedBox.square(
                          dimension: 14,
                          child: CircularProgressIndicator(strokeWidth: 1.8),
                        )
                      else
                        const SizedBox.shrink(),
                      if (_copying) const SizedBox(width: 6),
                      Text(
                        'Copy last week',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 14,
                        color: p.textTertiary,
                      ),
                    ],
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

class _TimesheetResult {
  const _TimesheetResult({
    required this.days,
    required this.rows,
    required this.dayTotals,
    required this.dayBreakTotals,
    required this.weekTotal,
  });

  final List<DateTime> days;
  final List<_TimesheetRowData> rows;
  final List<int> dayTotals;
  final List<int> dayBreakTotals;
  final int weekTotal;
}

class _TimesheetRowData {
  _TimesheetRowData({
    required this.key,
    required this.projectId,
    required this.taskId,
    required this.type,
    required this.billable,
    required List<String> tags,
  }) : tags = [...tags]..sort();

  final String key;
  final String? projectId;
  final String? taskId;
  final String type;
  bool billable;
  final List<String> tags;
  final List<int> seconds = List<int>.filled(7, 0);
  final Set<int> runningDays = <int>{};

  int get totalSeconds => seconds.fold<int>(0, (sum, value) => sum + value);

  void add(int dayIndex, int value, {bool running = false}) {
    if (dayIndex >= 0 && dayIndex < 7) {
      seconds[dayIndex] += value;
      if (running) runningDays.add(dayIndex);
    }
  }
}

class _TimesheetNavigator extends StatelessWidget {
  const _TimesheetNavigator({
    required this.label,
    required this.secondary,
    required this.onPrevious,
    required this.onNext,
    required this.onCurrent,
  });

  final String label;
  final String secondary;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onCurrent;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: p.card,
        border: Border.all(color: p.inputBorder),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SolidIconButton(
            tooltip: 'Previous week',
            icon: Icons.chevron_left_rounded,
            size: 32,
            onPressed: onPrevious,
          ),
          Container(width: 1, height: 32, color: p.cardBorder),
          InkWell(
            onTap: onCurrent,
            child: SizedBox(
              width: 216,
              height: 32,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: p.textTertiary,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '· $secondary',
                      style: TextStyle(color: p.textTertiary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, height: 32, color: p.cardBorder),
          SolidIconButton(
            tooltip: 'Next week',
            icon: Icons.chevron_right_rounded,
            size: 32,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _TimesheetGrid extends StatelessWidget {
  const _TimesheetGrid({
    required this.store,
    required this.result,
    required this.onCellTap,
    required this.onAddRow,
  });

  final AppStore store;
  final _TimesheetResult result;
  final void Function(_TimesheetRowData row, int dayIndex) onCellTap;
  final void Function(String? projectId, String? taskId) onAddRow;

  static const double projectWidth = 420;
  static const double minimumDayWidth = 116;
  static const double maximumDayWidth = 120;
  static const double totalWidth = 100;
  static const double actionWidth = 40;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    const minimumWidth =
        projectWidth + (minimumDayWidth * 7) + totalWidth + actionWidth;
    const maximumFixedWidth =
        projectWidth + (maximumDayWidth * 7) + totalWidth + actionWidth;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = math.max(constraints.maxWidth, minimumWidth);
        final dayWidth = tableWidth >= maximumFixedWidth
            ? maximumDayWidth
            : minimumDayWidth;
        final projectWidthValue =
            tableWidth - (dayWidth * 7) - totalWidth - actionWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: p.border),
                  bottom: BorderSide(color: p.border),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(context, projectWidthValue, dayWidth),
                  for (final row in result.rows)
                    _TimesheetRow(
                      row: row,
                      store: store,
                      days: result.days,
                      projectWidth: projectWidthValue,
                      dayWidth: dayWidth,
                      onCellTap: (dayIndex) => onCellTap(row, dayIndex),
                    ),
                  _addRow(context),
                  _totalRow(context, projectWidthValue, dayWidth),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header(
    BuildContext context,
    double projectWidthValue,
    double dayWidth,
  ) {
    final p = SolidPalette.of(context);
    final headerColor = Theme.of(context).brightness == Brightness.dark
        ? p.secondary
        : p.chrome;
    return Container(
      height: 24,
      color: headerColor,
      child: Row(
        children: [
          Container(
            width: projectWidthValue,
            padding: const EdgeInsets.only(left: 28, right: 12),
            alignment: Alignment.centerLeft,
            child: Text(
              'Project',
              style: TextStyle(color: p.textTertiary, fontSize: 12),
            ),
          ),
          for (final day in result.days)
            Container(
              width: dayWidth,
              alignment: Alignment.center,
              child: Text(
                formatDayShort(day),
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          Container(
            width: totalWidth,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerRight,
            child: Text(
              'Total',
              style: TextStyle(color: p.textTertiary, fontSize: 12),
            ),
          ),
          const SizedBox(width: actionWidth),
        ],
      ),
    );
  }

  Widget _addRow(BuildContext context) {
    final p = SolidPalette.of(context);
    final projects = store.projects
        .where((project) => !project.isArchived)
        .toList(growable: false);
    final tasks = store.tasks
        .where((task) => !task.isDone)
        .toList(growable: false);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: PopupMenuButton<String>(
          tooltip: 'Add row',
          offset: const Offset(0, 34),
          onSelected: (value) {
            if (value == '__none__') {
              onAddRow(null, null);
            } else if (value.startsWith('project:')) {
              onAddRow(value.substring('project:'.length), null);
            } else if (value.startsWith('task:')) {
              final taskId = value.substring('task:'.length);
              final matches = tasks
                  .where((task) => task.id == taskId)
                  .toList(growable: false);
              if (matches.isNotEmpty) {
                onAddRow(matches.first.projectId, matches.first.id);
              }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem<String>(
              value: '__none__',
              height: 34,
              child: Text('No Project'),
            ),
            for (final project in projects)
              PopupMenuItem<String>(
                value: 'project:${project.id}',
                height: 34,
                child: Row(
                  children: [
                    ProjectDot(color: project.color, size: 9),
                    const SizedBox(width: 8),
                    Text(project.name),
                  ],
                ),
              ),
            for (final task in tasks)
              PopupMenuItem<String>(
                value: 'task:${task.id}',
                height: 34,
                child: Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: Row(
                    children: [
                      Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 15,
                        color: p.textTertiary,
                      ),
                      const SizedBox(width: 6),
                      Text(task.name),
                    ],
                  ),
                ),
              ),
          ],
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 16, color: p.textTertiary),
              const SizedBox(width: 5),
              Text(
                'Add row',
                style: TextStyle(
                  color: p.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _totalRow(
    BuildContext context,
    double projectWidthValue,
    double dayWidth,
  ) {
    final p = SolidPalette.of(context);
    final totalColor = Theme.of(context).brightness == Brightness.dark
        ? p.secondary
        : p.chrome;
    return Container(
      height: result.dayBreakTotals.any((value) => value > 0) ? 38 : 24,
      color: totalColor,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Container(
            width: projectWidthValue,
            padding: const EdgeInsets.only(left: 28, right: 12),
            alignment: Alignment.centerLeft,
            child: Text(
              'Total',
              style: TextStyle(color: p.textTertiary, fontSize: 12),
            ),
          ),
          for (var i = 0; i < 7; i++)
            Container(
              width: dayWidth,
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    result.dayTotals[i] == 0
                        ? '-'
                        : '${formatHumanDuration(result.dayTotals[i])}'
                              '${result.dayBreakTotals[i] > 0 ? ' work' : ''}',
                    style: TextStyle(
                      color:
                          i ==
                              startOfDay(DateTime.now())
                                  .difference(result.days.first)
                                  .inDays
                          ? p.textPrimary
                          : p.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (result.dayBreakTotals[i] > 0)
                    Text(
                      '${formatHumanDuration(result.dayBreakTotals[i])} break',
                      style: TextStyle(color: p.textTertiary, fontSize: 10),
                    ),
                ],
              ),
            ),
          Container(
            width: totalWidth,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerRight,
            child: Text(
              '${formatHumanDuration(result.weekTotal)}'
              '${result.dayBreakTotals.any((value) => value > 0) ? ' work' : ''}',
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: actionWidth),
        ],
      ),
    );
  }
}

class _TimesheetRow extends StatelessWidget {
  const _TimesheetRow({
    required this.row,
    required this.store,
    required this.days,
    required this.projectWidth,
    required this.dayWidth,
    required this.onCellTap,
  });

  final _TimesheetRowData row;
  final AppStore store;
  final List<DateTime> days;
  final double projectWidth;
  final double dayWidth;
  final ValueChanged<int> onCellTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final project = store.projectById(row.projectId);
    final client = store.clientById(project?.clientId);
    final taskMatches = store.tasks
        .where((item) => item.id == row.taskId)
        .toList(growable: false);
    final task = taskMatches.isEmpty ? null : taskMatches.first;
    final today = startOfDay(DateTime.now());
    return Container(
      height: 48,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Container(
            width: projectWidth,
            color: p.background,
            padding: const EdgeInsets.only(left: 16, right: 12),
            child: Row(
              children: [
                if (row.type == 'break')
                  Icon(Icons.coffee_rounded, size: 16, color: p.textSecondary)
                else
                  ProjectDot(color: project?.color ?? '#717171', size: 10),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          row.type == 'break'
                              ? 'Break'
                              : project?.name ?? 'No Project',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.textPrimary, fontSize: 13),
                        ),
                      ),
                      if (task != null) ...[
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 15,
                          color: p.textSecondary,
                        ),
                        Flexible(
                          child: Text(
                            task.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                      if (client != null) ...[
                        Text(
                          '•',
                          style: TextStyle(color: p.textTertiary, fontSize: 12),
                        ),
                        Flexible(
                          child: Text(
                            client.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textTertiary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (row.type != 'break')
                  Opacity(
                    opacity: 0.5,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SolidIconButton(
                          tooltip: row.tags.isEmpty
                              ? 'Tags'
                              : 'Tags (${row.tags.length})',
                          icon: row.tags.isEmpty
                              ? Icons.sell_outlined
                              : Icons.sell_rounded,
                          color: p.textTertiary,
                          size: 32,
                          iconSize: 20,
                          onPressed: null,
                        ),
                        SolidIconButton(
                          tooltip: row.billable ? 'Billable' : 'Non Billable',
                          icon: row.billable
                              ? Icons.verified_rounded
                              : Icons.verified_outlined,
                          color: row.billable ? p.accent : p.textQuaternary,
                          size: 32,
                          iconSize: 20,
                          onPressed: null,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < 7; i++)
            Container(
              width: dayWidth,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: days[i] == today ? p.background : Colors.transparent,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: row.runningDays.contains(i) ? null : () => onCellTap(i),
                child: Opacity(
                  opacity: row.runningDays.contains(i) ? 0.5 : 1,
                  child: Container(
                    width: 80,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.inputBorder),
                    ),
                    child: Text(
                      row.seconds[i] == 0
                          ? '-'
                          : formatHumanDuration(row.seconds[i]),
                      style: TextStyle(
                        color: row.seconds[i] == 0
                            ? p.textQuaternary
                            : p.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Container(
            width: _TimesheetGrid.totalWidth,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              row.totalSeconds == 0
                  ? '-'
                  : formatHumanDuration(row.totalSeconds),
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: _TimesheetGrid.actionWidth),
        ],
      ),
    );
  }
}

String _rowKey(
  String? projectId,
  String? taskId,
  bool billable,
  List<String> tags,
  String type,
) => jsonEncode([
  projectId,
  taskId,
  billable,
  [...tags]..sort(),
  type,
]);

String _taskName(List<TaskItem> tasks, String? taskId) {
  for (final task in tasks) {
    if (task.id == taskId) return task.name;
  }
  return '';
}

DateTime _weekStartFor(DateTime value, String? weekStart) {
  final day = startOfDay(value);
  final first = weekStart?.toLowerCase() == 'sunday'
      ? DateTime.sunday
      : DateTime.monday;
  return day.subtract(Duration(days: (day.weekday - first) % 7));
}

int _isoWeekNumber(DateTime date) {
  final thursday = date.add(Duration(days: 3 - ((date.weekday + 6) % 7)));
  final firstThursday = DateTime(thursday.year, 1, 4);
  final firstWeekStart = firstThursday.subtract(
    Duration(days: (firstThursday.weekday + 6) % 7),
  );
  return 1 + thursday.difference(firstWeekStart).inDays ~/ 7;
}
