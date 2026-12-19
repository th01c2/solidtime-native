import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';
import '../time_tracker.dart';
import 'time_entry_editor.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final viewport = MediaQuery.sizeOf(context).width;
    final large = viewport >= 640;
    final today = DateTime.now();
    final weekStart = startOfWeek(today);
    final weekEntries = _workEntries(
      store.timeEntries,
      start: weekStart,
      end: endOfDay(today),
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.border)),
            ),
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
          Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: p.border)),
            ),
            child: MainContainer(
              child: Padding(
                padding: EdgeInsets.only(
                  top: large ? 20 : 12,
                  bottom: large ? 24 : 16,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = viewport >= 1280
                        ? 4
                        : viewport >= 768
                        ? 2
                        : 1;
                    final gap = large ? 16.0 : 8.0;
                    final cards = <Widget>[
                      _RecentlyTrackedCard(store: store),
                      _LastSevenDaysCard(store: store),
                      _ActivityGraphCard(store: store),
                      _TeamActivityCard(store: store),
                    ];
                    if (columns == 1) {
                      return Column(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            cards[i],
                            if (i < cards.length - 1) SizedBox(height: gap),
                          ],
                        ],
                      );
                    }
                    final width =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final card in cards)
                          SizedBox(width: width, height: 300, child: card),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          MainContainer(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: _ThisWeekOverview(
                store: store,
                weekEntries: weekEntries,
                weekStart: weekStart,
                today: today,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SolidCardTitle(title: title, icon: icon),
        const SizedBox(height: 4),
        Expanded(
          child: SurfaceCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: child,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecentlyTrackedCard extends StatelessWidget {
  const _RecentlyTrackedCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final seen = <String>{};
    final entries = <TimeEntryModel>[];
    for (final entry in store.timeEntries) {
      if (entry.isRunning || entry.isBreak) continue;
      final key = [
        entry.description,
        entry.projectId ?? '',
        entry.billable ? '1' : '0',
        entry.tags.join(','),
      ].join('|');
      if (!seen.add(key)) continue;
      entries.add(entry);
      if (entries.length == 4) break;
    }

    return _DashboardCard(
      title: 'Recent Time Entries',
      icon: Icons.check_circle_rounded,
      child: entries.isEmpty
          ? EmptyState(
              icon: Icons.add_circle_outline_rounded,
              title: 'No recent time entries',
              message: 'Start tracking your time!',
            )
          : Column(
              children: [
                for (var i = 0; i < entries.length; i++)
                  Expanded(
                    child: _RecentEntryRow(
                      store: store,
                      entry: entries[i],
                      last: i == entries.length - 1,
                    ),
                  ),
              ],
            ),
    );
  }
}

class _RecentEntryRow extends StatelessWidget {
  const _RecentEntryRow({
    required this.store,
    required this.entry,
    required this.last,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final project = store.projectById(entry.projectId);
    final task = store.tasks
        .where((item) => item.id == entry.taskId)
        .toList(growable: false);
    return Container(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: InkWell(
              onTap: () => showTimeEntryEditor(context, store, original: entry),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.description.isEmpty
                          ? 'No description'
                          : entry.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: entry.description.isEmpty
                            ? p.textSecondary
                            : p.textPrimary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SolidProjectBadge(
                      name: project?.name ?? 'No Project',
                      color: project?.color,
                      taskName: task.isEmpty ? null : task.first.name,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SolidIconButton(
              tooltip: 'Continue',
              icon: Icons.play_arrow_rounded,
              color: p.textTertiary,
              onPressed: store.loading
                  ? null
                  : () async {
                      if (store.activeTimeEntry != null) {
                        await store.stopTimer();
                      }
                      await store.startTimer(
                        description: entry.description,
                        projectId: entry.projectId,
                        taskId: entry.taskId,
                        billable: entry.billable,
                        tagIds: entry.tags,
                      );
                    },
            ),
          ),
        ],
      ),
    );
  }
}

class _LastSevenDaysCard extends StatelessWidget {
  const _LastSevenDaysCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final today = startOfDay(DateTime.now());
    final days = [
      for (var i = 0; i < 7; i++) today.subtract(Duration(days: i)),
    ];
    return _DashboardCard(
      title: 'Last 7 Days',
      icon: Icons.calendar_today_rounded,
      child: Column(
        children: [
          for (var i = 0; i < days.length; i++)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: i == days.length - 1
                      ? null
                      : Border(bottom: BorderSide(color: p.border)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: _LastDayRow(store: store, day: days[i], today: today),
              ),
            ),
        ],
      ),
    );
  }
}

class _LastDayRow extends StatelessWidget {
  const _LastDayRow({
    required this.store,
    required this.day,
    required this.today,
  });

  final AppStore store;
  final DateTime day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final entries = _workEntries(
      store.timeEntries,
      start: day,
      end: endOfDay(day),
    );
    final total = entries.fold<int>(
      0,
      (sum, entry) => sum + entry.durationSeconds(),
    );
    final history = List<int>.filled(8, 0);
    for (final entry in entries) {
      final local = entry.start.toLocal();
      final end = (entry.end ?? day.add(const Duration(hours: 24))).toLocal();
      var cursor = local;
      while (cursor.isBefore(end) &&
          cursor.isBefore(day.add(const Duration(hours: 24)))) {
        final bucket = (cursor.hour ~/ 3).clamp(0, 7);
        final next = [
          day.add(Duration(hours: (bucket + 1) * 3)),
          end,
        ].reduce((a, b) => a.isBefore(b) ? a : b);
        history[bucket] += next.difference(cursor).inSeconds;
        cursor = next;
      }
    }
    final diff = today.difference(day).inDays;
    final dayLabel = diff == 0
        ? 'Today'
        : diff == 1
        ? 'Yesterday'
        : diff > 0 && diff <= 30
        ? '$diff days ago'
        : diff < 0 && diff >= -30
        ? 'In ${diff.abs()} day${diff.abs() == 1 ? '' : 's'}'
        : '${day.day.toString().padLeft(2, '0')}.${day.month.toString().padLeft(2, '0')}';
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            dayLabel,
            style: TextStyle(color: p.textPrimary, fontSize: 13),
          ),
        ),
        Expanded(child: _TinyDayBars(history: history)),
        SizedBox(
          width: 68,
          child: Text(
            formatHumanDuration(total),
            textAlign: TextAlign.right,
            style: TextStyle(
              color: p.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _TinyDayBars extends StatelessWidget {
  const _TinyDayBars({required this.history});

  final List<int> history;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final max = math.max(1, history.fold<int>(0, math.max));
    return SizedBox(
      height: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final value in history)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: FractionallySizedBox(
                  alignment: Alignment.bottomCenter,
                  heightFactor: math.max(0.12, value / max),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: value == 0 ? p.quaternary : p.chart,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(2),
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

class _ActivityGraphCard extends StatelessWidget {
  const _ActivityGraphCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final today = startOfDay(DateTime.now());
    final totals = <String, int>{};
    for (final entry in _workEntries(store.timeEntries)) {
      final key = dateKey(entry.start);
      totals[key] = (totals[key] ?? 0) + entry.durationSeconds();
    }
    return _DashboardCard(
      title: 'Activity Graph',
      icon: Icons.bolt_rounded,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
        child: _ActivityHeatmap(today: today, totals: totals),
      ),
    );
  }
}

class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.today, required this.totals});

  final DateTime today;
  final Map<String, int> totals;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final chartColor = dark ? const Color(0xFFBAE6FD) : const Color(0xFF38BDF8);
    final maximum = math.max(1, totals.values.fold<int>(0, math.max));
    const dayLabels = ['Mon', '', 'Wed', '', 'Fri', '', 'Sun'];

    return LayoutBuilder(
      builder: (context, constraints) {
        final weekCount = ((constraints.maxWidth - 80) / 25)
            .floor()
            .clamp(4, 12)
            .toInt();
        final firstDay = startOfWeek(today)
            .subtract(Duration(days: (weekCount - 1) * 7));
        final gridWidth = constraints.maxWidth - 30;
        final cell = math.min(gridWidth / weekCount, constraints.maxHeight / 7);
        final gap = math.min(5.0, cell * 0.22);
        final dot = math.max(6.0, cell - gap);
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: (dot + gap) * 7,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final label in dayLabels)
                      SizedBox(
                        height: dot,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            label,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: (dot + gap) * weekCount - gap,
                height: (dot + gap) * 7 - gap,
                child: Row(
                  children: [
                    for (var week = 0; week < weekCount; week++)
                      Padding(
                        padding: EdgeInsets.only(right: gap),
                        child: Column(
                          children: [
                            for (var weekday = 0; weekday < 7; weekday++)
                              Padding(
                                padding: EdgeInsets.only(bottom: gap),
                                child: _HeatCell(
                                  value:
                                      totals[dateKey(
                                        firstDay.add(
                                          Duration(days: week * 7 + weekday),
                                        ),
                                      )] ??
                                      0,
                                  maximum: maximum,
                                  size: dot,
                                  emptyColor: p.tertiary,
                                  chartColor: chartColor,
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
        );
      },
    );
  }
}

class _HeatCell extends StatelessWidget {
  const _HeatCell({
    required this.value,
    required this.maximum,
    required this.size,
    required this.emptyColor,
    required this.chartColor,
  });

  final int value;
  final int maximum;
  final double size;
  final Color emptyColor;
  final Color chartColor;

  @override
  Widget build(BuildContext context) {
    final fraction = value == 0 ? 0.0 : (value / maximum).clamp(0.0, 1.0);
    final color = value == 0
        ? emptyColor
        : Color.lerp(emptyColor, chartColor, 0.25 + fraction * 0.75)!;
    return Tooltip(
      message: value == 0 ? 'No tracked time' : formatHumanDuration(value),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(math.min(5, size * 0.25)),
          border: Border.all(color: SolidPalette.of(context).cardBorder),
        ),
      ),
    );
  }
}

class _TeamActivityCard extends StatelessWidget {
  const _TeamActivityCard({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final activity = store.timeEntries
        .where((entry) => !entry.isBreak)
        .take(4)
        .toList(growable: false);
    return _DashboardCard(
      title: 'Team Activity',
      icon: Icons.groups_rounded,
      child: Column(
        children: [
          if (activity.isEmpty)
            const Expanded(
              child: EmptyState(
                icon: Icons.groups_rounded,
                title: 'No team activity found',
              ),
            )
          else
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < activity.length; i++)
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          border: i == activity.length - 1
                              ? null
                              : Border(bottom: BorderSide(color: p.border)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _memberName(store, activity[i].userId),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    activity[i].description.isEmpty
                                        ? 'No description'
                                        : activity[i].description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.textSecondary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (activity[i].isRunning) ...[
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: p.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'working',
                                style: TextStyle(
                                  color: p.success,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  if (activity.length <= 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                      child: Column(
                        children: [
                          Text(
                            'Invite your co-workers',
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'You can invite your entire team.',
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SecondaryActionButton(
                            label: 'Go to Members',
                            compact: true,
                            onPressed: () =>
                                store.selectDestination(AppDestination.members),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _memberName(AppStore store, String userId) {
    for (final member in store.members) {
      if (member.userId == userId) {
        return member.name.isEmpty ? member.email : member.name;
      }
    }
    if (store.user?.id == userId) {
      return store.user?.name ?? 'You';
    }
    return 'Team member';
  }
}

class _ThisWeekOverview extends StatelessWidget {
  const _ThisWeekOverview({
    required this.store,
    required this.weekEntries,
    required this.weekStart,
    required this.today,
  });

  final AppStore store;
  final List<TimeEntryModel> weekEntries;
  final DateTime weekStart;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final summary = store.report(start: weekStart, end: endOfDay(today));
    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SolidCardTitle(
          title: 'This Week',
          icon: Icons.access_time_filled,
        ),
        const SizedBox(height: 18),
        _WeeklyBarChart(weekEntries: weekEntries, weekStart: weekStart),
        const SizedBox(height: 24),
        _ThisWeekTable(store: store, weekEntries: weekEntries),
      ],
    );
    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricCard(
          label: 'Spent Time',
          value: formatReportingDuration(summary.totalSeconds),
        ),
        const SizedBox(height: 24),
        MetricCard(
          label: 'Billable Time',
          value: formatReportingDuration(summary.billableSeconds),
        ),
        const SizedBox(height: 24),
        MetricCard(
          label: 'Billable Amount',
          value: formatOrganizationMoney(summary.costCents, store.organization),
        ),
        const SizedBox(height: 24),
        _ProjectsDonut(store: store, weekEntries: weekEntries),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (MediaQuery.sizeOf(context).width < 1024) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 24), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: left),
            const SizedBox(width: 24),
            Expanded(flex: 1, child: right),
          ],
        );
      },
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  const _WeeklyBarChart({required this.weekEntries, required this.weekStart});

  final List<TimeEntryModel> weekEntries;
  final DateTime weekStart;

  @override
  Widget build(BuildContext context) {
    final values = List<int>.filled(7, 0);
    for (final entry in weekEntries) {
      final index = startOfDay(entry.start).difference(weekStart).inDays;
      if (index >= 0 && index < 7) {
        values[index] += entry.durationSeconds();
      }
    }
    return SizedBox(
      height: 280,
      child: _BarChartSurface(
        values: values,
        labels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
      ),
    );
  }
}

class _BarChartSurface extends StatelessWidget {
  const _BarChartSurface({required this.values, required this.labels});

  final List<int> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 230,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _BarChartPainter(
                values: values.map((value) => value.toDouble()).toList(),
                color: p.chart,
                gridColor: p.cardBorder,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 14,
          child: Row(
            children: [
              for (final label in labels)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 14,
                      height: 1,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarChartPainter extends CustomPainter {
  const _BarChartPainter({
    required this.values,
    required this.color,
    required this.gridColor,
  });

  final List<double> values;
  final Color color;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final maximum = values.fold<double>(0, math.max);
    final axis = _niceDashboardAxis(maximum);
    for (var i = 0; i <= axis.intervals; i++) {
      final y = size.height - (size.height * i / axis.intervals);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (values.isEmpty) return;
    final slot = size.width / values.length;
    final barWidth = slot * 0.69;
    for (var i = 0; i < values.length; i++) {
      final height = values[i] / axis.maximum * size.height;
      if (height <= 0) continue;
      final rect = Rect.fromLTWH(
        slot * i + (slot - barWidth) / 2,
        size.height - height,
        barWidth,
        height,
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.7), color.withValues(alpha: 0.5)],
        ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(12),
          topRight: const Radius.circular(12),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.color != color ||
      oldDelegate.gridColor != gridColor;
}

({double maximum, int intervals}) _niceDashboardAxis(double value) {
  if (value <= 0) return (maximum: 1, intervals: 5);
  final rough = value / 5;
  final exponent = (math.log(rough) / math.ln10).floor();
  final magnitude = math.pow(10, exponent).toDouble();
  final fraction = rough / magnitude;
  final niceFraction = fraction < 1.5
      ? 1.0
      : fraction < 2.5
      ? 2.0
      : fraction < 4
      ? 3.0
      : fraction <= 7
      ? 5.0
      : 10.0;
  final interval = niceFraction * magnitude;
  final maximum = (value / interval).ceil() * interval;
  return (
    maximum: maximum,
    intervals: math.max(1, (maximum / interval).round()),
  );
}

int _dashboardWeekNumber(DateTime date) {
  final thursday = date.add(Duration(days: 3 - ((date.weekday + 6) % 7)));
  final firstThursday = DateTime(thursday.year, 1, 4);
  final firstWeekStart = firstThursday.subtract(
    Duration(days: (firstThursday.weekday + 6) % 7),
  );
  return 1 + thursday.difference(firstWeekStart).inDays ~/ 7;
}

class _ThisWeekTable extends StatefulWidget {
  const _ThisWeekTable({required this.store, required this.weekEntries});

  final AppStore store;
  final List<TimeEntryModel> weekEntries;

  @override
  State<_ThisWeekTable> createState() => _ThisWeekTableState();
}

class _ThisWeekTableState extends State<_ThisWeekTable> {
  String _group = 'project';
  String _subGroup = 'task';
  final Set<String> _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final grouped = <String, _ProjectTotal>{};
    final subGrouped = <String, Map<String, _ProjectTotal>>{};
    for (final entry in widget.weekEntries) {
      final outer = _dashboardGroupValue(widget.store, entry, _group);
      final inner = _dashboardGroupValue(widget.store, entry, _subGroup);
      final outerItem = grouped.putIfAbsent(
        outer.key,
        () => _ProjectTotal(
          key: outer.key,
          name: outer.label,
          color: outer.color,
        ),
      );
      outerItem.add(entry.durationSeconds(), widget.store.costForEntry(entry));
      final innerItem = subGrouped
          .putIfAbsent(outer.key, () => <String, _ProjectTotal>{})
          .putIfAbsent(
            inner.key,
            () => _ProjectTotal(
              key: inner.key,
              name: inner.label,
              color: inner.color,
            ),
          );
      innerItem.add(entry.durationSeconds(), widget.store.costForEntry(entry));
    }
    for (final item in grouped.values) {
      item.children.addAll(subGrouped[item.key]?.values ?? const []);
      item.children.sort((a, b) => b.seconds.compareTo(a.seconds));
    }
    final rows = grouped.values.toList(growable: false)
      ..sort((a, b) => b.seconds.compareTo(a.seconds));
    final totalSeconds = rows.fold<int>(0, (sum, item) => sum + item.seconds);
    final totalCost = rows.fold<int>(0, (sum, item) => sum + item.cost);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Row(
              children: [
                Text(
                  'Group by',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 10),
                _DashboardGroupPicker(
                  value: _group,
                  onChanged: (value) => setState(() {
                    _group = value;
                    if (_subGroup == value) {
                      _subGroup = value == 'task' ? 'project' : 'task';
                    }
                    _expanded.clear();
                  }),
                ),
                const SizedBox(width: 8),
                Text(
                  'and',
                  style: TextStyle(color: p.textPrimary, fontSize: 13),
                ),
                const SizedBox(width: 8),
                _DashboardGroupPicker(
                  value: _subGroup,
                  exclude: _group,
                  onChanged: (value) => setState(() {
                    if (value != _group) _subGroup = value;
                  }),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.cardBorder),
          _ReportTableRow(
            height: 28,
            left: 'Name',
            duration: 'Duration',
            cost: 'Cost',
            header: true,
          ),
          if (rows.isEmpty)
            EmptyState(
              icon: Icons.bar_chart_rounded,
              title: 'No time entries found',
              message: 'Try to track some time entries this week',
            )
          else
            for (final row in rows) ...[
              _ReportTableRow(
                height: 50,
                left: row.name,
                duration: formatReportingDuration(row.seconds),
                cost: row.cost == 0
                    ? '--'
                    : formatOrganizationMoney(
                        row.cost,
                        widget.store.organization,
                      ),
                childCount: row.children.length,
                onExpand: row.children.isEmpty
                    ? null
                    : () {
                        setState(() {
                          if (!_expanded.add(row.key)) {
                            _expanded.remove(row.key);
                          }
                        });
                      },
              ),
              if (_expanded.contains(row.key) && row.children.isNotEmpty)
                ColoredBox(
                  color: p.tertiary,
                  child: Column(
                    children: [
                      for (final child in row.children)
                        _ReportTableRow(
                          height: 44,
                          left: child.name,
                          duration: formatReportingDuration(child.seconds),
                          cost: child.cost == 0
                              ? '--'
                              : formatOrganizationMoney(
                                  child.cost,
                                  widget.store.organization,
                                ),
                          indent: true,
                        ),
                    ],
                  ),
                ),
            ],
          if (rows.isNotEmpty)
            _ReportTableRow(
              height: 50,
              left: 'Total',
              duration: formatReportingDuration(totalSeconds),
              cost: totalCost == 0
                  ? '--'
                  : formatOrganizationMoney(
                      totalCost,
                      widget.store.organization,
                    ),
              total: true,
            ),
        ],
      ),
    );
  }
}

class _ProjectTotal {
  _ProjectTotal({
    required this.key,
    required this.name,
    this.color,
    List<_ProjectTotal>? children,
  }) : children = children ?? <_ProjectTotal>[];

  final String key;
  final String name;
  final String? color;
  final List<_ProjectTotal> children;
  int seconds = 0;
  int cost = 0;

  void add(int addSeconds, int addCost) {
    seconds += addSeconds;
    cost += addCost;
  }
}

({String key, String label, String? color}) _dashboardGroupValue(
  AppStore store,
  TimeEntryModel entry,
  String group,
) {
  final project = store.projectById(entry.projectId);
  switch (group) {
    case 'task':
      final matches = store.tasks
          .where((task) => task.id == entry.taskId)
          .toList(growable: false);
      return (
        key: entry.taskId ?? '__none__',
        label: matches.isEmpty ? 'No Task' : matches.first.name,
        color: null,
      );
    case 'client':
      final client = store.clientById(project?.clientId);
      return (
        key: client?.id ?? '__none__',
        label: client?.name ?? 'No Client',
        color: null,
      );
    case 'user':
      final matches = store.members
          .where((member) => member.userId == entry.userId)
          .toList(growable: false);
      return (
        key: entry.userId,
        label: matches.isEmpty
            ? store.user?.name ?? 'No User'
            : matches.first.name,
        color: null,
      );
    case 'billable':
      return (
        key: entry.billable ? '1' : '0',
        label: entry.billable ? 'Billable' : 'Non-Billable',
        color: null,
      );
    case 'description':
      return (
        key: entry.description.isEmpty ? '__none__' : entry.description,
        label: entry.description.isEmpty ? 'No Description' : entry.description,
        color: null,
      );
    case 'tag':
      final tagId = entry.tags.isEmpty ? null : entry.tags.first;
      final matches = store.tags
          .where((tag) => tag.id == tagId)
          .toList(growable: false);
      return (
        key: tagId ?? '__none__',
        label: matches.isEmpty ? 'No Tag' : matches.first.name,
        color: null,
      );
    case 'type':
      return (
        key: entry.type,
        label: entry.isBreak ? 'Break' : 'Work time',
        color: null,
      );
    case 'day':
      final day = startOfDay(entry.start);
      return (
        key: dateKey(day),
        label: formatOrganizationDate(day, store.organization?.dateFormat),
        color: null,
      );
    case 'week':
      final week = startOfWeek(entry.start);
      return (
        key: dateKey(week),
        label: 'Week ${_dashboardWeekNumber(week)}',
        color: null,
      );
    case 'month':
      final local = entry.start.toLocal();
      final month = DateTime(local.year, local.month);
      return (
        key: '${month.year}-${month.month.toString().padLeft(2, '0')}',
        label: formatMonthYear(month),
        color: null,
      );
    case 'project':
    default:
      return (
        key: project?.id ?? '__none__',
        label: project?.name ?? 'No Project',
        color: project?.color,
      );
  }
}

class _DashboardGroupPicker extends StatelessWidget {
  const _DashboardGroupPicker({
    required this.value,
    required this.onChanged,
    this.exclude,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? exclude;

  @override
  Widget build(BuildContext context) {
    const options = [
      ('user', Icons.groups_rounded, 'Members'),
      ('project', Icons.folder_rounded, 'Projects'),
      ('task', Icons.check_circle_outline_rounded, 'Tasks'),
      ('client', Icons.account_circle_rounded, 'Clients'),
      ('billable', Icons.verified_outlined, 'Billable'),
      ('type', Icons.coffee_rounded, 'Type'),
      ('description', Icons.notes_rounded, 'Description'),
      ('tag', Icons.sell_rounded, 'Tags'),
      ('day', Icons.calendar_today_rounded, 'Date'),
      ('week', Icons.date_range_rounded, 'Week'),
    ];
    return PopupMenuButton<String>(
      tooltip: 'Group by',
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in options)
          if (option.$1 != exclude)
            PopupMenuItem(value: option.$1, height: 34, child: Text(option.$3)),
      ],
      child: SolidPill(
        label: options.firstWhere((option) => option.$1 == value).$3,
        icon: options.firstWhere((option) => option.$1 == value).$2,
      ),
    );
  }
}

class _ReportTableRow extends StatelessWidget {
  const _ReportTableRow({
    required this.height,
    required this.left,
    required this.duration,
    required this.cost,
    this.childCount,
    this.onExpand,
    this.indent = false,
    this.header = false,
    this.total = false,
  });

  final double height;
  final String left;
  final String duration;
  final String cost;
  final int? childCount;
  final VoidCallback? onExpand;
  final bool indent;
  final bool header;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final colorText = header || total ? p.textTertiary : p.textPrimary;
    final weight = header || total ? FontWeight.w500 : FontWeight.w400;
    return Container(
      height: height,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.borderTertiary)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: indent ? 64 : 24),
              child: Row(
                children: [
                  if (childCount != null && onExpand != null) ...[
                    Material(
                      color: p.secondary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                        side: BorderSide(color: p.cardBorder),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: onExpand,
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: Center(
                            child: Text(
                              '$childCount',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Flexible(
                    child: Text(
                      left,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colorText,
                        fontSize: 13,
                        fontWeight: header ? FontWeight.w400 : weight,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: indent ? 150 : 100,
            child: Text(
              duration,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: colorText,
                fontSize: 13,
                fontWeight: weight,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          SizedBox(
            width: 150,
            child: Padding(
              padding: const EdgeInsets.only(right: 24),
              child: Text(
                cost,
                textAlign: TextAlign.right,
                style: TextStyle(
                  color: colorText,
                  fontSize: 13,
                  fontWeight: weight,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectsDonut extends StatelessWidget {
  const _ProjectsDonut({required this.store, required this.weekEntries});

  final AppStore store;
  final List<TimeEntryModel> weekEntries;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final grouped = <String, _ProjectTotal>{};
    for (final entry in weekEntries) {
      final project = store.projectById(entry.projectId);
      grouped
          .putIfAbsent(
            project?.id ?? '__none__',
            () => _ProjectTotal(
              key: project?.id ?? '__none__',
              name: project?.name ?? 'No Project',
              color: project?.color ?? '#CCCCCC',
            ),
          )
          .seconds += entry
          .durationSeconds();
    }
    final rows = grouped.values.toList(growable: false)
      ..sort((a, b) => b.seconds.compareTo(a.seconds));
    final slices = [
      for (var i = 0; i < rows.length; i++)
        _DonutSlice(
          value: rows[i].seconds.toDouble(),
          color: _parseColor(rows[i].color) ?? _fallbackColor(i, p),
          name: rows[i].name,
        ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 300).toDouble();
        return Center(
          child: SizedBox(
            width: width,
            height: 420,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _DonutPainter(values: slices)),
                  ),
                ),
                Positioned(
                  top: 255,
                  left: 0,
                  right: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < slices.length; i++) ...[
                        if (i > 0) const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              width: 25,
                              height: 14,
                              decoration: BoxDecoration(
                                color: slices[i].color.withValues(
                                  alpha: 0.7333,
                                ),
                                borderRadius: BorderRadius.circular(3.5),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                slices[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.left,
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 12,
                                  height: 14 / 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DonutSlice {
  const _DonutSlice({
    required this.value,
    required this.color,
    required this.name,
  });

  final double value;
  final Color color;
  final String name;
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.values});

  final List<_DonutSlice> values;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, item) => sum + item.value);
    if (total <= 0) return;
    final minimum = math.min(size.width, size.height);
    final outerRadius = minimum * 0.30;
    final innerRadius = minimum * 0.15;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height * 0.275),
      radius: (outerRadius + innerRadius) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerRadius - innerRadius
      ..strokeCap = StrokeCap.butt;
    var start = -math.pi / 2;
    for (final slice in values) {
      final sweep = math.pi * 2 * (slice.value / total);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        paint..color = slice.color.withValues(alpha: 0.7333),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.values != values;
}

List<TimeEntryModel> _workEntries(
  List<TimeEntryModel> entries, {
  DateTime? start,
  DateTime? end,
}) {
  return entries
      .where((entry) {
        if (entry.isBreak || entry.isRunning) return false;
        final local = entry.start.toLocal();
        if (start != null && local.isBefore(start)) return false;
        if (end != null && local.isAfter(end)) return false;
        return true;
      })
      .toList(growable: false);
}

Color? _parseColor(String? value) {
  if (value == null) return null;
  final parsed = int.tryParse(value.replaceFirst('#', ''), radix: 16);
  return parsed == null ? null : Color(parsed | 0xFF000000);
}

Color _fallbackColor(int index, SolidPalette p) {
  const colors = [
    Color(0xFF38BDF8),
    Color(0xFF34D399),
    Color(0xFFFBBF24),
    Color(0xFFFB7185),
    Color(0xFFA78BFA),
    Color(0xFFFB923C),
  ];
  return index < colors.length ? colors[index] : p.accent;
}
