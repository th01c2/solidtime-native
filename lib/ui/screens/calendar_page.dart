import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';
import 'time_entry_editor.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key, required this.store});

  final AppStore store;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _anchor = startOfDay(DateTime.now());
  bool _dayView = false;
  late final ScrollController _verticalController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _verticalController = ScrollController(
      initialScrollOffset: math.max(0, now.hour - 1) * _CalendarGrid.hourHeight,
    );
  }

  @override
  void dispose() {
    _verticalController.dispose();
    super.dispose();
  }

  List<DateTime> get _days {
    if (_dayView) return [_anchor];
    final monday = _weekStart(_anchor, widget.store.user?.weekStart);
    return [for (var i = 0; i < 7; i++) monday.add(Duration(days: i))];
  }

  void _move(int direction) {
    setState(() {
      _anchor = _anchor.add(
        Duration(days: _dayView ? direction : direction * 7),
      );
    });
  }

  void _today() {
    setState(() => _anchor = startOfDay(DateTime.now()));
  }

  Future<void> _createAt(DateTime day, double localY) async {
    final minutes =
        ((localY / _CalendarGrid.hourHeight) * 60 / 15).round() * 15;
    final startMinutes = minutes.clamp(0, 23 * 60 + 45);
    final start = day.add(Duration(minutes: startMinutes));
    final end = start.add(const Duration(hours: 1));
    await showTimeEntryEditor(
      context,
      widget.store,
      initialStart: start,
      initialEnd: end,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final days = _days;
    final first = days.first;
    final last = days.last;
    final monthLabel = first.month == last.month
        ? formatMonthYear(first)
        : '${_shortMonth(first)} – ${_shortMonth(last)} ${last.year}';
    final navigator = _CalendarNavigator(
      label: formatRangeLabel(first, last),
      onPrevious: () => _move(-1),
      onNext: () => _move(1),
      onToday: _today,
    );
    final settings = _CalendarSettingsMenu(
      dayView: _dayView,
      onSelected: (value) => setState(() => _dayView = value),
    );

    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            color: p.background,
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final title = Text(
                monthLabel,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              );
              if (constraints.maxWidth < 620) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    title,
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(child: navigator),
                        const SizedBox(width: 4),
                        settings,
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  title,
                  const Spacer(),
                  navigator,
                  const SizedBox(width: 4),
                  settings,
                ],
              );
            },
          ),
        ),
        _CalendarDayHeaders(days: days, entries: widget.store.timeEntries),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gridWidth = math.max(
                constraints.maxWidth,
                _CalendarGrid.gutter +
                    days.length * (_dayView ? 280 : 118).toDouble(),
              );
              return Scrollbar(
                controller: _verticalController,
                child: SingleChildScrollView(
                  controller: _verticalController,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: gridWidth,
                      height: _CalendarGrid.totalHeight,
                      child: _CalendarGrid(
                        days: days,
                        entries: widget.store.timeEntries,
                        store: widget.store,
                        onTapEmpty: _createAt,
                        onTapEntry: (entry) => showTimeEntryEditor(
                          context,
                          widget.store,
                          original: entry,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CalendarNavigator extends StatelessWidget {
  const _CalendarNavigator({
    required this.label,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: p.card,
        border: Border.all(color: p.inputBorder),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          SolidIconButton(
            tooltip: 'Previous',
            icon: Icons.chevron_left_rounded,
            size: 32,
            onPressed: onPrevious,
          ),
          Container(width: 1, height: 34, color: p.cardBorder),
          InkWell(
            onTap: onToday,
            child: SizedBox(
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Container(width: 1, height: 34, color: p.cardBorder),
          SolidIconButton(
            tooltip: 'Next',
            icon: Icons.chevron_right_rounded,
            size: 32,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _CalendarDayHeaders extends StatelessWidget {
  const _CalendarDayHeaders({required this.days, required this.entries});

  final List<DateTime> days;
  final List<TimeEntryModel> entries;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final today = startOfDay(DateTime.now());
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: p.background,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          SizedBox(width: _CalendarGrid.gutter),
          for (final day in days)
            Expanded(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: p.border)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      formatDayShort(day),
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: day == today
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dayDuration(day),
                      style: TextStyle(
                        color: p.textTertiary,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _dayDuration(DateTime day) {
    final key = dateKey(day);
    final seconds = entries
        .where((entry) {
          return !entry.isBreak &&
              !entry.isRunning &&
              dateKey(entry.start) == key;
        })
        .fold<int>(0, (sum, entry) => sum + entry.durationSeconds());
    return formatHumanDuration(seconds);
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.days,
    required this.entries,
    required this.store,
    required this.onTapEmpty,
    required this.onTapEntry,
  });

  static const double hourHeight = 48;
  static const double gutter = 52;
  static const double totalHeight = hourHeight * 24;

  final List<DateTime> days;
  final List<TimeEntryModel> entries;
  final AppStore store;
  final void Function(DateTime day, double y) onTapEmpty;
  final ValueChanged<TimeEntryModel> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Row(
      children: [
        SizedBox(
          width: gutter,
          child: Column(
            children: [
              for (var hour = 0; hour < 24; hour++)
                SizedBox(
                  height: hourHeight,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4, right: 8),
                      child: Text(
                        '${hour.toString().padLeft(2, '0')}:00',
                        style: TextStyle(
                          color: p.textTertiary,
                          fontSize: 10,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final day in days)
          Expanded(
            child: _CalendarDayColumn(
              day: day,
              entries: entries
                  .where((entry) => dateKey(entry.start) == dateKey(day))
                  .toList(growable: false),
              store: store,
              onTapEmpty: (y) => onTapEmpty(day, y),
              onTapEntry: onTapEntry,
            ),
          ),
      ],
    );
  }
}

class _CalendarDayColumn extends StatelessWidget {
  const _CalendarDayColumn({
    required this.day,
    required this.entries,
    required this.store,
    required this.onTapEmpty,
    required this.onTapEntry,
  });

  final DateTime day;
  final List<TimeEntryModel> entries;
  final AppStore store;
  final ValueChanged<double> onTapEmpty;
  final ValueChanged<TimeEntryModel> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final today = startOfDay(DateTime.now());
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) => onTapEmpty(details.localPosition.dy),
      child: Container(
        decoration: BoxDecoration(
          color: day == today
              ? p.accent.withValues(alpha: 0.015)
              : Colors.transparent,
          border: Border(left: BorderSide(color: p.border)),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var hour = 0; hour < 24; hour++)
              Positioned(
                top: hour * _CalendarGrid.hourHeight,
                left: 0,
                right: 0,
                child: Container(
                  height: 1,
                  color: hour == 0 ? Colors.transparent : p.border,
                ),
              ),
            if (day == today)
              Positioned(
                top: _nowOffset(),
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: p.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(child: Container(height: 1, color: p.danger)),
                    ],
                  ),
                ),
              ),
            for (final entry in entries)
              _CalendarEvent(
                entry: entry,
                store: store,
                onTap: () => onTapEntry(entry),
              ),
          ],
        ),
      ),
    );
  }

  double _nowOffset() {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    return minutes / 60 * _CalendarGrid.hourHeight;
  }
}

class _CalendarEvent extends StatelessWidget {
  const _CalendarEvent({
    required this.entry,
    required this.store,
    required this.onTap,
  });

  final TimeEntryModel entry;
  final AppStore store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final localStart = entry.start.toLocal();
    final localEnd = (entry.end ?? DateTime.now().toUtc()).toLocal();
    final day = DateTime(localStart.year, localStart.month, localStart.day);
    var startMinutes = localStart.hour * 60 + localStart.minute;
    var endMinutes = localEnd.difference(day).inMinutes;
    if (endMinutes <= startMinutes) endMinutes = startMinutes + 30;
    endMinutes = endMinutes.clamp(startMinutes + 15, 24 * 60);
    final top = startMinutes / 60 * _CalendarGrid.hourHeight;
    final height = math.max(
      28.0,
      (endMinutes - startMinutes) / 60 * _CalendarGrid.hourHeight,
    );
    final project = store.projectById(entry.projectId);
    final parsed = int.tryParse(
      (project?.color ?? '').replaceFirst('#', ''),
      radix: 16,
    );
    final color = parsed == null ? p.accent : Color(parsed | 0xFF000000);
    return Positioned(
      top: top,
      left: 4,
      right: 4,
      height: height,
      child: Material(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 3)),
              borderRadius: BorderRadius.circular(4),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.description.isEmpty
                      ? project?.name ?? 'Time entry'
                      : entry.description,
                  maxLines: height > 44 ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                  ),
                ),
                if (height > 36)
                  Text(
                    '${formatClock(localStart)} – ${formatClock(localEnd)}',
                    maxLines: 1,
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 9,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarSettingsMenu extends StatelessWidget {
  const _CalendarSettingsMenu({
    required this.dayView,
    required this.onSelected,
  });

  final bool dayView;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<bool>(
      tooltip: 'Calendar settings',
      offset: const Offset(0, 38),
      onSelected: onSelected,
      itemBuilder: (_) => [
        PopupMenuItem(
          value: false,
          height: 34,
          child: Row(
            children: [
              if (!dayView)
                Icon(Icons.check_rounded, size: 16, color: p.accent)
              else
                const SizedBox(width: 16),
              const SizedBox(width: 8),
              const Text('Week view'),
            ],
          ),
        ),
        PopupMenuItem(
          value: true,
          height: 34,
          child: Row(
            children: [
              if (dayView)
                Icon(Icons.check_rounded, size: 16, color: p.accent)
              else
                const SizedBox(width: 16),
              const SizedBox(width: 8),
              const Text('Day view'),
            ],
          ),
        ),
      ],
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          border: Border.all(color: p.cardBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(Icons.tune_rounded, size: 17, color: p.textSecondary),
      ),
    );
  }
}

DateTime _weekStart(DateTime value, String? weekStart) {
  final day = startOfDay(value);
  final start = weekStart?.toLowerCase() == 'sunday'
      ? DateTime.sunday
      : DateTime.monday;
  final difference = (day.weekday - start) % 7;
  return day.subtract(Duration(days: difference));
}

String _shortMonth(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return months[value.month - 1];
}
