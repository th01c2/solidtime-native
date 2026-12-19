import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../domain/reporting.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';
import '../time_entry_row.dart';
import 'time_entry_editor.dart';

enum ReportingTab { overview, detailed, shared }

class ReportingPage extends StatefulWidget {
  const ReportingPage({
    super.key,
    required this.store,
    required this.initialTab,
  });

  final AppStore store;
  final ReportingTab initialTab;

  @override
  State<ReportingPage> createState() => _ReportingPageState();
}

class _ReportingPageState extends State<ReportingPage> {
  late ReportingTab _tab = widget.initialTab;
  late DateTime _start = startOfDay(
    DateTime.now().subtract(const Duration(days: 13)),
  );
  late DateTime _end = endOfDay(DateTime.now());
  String? _memberId;
  String? _clientId;
  String? _projectId;
  String? _taskId;
  String? _tagId;
  bool? _billable;
  bool _roundingEnabled = false;
  String _roundingType = 'nearest';
  int _roundingMinutes = 15;
  String _group = 'project';
  String _subGroup = 'task';
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    if (_tab == ReportingTab.shared) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.store.loadReports();
      });
    }
  }

  @override
  void didUpdateWidget(covariant ReportingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
      if (_tab == ReportingTab.shared) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.store.loadReports();
        });
      }
    }
  }

  void _selectTab(ReportingTab value) {
    _tab = value;
    final destination = switch (value) {
      ReportingTab.overview => AppDestination.reporting,
      ReportingTab.detailed => AppDestination.reportingDetailed,
      ReportingTab.shared => AppDestination.reportingShared,
    };
    widget.store.selectDestination(destination);
    if (value == ReportingTab.shared) {
      widget.store.loadReports();
    }
  }

  List<TimeEntryModel> get _filteredEntries {
    return widget.store.timeEntries
        .where((entry) {
          if (entry.isRunning || entry.isBreak) return false;
          final local = entry.start.toLocal();
          if (local.isBefore(_start) || local.isAfter(_end)) return false;
          if (_projectId != null && entry.projectId != _projectId) return false;
          if (_taskId != null && entry.taskId != _taskId) return false;
          if (_tagId != null && !entry.tags.contains(_tagId)) return false;
          if (_memberId != null) {
            final member = widget.store.members
                .where((item) => item.id == _memberId)
                .toList(growable: false);
            if (member.isNotEmpty && entry.userId != member.first.userId) {
              return false;
            }
          }
          if (_clientId != null) {
            final project = widget.store.projectById(entry.projectId);
            if (project?.clientId != _clientId) return false;
          }
          if (_billable != null && entry.billable != _billable) return false;
          return true;
        })
        .toList(growable: false)
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  int _reportDuration(TimeEntryModel entry) {
    final seconds = entry.durationSeconds();
    if (!_roundingEnabled || _roundingMinutes < 1) return seconds;
    final unit = _roundingMinutes * 60;
    return switch (_roundingType) {
      'up' => ((seconds + unit - 1) ~/ unit) * unit,
      'down' => (seconds ~/ unit) * unit,
      _ => ((seconds + unit ~/ 2) ~/ unit) * unit,
    };
  }

  int _reportCost(TimeEntryModel entry) {
    final rate = widget.store.rateForEntry(entry);
    if (rate == 0) return 0;
    return (_reportDuration(entry) * rate / 3600).round();
  }

  Future<void> _export(String format) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      if (format == 'csv') {
        await widget.store.exportDetailedCsv(
          start: _start,
          end: _end,
          clientId: _clientId,
          projectId: _projectId,
          memberId: _memberId,
          taskId: _taskId,
          tagId: _tagId,
          billable: _billable,
          roundingType: _roundingEnabled ? _roundingType : null,
          roundingMinutes: _roundingEnabled ? _roundingMinutes : null,
        );
      } else {
        await widget.store.exportAggregatedReport(
          format: format,
          group: _group,
          subGroup: _subGroup,
          start: _start,
          end: _end,
          clientId: _clientId,
          projectId: _projectId,
          memberId: _memberId,
          taskId: _taskId,
          tagId: _tagId,
          billable: _billable,
          roundingType: _roundingEnabled ? _roundingType : null,
          roundingMinutes: _roundingEnabled ? _roundingMinutes : null,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _saveReport() async {
    final draft = await _showSaveReportDialog(context);
    if (draft == null) return;
    final report = await widget.store.createReport(
      name: draft.name,
      description: draft.description,
      isPublic: draft.isPublic,
      start: _start,
      end: _end,
      group: _group,
      subGroup: _subGroup,
      clientId: _clientId,
      projectId: _projectId,
      memberId: _memberId,
      taskId: _taskId,
      tagId: _tagId,
      billable: _billable,
      roundingType: _roundingEnabled ? _roundingType : null,
      roundingMinutes: _roundingEnabled ? _roundingMinutes : null,
    );
    if (report != null && mounted) {
      _selectTab(ReportingTab.shared);
    }
  }

  void _shiftRange(int direction) {
    final startDay = startOfDay(_start);
    final endDay = startOfDay(_end);
    final weekStart = startOfWeek(startDay);
    if (weekStart == startDay &&
        weekStart.add(const Duration(days: 6)) == endDay) {
      final shiftedWeek = weekStart.add(Duration(days: direction * 7));
      setState(() {
        _start = shiftedWeek;
        _end = endOfDay(shiftedWeek.add(const Duration(days: 6)));
      });
      return;
    }
    final monthStart = DateTime(startDay.year, startDay.month);
    final monthEnd = DateTime(startDay.year, startDay.month + 1, 0);
    if (monthStart == startDay && monthEnd == endDay) {
      final shifted = DateTime(startDay.year, startDay.month + direction);
      setState(() {
        _start = shifted;
        _end = endOfDay(DateTime(shifted.year, shifted.month + 1, 0));
      });
      return;
    }
    final days = _end.difference(_start).inDays + 1;
    setState(() {
      _start = _start.add(Duration(days: direction * days));
      _end = _end.add(Duration(days: direction * days));
    });
  }

  void _applyPreset(String value) {
    final now = DateTime.now();
    final today = startOfDay(now);
    final endToday = endOfDay(now);
    final bounds = switch (value) {
      'today' => (today, endToday),
      'thisWeek' => (
        startOfWeek(now),
        endOfDay(startOfWeek(now).add(const Duration(days: 6))),
      ),
      'lastWeek' => (
        startOfWeek(now).subtract(const Duration(days: 7)),
        endOfDay(startOfWeek(now).subtract(const Duration(days: 1))),
      ),
      'last14' => (today.subtract(const Duration(days: 13)), endToday),
      'thisMonth' => (
        DateTime(now.year, now.month, 1),
        endOfDay(DateTime(now.year, now.month + 1, 0)),
      ),
      'lastMonth' => (
        DateTime(now.year, now.month - 1, 1),
        endOfDay(DateTime(now.year, now.month, 0)),
      ),
      'last30' => (today.subtract(const Duration(days: 29)), endToday),
      'last90' => (today.subtract(const Duration(days: 89)), endToday),
      'last12Months' => (
        startOfDay(DateTime(now.year, now.month - 12, now.day)),
        endToday,
      ),
      'thisYear' => (DateTime(now.year), endOfDay(DateTime(now.year, 12, 31))),
      'lastYear' => (
        DateTime(now.year - 1),
        endOfDay(DateTime(now.year - 1, 12, 31)),
      ),
      _ => (_start, _end),
    };
    setState(() {
      _start = bounds.$1;
      _end = bounds.$2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final entries = _filteredEntries;
    final organization = widget.store.organization;
    final fullTopBar = MediaQuery.sizeOf(context).width >= 640;
    final summary = organization == null
        ? const ReportSummary(
            totalSeconds: 0,
            billableSeconds: 0,
            costCents: 0,
            byClient: <ReportGroup>[],
            byDay: <ReportGroup>[],
          )
        : ReportCalculator.calculate(
            entries: entries,
            projects: widget.store.projects,
            clients: widget.store.clients,
            organization: organization,
            start: _start,
            end: _end,
            durationForEntry: _reportDuration,
          );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SolidPageTopBar(
            verticalPadding: 0,
            child: SizedBox(
              height: fullTopBar ? 64 : 56,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 640;
                  return Row(
                    children: [
                      PageTitle(
                        icon: Icons.bar_chart_rounded,
                        title: 'Reporting',
                      ),
                      if (wide) ...[
                        const SizedBox(width: 24),
                        SolidTabBar(
                          children: [
                            SolidTabItem(
                              label: 'Overview',
                              active: _tab == ReportingTab.overview,
                              onTap: () => _selectTab(ReportingTab.overview),
                            ),
                            SolidTabItem(
                              label: 'Detailed',
                              active: _tab == ReportingTab.detailed,
                              onTap: () => _selectTab(ReportingTab.detailed),
                            ),
                            SolidTabItem(
                              label: 'Shared',
                              active: _tab == ReportingTab.shared,
                              onTap: () => _selectTab(ReportingTab.shared),
                            ),
                          ],
                        ),
                      ],
                      const Spacer(),
                      if (wide && _tab != ReportingTab.shared) ...[
                        _ExportButton(loading: _exporting, onExport: _export),
                        const SizedBox(width: 8),
                        SecondaryActionButton(
                          label: 'Save Report',
                          icon: Icons.bookmark_add_outlined,
                          onPressed: widget.store.reportsLoading
                              ? null
                              : _saveReport,
                        ),
                      ],
                      if (!wide && _tab != ReportingTab.shared)
                        _MobileReportActions(
                          loading: _exporting,
                          onExport: _export,
                          onSave: widget.store.reportsLoading
                              ? null
                              : _saveReport,
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          if (MediaQuery.sizeOf(context).width < 720)
            Container(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.border)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: SolidTabBar(
                children: [
                  SolidTabItem(
                    label: 'Overview',
                    active: _tab == ReportingTab.overview,
                    onTap: () => _selectTab(ReportingTab.overview),
                  ),
                  SolidTabItem(
                    label: 'Detailed',
                    active: _tab == ReportingTab.detailed,
                    onTap: () => _selectTab(ReportingTab.detailed),
                  ),
                  SolidTabItem(
                    label: 'Shared',
                    active: _tab == ReportingTab.shared,
                    onTap: () => _selectTab(ReportingTab.shared),
                  ),
                ],
              ),
            ),
          if (_tab != ReportingTab.shared)
            _ReportingFilterBar(
              store: widget.store,
              start: _start,
              end: _end,
              memberId: _memberId,
              clientId: _clientId,
              projectId: _projectId,
              taskId: _taskId,
              tagId: _tagId,
              billable: _billable,
              roundingEnabled: _roundingEnabled,
              roundingType: _roundingType,
              roundingMinutes: _roundingMinutes,
              onMemberChanged: (value) => setState(() => _memberId = value),
              onClientChanged: (value) => setState(() => _clientId = value),
              onProjectChanged: (value) => setState(() => _projectId = value),
              onTaskChanged: (value) => setState(() => _taskId = value),
              onTagChanged: (value) => setState(() => _tagId = value),
              onBillableChanged: (value) => setState(() => _billable = value),
              onRangeChanged: (start, end) => setState(() {
                _start = startOfDay(start);
                _end = endOfDay(end);
              }),
              onRoundingChanged: (enabled, type, minutes) => setState(() {
                _roundingEnabled = enabled;
                _roundingType = type;
                _roundingMinutes = minutes;
              }),
              onPrevious: () => _shiftRange(-1),
              onNext: () => _shiftRange(1),
              onPreset: _applyPreset,
            ),
          if (_tab == ReportingTab.overview)
            _ReportingOverview(
              store: widget.store,
              entries: entries,
              summary: summary,
              start: _start,
              end: _end,
              durationForEntry: _reportDuration,
              costForEntry: _reportCost,
              group: _group,
              subGroup: _subGroup,
              onGroupChanged: (value) => setState(() {
                _group = value;
                if (_subGroup == value) {
                  _subGroup = value == 'task' ? 'project' : 'task';
                }
              }),
              onSubGroupChanged: (value) => setState(() {
                if (value != _group) _subGroup = value;
              }),
            )
          else if (_tab == ReportingTab.detailed)
            _DetailedReport(
              store: widget.store,
              entries: entries,
              durationForEntry: _reportDuration,
            )
          else
            _SharedReports(store: widget.store),
        ],
      ),
    );
  }
}

class _ExportButton extends StatelessWidget {
  const _ExportButton({required this.loading, required this.onExport});

  final bool loading;
  final ValueChanged<String> onExport;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Export',
      offset: const Offset(0, 38),
      onSelected: onExport,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'pdf',
          height: 36,
          child: Text('Export as PDF'),
        ),
        const PopupMenuItem(
          value: 'xlsx',
          height: 36,
          child: Text('Export as Excel'),
        ),
        const PopupMenuItem(
          value: 'csv',
          height: 36,
          child: Text('Export as CSV'),
        ),
        const PopupMenuItem(
          value: 'ods',
          height: 36,
          child: Text('Export as ODS'),
        ),
      ],
      child: IgnorePointer(
        child: SecondaryActionButton(
          label: loading ? 'Exporting…' : 'Export',
          icon: Icons.download_rounded,
          loading: loading,
          onPressed: () {},
        ),
      ),
    );
  }
}

class _MobileReportActions extends StatelessWidget {
  const _MobileReportActions({
    required this.loading,
    required this.onExport,
    required this.onSave,
  });

  final bool loading;
  final ValueChanged<String> onExport;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: 'More options',
      offset: const Offset(0, 38),
      onSelected: (value) {
        if (value == 'save') {
          onSave?.call();
        } else if (!loading) {
          onExport(value);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'pdf',
          height: 36,
          child: Text('Export as PDF'),
        ),
        const PopupMenuItem(
          value: 'xlsx',
          height: 36,
          child: Text('Export as Excel'),
        ),
        const PopupMenuItem(
          value: 'csv',
          height: 36,
          child: Text('Export as CSV'),
        ),
        const PopupMenuItem(
          value: 'ods',
          height: 36,
          child: Text('Export as ODS'),
        ),
        PopupMenuItem(
          value: 'save',
          height: 36,
          enabled: onSave != null,
          child: const Text('Save Report'),
        ),
      ],
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          border: Border.all(color: p.inputBorder),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.more_vert_rounded, size: 18, color: p.textSecondary),
      ),
    );
  }
}

class _ReportingFilterBar extends StatelessWidget {
  const _ReportingFilterBar({
    required this.store,
    required this.start,
    required this.end,
    required this.memberId,
    required this.clientId,
    required this.projectId,
    required this.taskId,
    required this.tagId,
    required this.billable,
    required this.roundingEnabled,
    required this.roundingType,
    required this.roundingMinutes,
    required this.onMemberChanged,
    required this.onClientChanged,
    required this.onProjectChanged,
    required this.onTaskChanged,
    required this.onTagChanged,
    required this.onBillableChanged,
    required this.onRangeChanged,
    required this.onRoundingChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onPreset,
  });

  final AppStore store;
  final DateTime start;
  final DateTime end;
  final String? memberId;
  final String? clientId;
  final String? projectId;
  final String? taskId;
  final String? tagId;
  final bool? billable;
  final bool roundingEnabled;
  final String roundingType;
  final int roundingMinutes;
  final ValueChanged<String?> onMemberChanged;
  final ValueChanged<String?> onClientChanged;
  final ValueChanged<String?> onProjectChanged;
  final ValueChanged<String?> onTaskChanged;
  final ValueChanged<String?> onTagChanged;
  final ValueChanged<bool?> onBillableChanged;
  final void Function(DateTime start, DateTime end) onRangeChanged;
  final void Function(bool enabled, String type, int minutes) onRoundingChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<String> onPreset;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final memberMatches = store.members
        .where((item) => item.id == memberId)
        .toList(growable: false);
    final member = memberMatches.isEmpty ? null : memberMatches.first;
    final client = store.clientById(clientId);
    final project = store.projectById(projectId);
    final taskMatches = store.tasks
        .where((item) => item.id == taskId)
        .toList(growable: false);
    final task = taskMatches.isEmpty ? null : taskMatches.first;
    final tagMatches = store.tags
        .where((item) => item.id == tagId)
        .toList(growable: false);
    final tag = tagMatches.isEmpty ? null : tagMatches.first;
    final filters = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Filters',
          style: TextStyle(
            color: p.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        PopupMenuButton<String?>(
          tooltip: 'Members',
          onSelected: (value) =>
              onMemberChanged(value == '__all__' ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem<String?>(
              value: '__all__',
              height: 34,
              child: Text('All Members'),
            ),
            for (final item in store.members)
              PopupMenuItem<String?>(
                value: item.id,
                height: 34,
                child: Text(item.name.isEmpty ? item.email : item.name),
              ),
          ],
          child: SolidPill(
            label: member == null
                ? 'Members'
                : member.name.isEmpty
                ? member.email
                : member.name,
            icon: Icons.groups_rounded,
            active: member != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        PopupMenuButton<String?>(
          tooltip: 'Projects',
          onSelected: (value) =>
              onProjectChanged(value == '__all__' ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem<String?>(
              value: '__all__',
              height: 34,
              child: Text('All Projects'),
            ),
            for (final item in store.projects)
              PopupMenuItem<String?>(
                value: item.id,
                height: 34,
                child: Row(
                  children: [
                    ProjectDot(color: item.color, size: 9),
                    const SizedBox(width: 8),
                    Text(item.name),
                  ],
                ),
              ),
          ],
          child: SolidPill(
            label: project?.name ?? 'Projects',
            icon: Icons.folder_rounded,
            active: project != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        PopupMenuButton<String?>(
          tooltip: 'Tasks',
          onSelected: (value) =>
              onTaskChanged(value == '__all__' ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem<String?>(
              value: '__all__',
              height: 34,
              child: Text('All Tasks'),
            ),
            for (final item in store.tasks)
              PopupMenuItem<String?>(
                value: item.id,
                height: 34,
                child: Text(item.name),
              ),
          ],
          child: SolidPill(
            label: task?.name ?? 'Tasks',
            icon: Icons.check_circle_outline_rounded,
            active: task != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        PopupMenuButton<String?>(
          tooltip: 'Clients',
          onSelected: (value) =>
              onClientChanged(value == '__all__' ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem<String?>(
              value: '__all__',
              height: 34,
              child: Text('All Clients'),
            ),
            for (final item in store.clients)
              PopupMenuItem<String?>(
                value: item.id,
                height: 34,
                child: Text(item.name),
              ),
          ],
          child: SolidPill(
            label: client?.name ?? 'Clients',
            icon: Icons.business_rounded,
            active: client != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        PopupMenuButton<String?>(
          tooltip: 'Tags',
          onSelected: (value) =>
              onTagChanged(value == '__all__' ? null : value),
          itemBuilder: (_) => [
            const PopupMenuItem<String?>(
              value: '__all__',
              height: 34,
              child: Text('All Tags'),
            ),
            for (final item in store.tags)
              PopupMenuItem<String?>(
                value: item.id,
                height: 34,
                child: Text(item.name),
              ),
          ],
          child: SolidPill(
            label: tag?.name ?? 'Tags',
            icon: Icons.sell_rounded,
            active: tag != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Billable',
          onSelected: (value) {
            onBillableChanged(
              value == 'true'
                  ? true
                  : value == 'false'
                  ? false
                  : null,
            );
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'all', height: 34, child: Text('Both')),
            PopupMenuItem(value: 'true', height: 34, child: Text('Billable')),
            PopupMenuItem(
              value: 'false',
              height: 34,
              child: Text('Non Billable'),
            ),
          ],
          child: SolidPill(
            label: billable == null
                ? 'Billable'
                : billable!
                ? 'Billable'
                : 'Non Billable',
            icon: billable == true
                ? Icons.verified_rounded
                : Icons.verified_outlined,
            active: billable != null,
            trailing: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textTertiary,
            ),
          ),
        ),
        _RoundingPicker(
          enabled: roundingEnabled,
          type: roundingType,
          minutes: roundingMinutes,
          onChanged: onRoundingChanged,
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: MainContainer(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final range = _DateRangePicker(
                label: formatRangeLabel(start, end),
                start: start,
                end: end,
                onPrevious: onPrevious,
                onNext: onNext,
                onPreset: onPreset,
                onRangeChanged: onRangeChanged,
              );
              if (constraints.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [filters, const SizedBox(height: 10), range],
                );
              }
              return Row(
                children: [
                  Expanded(child: filters),
                  const SizedBox(width: 16),
                  range,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _RoundingPicker extends StatelessWidget {
  const _RoundingPicker({
    required this.enabled,
    required this.type,
    required this.minutes,
    required this.onChanged,
  });

  final bool enabled;
  final String type;
  final int minutes;
  final void Function(bool enabled, String type, int minutes) onChanged;

  Future<void> _open(BuildContext context) async {
    final result = await showDialog<_RoundingDraft>(
      context: context,
      builder: (_) =>
          _RoundingDialog(enabled: enabled, type: type, minutes: minutes),
    );
    if (result != null) {
      onChanged(result.enabled, result.type, result.minutes);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SolidPill(
      label: 'Rounding ${enabled ? 'on' : 'off'}',
      icon: Icons.swap_vert_rounded,
      active: enabled,
      onTap: () => _open(context),
    );
  }
}

class _RoundingDraft {
  const _RoundingDraft({
    required this.enabled,
    required this.type,
    required this.minutes,
  });

  final bool enabled;
  final String type;
  final int minutes;
}

class _RoundingDialog extends StatefulWidget {
  const _RoundingDialog({
    required this.enabled,
    required this.type,
    required this.minutes,
  });

  final bool enabled;
  final String type;
  final int minutes;

  @override
  State<_RoundingDialog> createState() => _RoundingDialogState();
}

class _RoundingDialogState extends State<_RoundingDialog> {
  late bool _enabled = widget.enabled;
  late String _type = widget.type;
  late String _interval = const {5, 6, 10, 15, 30, 60}.contains(widget.minutes)
      ? '${widget.minutes}'
      : 'custom';
  late final TextEditingController _customMinutes = TextEditingController(
    text: '${widget.minutes}',
  );

  @override
  void dispose() {
    _customMinutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final minutes = _interval == 'custom'
        ? (int.tryParse(_customMinutes.text) ?? widget.minutes)
        : int.parse(_interval);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Rounding',
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Switch(
                    value: _enabled,
                    onChanged: (value) => setState(() => _enabled = value),
                    activeTrackColor: p.accent,
                  ),
                ],
              ),
              Text(
                'Rounding is applied to each individual time entry, not to the accumulated total.',
                style: TextStyle(
                  color: p.textTertiary,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Rounding type'),
                items: const [
                  DropdownMenuItem(value: 'up', child: Text('Round Up')),
                  DropdownMenuItem(value: 'down', child: Text('Round Down')),
                  DropdownMenuItem(
                    value: 'nearest',
                    child: Text('Round Nearest'),
                  ),
                ],
                onChanged: _enabled
                    ? (value) {
                        if (value != null) setState(() => _type = value);
                      }
                    : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _interval,
                decoration: const InputDecoration(
                  labelText: 'Minutes interval',
                ),
                items: const [
                  DropdownMenuItem(value: '5', child: Text('5 minutes')),
                  DropdownMenuItem(value: '6', child: Text('6 minutes')),
                  DropdownMenuItem(value: '10', child: Text('10 minutes')),
                  DropdownMenuItem(value: '15', child: Text('15 minutes')),
                  DropdownMenuItem(value: '30', child: Text('30 minutes')),
                  DropdownMenuItem(value: '60', child: Text('1 hour')),
                  DropdownMenuItem(value: 'custom', child: Text('Custom')),
                ],
                onChanged: _enabled
                    ? (value) {
                        if (value != null) {
                          setState(() => _interval = value);
                        }
                      }
                    : null,
              ),
              if (_interval == 'custom') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _customMinutes,
                  enabled: _enabled,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Custom minutes',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GhostActionButton(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 6),
                  PrimaryActionButton(
                    label: 'Apply',
                    compact: true,
                    onPressed: () {
                      Navigator.of(context).pop(
                        _RoundingDraft(
                          enabled: _enabled,
                          type: _type,
                          minutes: minutes.clamp(1, 1440).toInt(),
                        ),
                      );
                    },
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

class _DateRangePicker extends StatefulWidget {
  const _DateRangePicker({
    required this.label,
    required this.start,
    required this.end,
    required this.onPrevious,
    required this.onNext,
    required this.onPreset,
    required this.onRangeChanged,
  });

  final String label;
  final DateTime start;
  final DateTime end;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<String> onPreset;
  final void Function(DateTime start, DateTime end) onRangeChanged;

  @override
  State<_DateRangePicker> createState() => _DateRangePickerState();
}

class _DateRangePickerState extends State<_DateRangePicker> {
  final OverlayPortalController _overlay = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();
  final GlobalKey _overlayKey = GlobalKey();
  final Object _tapGroup = Object();
  bool _open = false;

  void _show() {
    setState(() => _open = true);
    _overlay.show();
  }

  void _hide() {
    if (!_open) return;
    setState(() => _open = false);
    _overlay.hide();
  }

  void _toggle() {
    if (_open) {
      _hide();
    } else {
      _show();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final today = startOfDay(DateTime.now());
    final rangeDays =
        endOfDay(widget.end).difference(startOfDay(widget.start)).inDays + 1;
    final nextStart = startOfDay(widget.start.add(Duration(days: rangeDays)));
    final nextDisabled = nextStart.isAfter(today);
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (context) {
        return CustomSingleChildLayout(
          key: _overlayKey,
          delegate: _DateRangePopoverLayout(
            anchorKey: _triggerKey,
            overlayKey: _overlayKey,
            gap: 4,
            viewportPadding: 8,
          ),
          child: TapRegion(
            groupId: _tapGroup,
            onTapOutside: (_) => _hide(),
            child: _DateRangePopover(
              start: widget.start,
              end: widget.end,
              onPreset: (value) {
                widget.onPreset(value);
                _hide();
              },
              onRangeChanged: widget.onRangeChanged,
            ),
          ),
        );
      },
      child: Container(
        height: 32,
        decoration: BoxDecoration(
          color: dark ? Colors.transparent : p.card,
          border: Border.all(color: p.inputBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SolidIconButton(
              tooltip: 'Previous',
              icon: Icons.chevron_left_rounded,
              size: 32,
              onPressed: widget.onPrevious,
            ),
            Container(width: 1, height: 32, color: p.cardBorder),
            TapRegion(
              groupId: _tapGroup,
              child: SizedBox(
                key: _triggerKey,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _toggle,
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
                              color: p.textQuaternary,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                widget.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(width: 1, height: 32, color: p.cardBorder),
            Opacity(
              opacity: nextDisabled ? 0.5 : 1,
              child: SolidIconButton(
                tooltip: 'Next',
                icon: Icons.chevron_right_rounded,
                size: 32,
                onPressed: nextDisabled ? null : widget.onNext,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateRangePopoverLayout extends SingleChildLayoutDelegate {
  const _DateRangePopoverLayout({
    required this.anchorKey,
    required this.overlayKey,
    required this.gap,
    required this.viewportPadding,
  });

  final GlobalKey anchorKey;
  final GlobalKey overlayKey;
  final double gap;
  final double viewportPadding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return constraints.loosen();
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final anchorObject = anchorKey.currentContext?.findRenderObject();
    final overlayObject = overlayKey.currentContext?.findRenderObject();
    if (anchorObject is! RenderBox || overlayObject is! RenderBox) {
      return Offset.zero;
    }
    if (!anchorObject.attached || !overlayObject.attached) {
      return Offset.zero;
    }

    final anchor = overlayObject.globalToLocal(
      anchorObject.localToGlobal(Offset.zero),
    );
    final desiredX =
        anchor.dx + anchorObject.size.width / 2 - childSize.width / 2;
    final desiredY = anchor.dy + anchorObject.size.height + gap;
    final minX = viewportPadding;
    final maxX = math.max(minX, size.width - childSize.width - viewportPadding);
    final minY = viewportPadding;
    final maxY = math.max(
      minY,
      size.height - childSize.height - viewportPadding,
    );
    return Offset(
      desiredX.clamp(minX, maxX).toDouble(),
      desiredY.clamp(minY, maxY).toDouble(),
    );
  }

  @override
  bool shouldRelayout(covariant _DateRangePopoverLayout oldDelegate) {
    return anchorKey != oldDelegate.anchorKey ||
        overlayKey != oldDelegate.overlayKey ||
        gap != oldDelegate.gap ||
        viewportPadding != oldDelegate.viewportPadding;
  }
}

class _DateRangePopover extends StatefulWidget {
  const _DateRangePopover({
    required this.start,
    required this.end,
    required this.onPreset,
    required this.onRangeChanged,
  });

  final DateTime start;
  final DateTime end;
  final ValueChanged<String> onPreset;
  final void Function(DateTime start, DateTime end) onRangeChanged;

  @override
  State<_DateRangePopover> createState() => _DateRangePopoverState();
}

class _DateRangePopoverState extends State<_DateRangePopover> {
  late DateTime _rangeStart = startOfDay(widget.start);
  late DateTime _rangeEnd = startOfDay(widget.end);
  late DateTime _visibleMonth = DateTime(_rangeStart.year, _rangeStart.month);
  bool _awaitingEnd = false;
  DateTime? _rangeAnchor;

  @override
  void didUpdateWidget(covariant _DateRangePopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_awaitingEnd &&
        (startOfDay(oldWidget.start) != startOfDay(widget.start) ||
            startOfDay(oldWidget.end) != startOfDay(widget.end))) {
      _rangeStart = startOfDay(widget.start);
      _rangeEnd = startOfDay(widget.end);
    }
  }

  void _select(DateTime date) {
    final selected = startOfDay(date);
    if (!_awaitingEnd || _rangeAnchor == null) {
      setState(() {
        _rangeStart = selected;
        _rangeEnd = selected;
        _rangeAnchor = selected;
        _awaitingEnd = true;
      });
      widget.onRangeChanged(selected, selected);
      return;
    }
    final anchor = _rangeAnchor!;
    final nextStart = selected.isBefore(anchor) ? selected : anchor;
    final nextEnd = selected.isBefore(anchor) ? anchor : selected;
    setState(() {
      _rangeStart = nextStart;
      _rangeEnd = nextEnd;
      _awaitingEnd = false;
      _rangeAnchor = null;
    });
    widget.onRangeChanged(nextStart, nextEnd);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final today = startOfDay(DateTime.now());
    final currentMonth = DateTime(today.year, today.month);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 640;
    final monthGap = screenWidth >= 640 ? 16.0 : 0.0;
    return Material(
      color: p.elevated,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(screenWidth - 24, compact ? 340 : 624),
        ),
        child: IntrinsicHeight(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateRangePresetColumn(
                compact: compact,
                onSelected: widget.onPreset,
              ),
              Container(width: 1, color: p.cardBorder),
              SizedBox(
                width: compact ? 236 : 496,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    compact ? 8 : 20,
                    12,
                    compact ? 4 : 12,
                    12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 28,
                        child: Row(
                          children: [
                            _CalendarNavButton(
                              icon: Icons.chevron_left_rounded,
                              onPressed: () => setState(() {
                                _visibleMonth = DateTime(
                                  _visibleMonth.year,
                                  _visibleMonth.month - 1,
                                );
                              }),
                            ),
                            Expanded(
                              child: Text(
                                '${formatMonthYear(_visibleMonth)} – '
                                '${formatMonthYear(DateTime(_visibleMonth.year, _visibleMonth.month + 1))}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            _CalendarNavButton(
                              icon: Icons.chevron_right_rounded,
                              onPressed: _visibleMonth.isBefore(currentMonth)
                                  ? () => setState(() {
                                      _visibleMonth = DateTime(
                                        _visibleMonth.year,
                                        _visibleMonth.month + 1,
                                      );
                                    })
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (compact)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _MonthGrid(
                              month: _visibleMonth,
                              today: today,
                              rangeStart: _rangeStart,
                              rangeEnd: _rangeEnd,
                              onSelected: _select,
                            ),
                            SizedBox(height: monthGap == 0 ? 16 : monthGap),
                            _MonthGrid(
                              month: DateTime(
                                _visibleMonth.year,
                                _visibleMonth.month + 1,
                              ),
                              today: today,
                              rangeStart: _rangeStart,
                              rangeEnd: _rangeEnd,
                              onSelected: _select,
                            ),
                          ],
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _MonthGrid(
                              month: _visibleMonth,
                              today: today,
                              rangeStart: _rangeStart,
                              rangeEnd: _rangeEnd,
                              onSelected: _select,
                            ),
                            SizedBox(width: monthGap),
                            _MonthGrid(
                              month: DateTime(
                                _visibleMonth.year,
                                _visibleMonth.month + 1,
                              ),
                              today: today,
                              rangeStart: _rangeStart,
                              rangeEnd: _rangeEnd,
                              onSelected: _select,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateRangePresetColumn extends StatelessWidget {
  const _DateRangePresetColumn({
    required this.onSelected,
    required this.compact,
  });

  final ValueChanged<String> onSelected;
  final bool compact;

  static const presets = <(String, String)>[
    ('today', 'Today'),
    ('thisWeek', 'This Week'),
    ('lastWeek', 'Last Week'),
    ('last14', 'Last 14 Days'),
    ('thisMonth', 'This Month'),
    ('lastMonth', 'Last Month'),
    ('last30', 'Last 30 Days'),
    ('last90', 'Last 90 Days'),
    ('last12Months', 'Last 12 Months'),
    ('thisYear', 'This Year'),
    ('lastYear', 'Last Year'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < presets.length; i++) ...[
            if (i > 0) const SizedBox(height: 2),
            SizedBox(
              width: compact ? 80 : 108,
              height: 32,
              child: TextButton(
                onPressed: () => onSelected(presets[i].$1),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  foregroundColor: p.textPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                child: Text(presets[i].$2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalendarNavButton extends StatelessWidget {
  const _CalendarNavButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Opacity(
      opacity: onPressed == null ? 0.25 : 0.5,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: p.inputBorder),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onPressed,
          child: SizedBox(
            width: 28,
            height: 28,
            child: Icon(icon, size: 16, color: p.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.rangeStart,
    required this.rangeEnd,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime today;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final ValueChanged<DateTime> onSelected;

  static const weekDays = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final first = DateTime(month.year, month.month);
    final gridStart = startOfWeek(first);
    return SizedBox(
      width: 224,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (final day in weekDays)
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Center(
                    child: Text(
                      day,
                      style: TextStyle(
                        color: p.textTertiary,
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (var week = 0; week < 6; week++) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (var weekday = 0; weekday < 7; weekday++)
                  _RangeDayCell(
                    date: gridStart.add(Duration(days: week * 7 + weekday)),
                    month: month,
                    today: today,
                    rangeStart: rangeStart,
                    rangeEnd: rangeEnd,
                    onSelected: onSelected,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RangeDayCell extends StatelessWidget {
  const _RangeDayCell({
    required this.date,
    required this.month,
    required this.today,
    required this.rangeStart,
    required this.rangeEnd,
    required this.onSelected,
  });

  final DateTime date;
  final DateTime month;
  final DateTime today;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final day = startOfDay(date);
    final disabled = day.isAfter(today);
    final outside = day.month != month.month || day.year != month.year;
    final isStart = day == rangeStart;
    final isEnd = day == rangeEnd;
    final selected = isStart || isEnd;
    final inRange = !day.isBefore(rangeStart) && !day.isAfter(rangeEnd);
    var textColor = isStart || isEnd ? p.textPrimary : p.textSecondary;
    if (outside) textColor = p.textTertiary;
    if (disabled) textColor = p.textTertiary;
    return Container(
      width: 32,
      height: 32,
      decoration: inRange
          ? BoxDecoration(
              color: p.tertiary,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(isStart ? 6 : 0),
                bottomLeft: Radius.circular(isStart ? 6 : 0),
                topRight: Radius.circular(isEnd ? 6 : 0),
                bottomRight: Radius.circular(isEnd ? 6 : 0),
              ),
            )
          : null,
      child: Material(
        color: selected ? p.quaternary : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: disabled ? null : () => onSelected(day),
          child: Opacity(
            opacity: disabled
                ? 0.5
                : outside && selected
                ? 0.3
                : outside
                ? 0.5
                : 1,
            child: Container(
              alignment: Alignment.center,
              decoration: day == today && !selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.tertiary),
                    )
                  : null,
              child: Text(
                '${day.day}',
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportingOverview extends StatelessWidget {
  const _ReportingOverview({
    required this.store,
    required this.entries,
    required this.summary,
    required this.start,
    required this.end,
    required this.durationForEntry,
    required this.costForEntry,
    required this.group,
    required this.subGroup,
    required this.onGroupChanged,
    required this.onSubGroupChanged,
  });

  final AppStore store;
  final List<TimeEntryModel> entries;
  final ReportSummary summary;
  final DateTime start;
  final DateTime end;
  final int Function(TimeEntryModel entry) durationForEntry;
  final int Function(TimeEntryModel entry) costForEntry;
  final String group;
  final String subGroup;
  final ValueChanged<String> onGroupChanged;
  final ValueChanged<String> onSubGroupChanged;

  @override
  Widget build(BuildContext context) {
    final chart = _buildReportingChart(
      entries,
      start,
      end,
      durationForEntry,
      store.organization?.dateFormat,
    );
    final values = chart.$1;
    final labels = chart.$2;
    final projects = _reportItems(
      store,
      entries,
      group,
      subGroup,
      durationForEntry,
      costForEntry,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MainContainer(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 40, 12, 0),
            child: SizedBox(
              height: 300,
              child: values.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'No time entries found',
                            style: TextStyle(
                              color: SolidPalette.of(context).textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Try to change the filters and time range',
                            style: TextStyle(
                              color: SolidPalette.of(context).textSecondary,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _ReportingChart(values: values, labels: labels),
            ),
          ),
        ),
        MainContainer(
          child: Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 28),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final table = _GroupedReportTable(
                  items: projects,
                  totalSeconds: summary.totalSeconds,
                  totalCost: summary.costCents,
                  organization: store.organization,
                  group: group,
                  subGroup: subGroup,
                  onGroupChanged: onGroupChanged,
                  onSubGroupChanged: onSubGroupChanged,
                );
                final pie = _ReportingPie(items: projects);
                if (MediaQuery.sizeOf(context).width < 640) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      table,
                      const SizedBox(height: 20),
                      SizedBox(height: 460, child: pie),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: table),
                    Expanded(
                      flex: 1,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: MediaQuery.sizeOf(context).width >= 1024
                              ? 16
                              : 8,
                        ),
                        child: pie,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

(List<double>, List<String>) _buildReportingChart(
  List<TimeEntryModel> entries,
  DateTime start,
  DateTime end,
  int Function(TimeEntryModel entry) durationForEntry,
  String? dateFormat,
) {
  final daySpan = end.difference(start).inDays;
  final buckets = <String, int>{};
  final labels = <String, String>{};
  final keys = <String>[];

  DateTime bucketFor(DateTime value) {
    if (daySpan <= 31) return startOfDay(value);
    if (daySpan <= 200) return startOfWeek(value);
    final local = value.toLocal();
    return DateTime(local.year, local.month);
  }

  var cursor = bucketFor(start);
  final finalBucket = bucketFor(end);
  while (!cursor.isAfter(finalBucket)) {
    final key = dateKey(cursor);
    keys.add(key);
    buckets[key] = 0;
    labels[key] = daySpan <= 31
        ? formatOrganizationDate(cursor, dateFormat)
        : daySpan <= 200
        ? 'Week ${_reportWeekNumber(cursor)}'
        : formatMonthYear(cursor);
    cursor = daySpan <= 31
        ? cursor.add(const Duration(days: 1))
        : daySpan <= 200
        ? cursor.add(const Duration(days: 7))
        : DateTime(cursor.year, cursor.month + 1);
  }
  for (final entry in entries) {
    final bucket = bucketFor(entry.start);
    buckets[dateKey(bucket)] =
        (buckets[dateKey(bucket)] ?? 0) + durationForEntry(entry);
  }
  return (
    [for (final key in keys) (buckets[key] ?? 0).toDouble()],
    [for (final key in keys) labels[key] ?? key],
  );
}

class _ReportingChart extends StatelessWidget {
  const _ReportingChart({required this.values, required this.labels});

  final List<double> values;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = labels.isEmpty
            ? constraints.maxWidth
            : constraints.maxWidth / labels.length;
        var labelWidth = 0.0;
        for (final label in labels) {
          final painter = TextPainter(
            text: TextSpan(
              text: label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          labelWidth = math.max(labelWidth, painter.width * 1.3);
        }
        final categoryInterval = (labelWidth / math.max(slot, 1)).floor();
        final stride = categoryInterval + 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 250,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ReportingBarPainter(
                    values: values,
                    accent: p.chart,
                    grid: p.borderTertiary,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 16,
              child: Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: i % stride == 0
                          ? Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: p.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                height: 16 / 12,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ReportingBarPainter extends CustomPainter {
  const _ReportingBarPainter({
    required this.values,
    required this.accent,
    required this.grid,
  });

  final List<double> values;
  final Color accent;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    final maximum = values.fold<double>(0, math.max);
    final axis = _niceChartAxis(maximum);
    for (var i = 0; i <= axis.intervals; i++) {
      final y = size.height - (size.height * i / axis.intervals);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (values.isEmpty) return;
    final slot = size.width / values.length;
    final width = slot * 0.69;
    for (var i = 0; i < values.length; i++) {
      final height = values[i] / axis.maximum * size.height;
      if (height <= 0) continue;
      final rect = Rect.fromLTWH(
        slot * i + (slot - width) / 2,
        size.height - height,
        width,
        height,
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: 0.70),
            accent.withValues(alpha: 0.50),
          ],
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
  bool shouldRepaint(covariant _ReportingBarPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.accent != accent ||
      oldDelegate.grid != grid;
}

({double maximum, int intervals}) _niceChartAxis(double value) {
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

class _ProjectReportItem {
  _ProjectReportItem({
    required this.key,
    required this.name,
    required this.color,
    List<_ProjectReportItem>? children,
  }) : children = children ?? <_ProjectReportItem>[];

  final String key;
  final String name;
  final String color;
  final List<_ProjectReportItem> children;
  int seconds = 0;
  int cost = 0;
}

List<_ProjectReportItem> _reportItems(
  AppStore store,
  List<TimeEntryModel> entries,
  String group,
  String subGroup,
  int Function(TimeEntryModel entry) durationForEntry,
  int Function(TimeEntryModel entry) costForEntry,
) {
  final grouped = <String, _ProjectReportItem>{};
  final subGrouped = <String, Map<String, _ProjectReportItem>>{};
  for (final entry in entries) {
    final outer = _reportGroupValue(store, entry, group);
    final inner = _reportGroupValue(store, entry, subGroup);
    final outerItem = grouped.putIfAbsent(
      outer.key,
      () => _ProjectReportItem(
        key: outer.key,
        name: outer.label,
        color: outer.color,
      ),
    );
    outerItem.seconds += durationForEntry(entry);
    outerItem.cost += costForEntry(entry);

    final innerItem = subGrouped
        .putIfAbsent(outer.key, () => <String, _ProjectReportItem>{})
        .putIfAbsent(
          inner.key,
          () => _ProjectReportItem(
            key: inner.key,
            name: inner.label,
            color: inner.color,
          ),
        );
    innerItem.seconds += durationForEntry(entry);
    innerItem.cost += costForEntry(entry);
  }
  for (final item in grouped.values) {
    item.children.addAll(subGrouped[item.key]?.values ?? const []);
    item.children.sort((a, b) => b.seconds.compareTo(a.seconds));
  }
  return grouped.values.toList(growable: false)
    ..sort((a, b) => b.seconds.compareTo(a.seconds));
}

({String key, String label, String color}) _reportGroupValue(
  AppStore store,
  TimeEntryModel entry,
  String group,
) {
  final project = store.projectById(entry.projectId);
  final client = store.clientById(project?.clientId);
  String seeded(String key) =>
      key == '__none__' ? '#CCCCCC' : _seededReportColor(key);
  switch (group) {
    case 'client':
      final key = client?.id ?? '__none__';
      return (key: key, label: client?.name ?? 'No Client', color: seeded(key));
    case 'user':
      final matches = store.members
          .where((item) => item.userId == entry.userId)
          .toList(growable: false);
      final member = matches.isEmpty ? null : matches.first;
      final label = member?.name.isNotEmpty == true
          ? member!.name
          : store.user?.id == entry.userId
          ? store.user?.name ?? 'No User'
          : 'No User';
      return (key: entry.userId, label: label, color: seeded(entry.userId));
    case 'task':
      final matches = store.tasks
          .where((item) => item.id == entry.taskId)
          .toList(growable: false);
      final task = matches.isEmpty ? null : matches.first;
      final key = entry.taskId ?? '__none__';
      return (key: key, label: task?.name ?? 'No Task', color: seeded(key));
    case 'billable':
      final key = entry.billable ? '1' : '0';
      return (
        key: key,
        label: entry.billable ? 'Billable' : 'Non-Billable',
        color: seeded(key),
      );
    case 'description':
      final value = entry.description.trim();
      final key = value.isEmpty ? '__none__' : value;
      return (
        key: key,
        label: value.isEmpty ? 'No Description' : value,
        color: seeded(key),
      );
    case 'tag':
      final tagId = entry.tags.isEmpty ? null : entry.tags.first;
      final tags = store.tags
          .where((item) => item.id == tagId)
          .toList(growable: false);
      final tag = tags.isEmpty ? null : tags.first;
      final key = tagId ?? '__none__';
      return (key: key, label: tag?.name ?? 'No Tag', color: seeded(key));
    case 'type':
      final key = entry.type;
      return (
        key: key,
        label: entry.isBreak ? 'Break' : 'Work time',
        color: seeded(key),
      );
    case 'day':
      final day = startOfDay(entry.start);
      final key = dateKey(day);
      return (
        key: key,
        label: formatOrganizationDate(day, store.organization?.dateFormat),
        color: seeded(key),
      );
    case 'week':
      final week = startOfWeek(entry.start);
      final key = dateKey(week);
      return (
        key: key,
        label: 'Week ${_reportWeekNumber(week)}',
        color: seeded(key),
      );
    case 'month':
      final local = entry.start.toLocal();
      final month = DateTime(local.year, local.month);
      final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
      return (key: key, label: formatMonthYear(month), color: seeded(key));
    case 'project':
    default:
      return (
        key: project?.id ?? '__none__',
        label: project?.name ?? 'No Project',
        color: project?.color ?? '#CCCCCC',
      );
  }
}

class _GroupedReportTable extends StatefulWidget {
  const _GroupedReportTable({
    required this.items,
    required this.totalSeconds,
    required this.totalCost,
    required this.organization,
    required this.group,
    required this.subGroup,
    required this.onGroupChanged,
    required this.onSubGroupChanged,
  });

  final List<_ProjectReportItem> items;
  final int totalSeconds;
  final int totalCost;
  final Organization? organization;
  final String group;
  final String subGroup;
  final ValueChanged<String> onGroupChanged;
  final ValueChanged<String> onSubGroupChanged;

  @override
  State<_GroupedReportTable> createState() => _GroupedReportTableState();
}

class _GroupedReportTableState extends State<_GroupedReportTable> {
  final Set<String> _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return SurfaceCard(
      padding: EdgeInsets.zero,
      background: p.secondary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Group by',
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                _GroupPicker(
                  value: widget.group,
                  onChanged: (value) {
                    setState(_expanded.clear);
                    widget.onGroupChanged(value);
                  },
                ),
                Text(
                  'and',
                  style: TextStyle(color: p.textPrimary, fontSize: 13),
                ),
                _GroupPicker(
                  value: widget.subGroup,
                  exclude: widget.group,
                  onChanged: widget.onSubGroupChanged,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.cardBorder),
          _ReportingTableRow(
            height: 28,
            name: 'Name',
            duration: 'Duration',
            cost: 'Cost',
            header: true,
          ),
          if (widget.items.isEmpty)
            const EmptyState(
              icon: Icons.bar_chart_rounded,
              title: 'No time entries found',
              message: 'Try to change the filters and time range',
            )
          else
            for (final item in widget.items) ...[
              _ReportingTableRow(
                height: 50,
                name: item.name,
                childCount: item.children.length,
                expanded: _expanded.contains(item.key),
                onExpand: item.children.isEmpty
                    ? null
                    : () {
                        setState(() {
                          if (!_expanded.add(item.key)) {
                            _expanded.remove(item.key);
                          }
                        });
                      },
                duration: formatReportingDuration(item.seconds),
                cost: item.cost == 0
                    ? '--'
                    : formatOrganizationMoney(item.cost, widget.organization),
              ),
              if (_expanded.contains(item.key) && item.children.isNotEmpty)
                ColoredBox(
                  color: p.tertiary,
                  child: Column(
                    children: [
                      for (final child in item.children)
                        _ReportingTableRow(
                          height: 44,
                          name: child.name,
                          indent: true,
                          duration: formatReportingDuration(child.seconds),
                          cost: child.cost == 0
                              ? '--'
                              : formatOrganizationMoney(
                                  child.cost,
                                  widget.organization,
                                ),
                        ),
                    ],
                  ),
                ),
            ],
          if (widget.items.isNotEmpty)
            _ReportingTableRow(
              height: 50,
              name: 'Total',
              duration: formatReportingDuration(widget.totalSeconds),
              cost: widget.totalCost == 0
                  ? '--'
                  : formatOrganizationMoney(
                      widget.totalCost,
                      widget.organization,
                    ),
              total: true,
            ),
        ],
      ),
    );
  }
}

class _GroupPicker extends StatelessWidget {
  const _GroupPicker({
    required this.value,
    required this.onChanged,
    this.exclude,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? exclude;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: 'Group by',
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final option in _reportGroupingOptions)
          if (option.$1 != exclude)
            PopupMenuItem(
              value: option.$1,
              height: 34,
              child: Row(
                children: [
                  Icon(option.$2, size: 15, color: p.textTertiary),
                  const SizedBox(width: 8),
                  Text(option.$3),
                ],
              ),
            ),
      ],
      child: SolidPill(
        label: _reportGroupingOptions
            .firstWhere((option) => option.$1 == value)
            .$3,
        icon: _reportGroupingOptions
            .firstWhere((option) => option.$1 == value)
            .$2,
      ),
    );
  }
}

const _reportGroupingOptions = <(String, IconData, String)>[
  ('project', Icons.folder_rounded, 'Projects'),
  ('task', Icons.check_circle_outline_rounded, 'Tasks'),
  ('client', Icons.account_circle_rounded, 'Clients'),
  ('user', Icons.groups_rounded, 'Members'),
  ('billable', Icons.verified_outlined, 'Billable'),
  ('description', Icons.notes_rounded, 'Description'),
  ('tag', Icons.sell_rounded, 'Tags'),
  ('type', Icons.coffee_rounded, 'Type'),
  ('day', Icons.calendar_today_rounded, 'Date'),
  ('week', Icons.date_range_rounded, 'Week'),
  ('month', Icons.calendar_month_rounded, 'Month'),
];

class _ReportingTableRow extends StatelessWidget {
  const _ReportingTableRow({
    required this.height,
    required this.name,
    required this.duration,
    required this.cost,
    this.childCount,
    this.expanded = false,
    this.onExpand,
    this.indent = false,
    this.header = false,
    this.total = false,
  });

  final double height;
  final String name;
  final String duration;
  final String cost;
  final int? childCount;
  final bool expanded;
  final VoidCallback? onExpand;
  final bool indent;
  final bool header;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final textColor = header || total ? p.textTertiary : p.textPrimary;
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
                  if (!header && !total && !indent)
                    if (childCount != null && onExpand != null) ...[
                      Material(
                        color: expanded ? p.quaternary : p.secondary,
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
                    ] else ...[
                      const SizedBox(width: 28),
                      const SizedBox(width: 12),
                    ],
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 13,
                        fontWeight: weight,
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
                color: textColor,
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
                  color: textColor,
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

class _ReportingPie extends StatelessWidget {
  const _ReportingPie({required this.items});

  final List<_ProjectReportItem> items;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, 300).toDouble();
        return Center(
          child: SizedBox(
            width: width,
            height: 460,
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _PiePainter(items: items)),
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
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const SizedBox(height: 5),
                        Row(
                          children: [
                            Container(
                              width: 25,
                              height: 14,
                              decoration: BoxDecoration(
                                color: _hexColor(
                                  items[i].color,
                                  fallback: p.accent,
                                ).withValues(alpha: 0.7333),
                                borderRadius: BorderRadius.circular(3.5),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                items[i].name,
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

class _PiePainter extends CustomPainter {
  const _PiePainter({required this.items});

  final List<_ProjectReportItem> items;

  @override
  void paint(Canvas canvas, Size size) {
    final total = items.fold<int>(0, (sum, item) => sum + item.seconds);
    if (total <= 0) return;
    final minimum = math.min(size.width, size.height);
    final outerRadius = minimum * 0.30;
    final innerRadius = minimum * 0.15;
    final center = Offset(size.width / 2, size.height * 0.275);
    final rect = Rect.fromCircle(
      center: center,
      radius: (outerRadius + innerRadius) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = outerRadius - innerRadius
      ..strokeCap = StrokeCap.butt;
    var start = -math.pi / 2;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final sweep = math.pi * 2 * item.seconds / total;
      final color = _hexColor(item.color, fallback: _fallbackPieColor(i));
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        paint..color = color.withValues(alpha: 0.7333),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) =>
      oldDelegate.items != items;
}

class _DetailedReport extends StatefulWidget {
  const _DetailedReport({
    required this.store,
    required this.entries,
    required this.durationForEntry,
  });

  final AppStore store;
  final List<TimeEntryModel> entries;
  final int Function(TimeEntryModel entry) durationForEntry;

  @override
  State<_DetailedReport> createState() => _DetailedReportState();
}

class _DetailedReportState extends State<_DetailedReport> {
  final Set<String> _selected = <String>{};
  int _page = 1;

  @override
  void didUpdateWidget(covariant _DetailedReport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries != widget.entries) {
      _page = 1;
    }
  }

  Future<void> _delete(TimeEntryModel entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete time entry?'),
        content: Text(
          'This permanently removes “${entry.description.isEmpty ? 'No description' : entry.description}”.',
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
    if (confirmed == true) {
      await widget.store.deleteTimeEntry(entry);
      if (mounted) setState(() => _selected.remove(entry.id));
    }
  }

  Future<void> _continue(TimeEntryModel entry) async {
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

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 48, bottom: 28),
        child: EmptyState(
          icon: Icons.access_time_filled,
          title: 'No time entries found',
          message: 'Adjust the filters to see more time entries!',
        ),
      );
    }
    const pageSize = 15;
    final pageCount = math.max(1, (widget.entries.length / pageSize).ceil());
    _page = _page.clamp(1, pageCount).toInt();
    final start = (_page - 1) * pageSize;
    final pageEntries = widget.entries
        .skip(start)
        .take(pageSize)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in pageEntries)
          SolidTimeEntryRow(
            store: widget.store,
            entry: entry,
            selected: _selected.contains(entry.id),
            showDate: true,
            showMember: true,
            isReport: true,
            durationSecondsOverride: widget.durationForEntry(entry),
            onSelected: (selected) {
              setState(() {
                if (selected) {
                  _selected.add(entry.id);
                } else {
                  _selected.remove(entry.id);
                }
              });
            },
            onEdit: () =>
                showTimeEntryEditor(context, widget.store, original: entry),
            onDelete: () => _delete(entry),
            onContinue: () => _continue(entry),
          ),
        if (pageCount > 1)
          _ReportPagination(
            page: _page,
            pageCount: pageCount,
            onChanged: (value) => setState(() => _page = value),
          )
        else
          const SizedBox(height: 28),
      ],
    );
  }
}

class _ReportPagination extends StatelessWidget {
  const _ReportPagination({
    required this.page,
    required this.pageCount,
    required this.onChanged,
  });

  final int page;
  final int pageCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final pages = <int>{
      1,
      pageCount,
      page - 1,
      page,
      page + 1,
    }.where((value) => value >= 1 && value <= pageCount).toList()..sort();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SolidIconButton(
            tooltip: 'First page',
            icon: Icons.first_page_rounded,
            size: 36,
            onPressed: page > 1 ? () => onChanged(1) : null,
          ),
          SolidIconButton(
            tooltip: 'Previous page',
            icon: Icons.chevron_left_rounded,
            size: 36,
            onPressed: page > 1 ? () => onChanged(page - 1) : null,
          ),
          for (var i = 0; i < pages.length; i++) ...[
            if (i > 0 && pages[i] - pages[i - 1] > 1)
              SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 16,
                  color: p.textTertiary,
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: pages[i] == page ? p.card : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                  side: BorderSide(
                    color: pages[i] == page
                        ? p.inputBorder
                        : Colors.transparent,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => onChanged(pages[i]),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Text(
                        '${pages[i]}',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
          SolidIconButton(
            tooltip: 'Next page',
            icon: Icons.chevron_right_rounded,
            size: 36,
            onPressed: page < pageCount ? () => onChanged(page + 1) : null,
          ),
          SolidIconButton(
            tooltip: 'Last page',
            icon: Icons.last_page_rounded,
            size: 36,
            onPressed: page < pageCount ? () => onChanged(pageCount) : null,
          ),
        ],
      ),
    );
  }
}

class _SharedReports extends StatelessWidget {
  const _SharedReports({required this.store});

  final AppStore store;

  Future<void> _delete(BuildContext context, SavedReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Report'),
        content: Text('Delete “${report.name}”? This cannot be undone.'),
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
    if (confirmed == true) {
      await store.deleteReport(report);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    if (store.reportsLoading && !store.reportsLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (store.reports.isEmpty) {
      return EmptyState(
        icon: Icons.folder_open_rounded,
        title: 'No shared reports found',
        message: 'Go to the overview to create a report',
        action: SecondaryActionButton(
          label: 'Go to overview',
          icon: Icons.add_rounded,
          compact: true,
          onPressed: () => store.selectDestination(AppDestination.reporting),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(constraints.maxWidth, 1120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? p.secondary
                        : p.chrome,
                    border: Border(
                      top: BorderSide(color: p.cardBorder),
                      bottom: BorderSide(color: p.cardBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      _sharedCell('Name', p.textTertiary, flex: 2),
                      _sharedCell('Description', p.textTertiary, flex: 3),
                      _sharedCell('Created', p.textTertiary, width: 130),
                      _sharedCell('Visibility', p.textTertiary, width: 120),
                      _sharedCell('Public until', p.textTertiary, width: 130),
                      _sharedCell('Shareable link', p.textTertiary, width: 190),
                      const SizedBox(width: 60),
                    ],
                  ),
                ),
                for (final report in store.reports)
                  Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? p.background
                          : p.card,
                      border: Border(bottom: BorderSide(color: p.cardBorder)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(
                            report.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            report.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: Text(
                            report.createdAt == null
                                ? '--'
                                : formatShortDate(report.createdAt!),
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: Row(
                            children: [
                              Icon(
                                report.isPublic
                                    ? Icons.public_rounded
                                    : Icons.lock_outline_rounded,
                                size: 15,
                                color: p.textTertiary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                report.isPublic ? 'Public' : 'Private',
                                style: TextStyle(
                                  color: p.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 130,
                          child: Text(
                            report.publicUntil == null
                                ? 'Never'
                                : formatShortDate(report.publicUntil!),
                            style: TextStyle(
                              color: p.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: report.shareableLink == null
                              ? Text(
                                  '--',
                                  style: TextStyle(
                                    color: p.textSecondary,
                                    fontSize: 13,
                                  ),
                                )
                              : Row(
                                  children: [
                                    SecondaryActionButton(
                                      label: 'Copy URL',
                                      compact: true,
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(
                                            text: report.shareableLink!,
                                          ),
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.maybeOf(context)
                                              ?.showSnackBar(
                                                const SnackBar(
                                                  content: Text('Copied!'),
                                                  duration: Duration(
                                                    milliseconds: 1200,
                                                  ),
                                                ),
                                              );
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 4),
                                    SolidIconButton(
                                      tooltip: 'Open shared report',
                                      icon: Icons.open_in_new_rounded,
                                      size: 28,
                                      iconSize: 15,
                                      onPressed: () => launchUrl(
                                        Uri.parse(report.shareableLink!),
                                        mode: LaunchMode.externalApplication,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        SizedBox(
                          width: 60,
                          child: PopupMenuButton<String>(
                            tooltip: 'Report options',
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 18,
                              color: p.textTertiary,
                            ),
                            onSelected: (value) {
                              if (value == 'visibility') {
                                store.setReportPublic(
                                  report,
                                  isPublic: !report.isPublic,
                                );
                              } else if (value == 'delete') {
                                _delete(context, report);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'visibility',
                                height: 36,
                                child: Text(
                                  report.isPublic
                                      ? 'Make private'
                                      : 'Make public',
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                height: 36,
                                child: Text(
                                  'Delete',
                                  style: TextStyle(color: p.danger),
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
        );
      },
    );
  }

  Widget _sharedCell(String label, Color color, {int? flex, double? width}) {
    final child = Text(label, style: TextStyle(color: color, fontSize: 12));
    return flex != null
        ? Expanded(flex: flex, child: child)
        : SizedBox(width: width, child: child);
  }
}

class _SaveReportDraft {
  const _SaveReportDraft({
    required this.name,
    required this.description,
    required this.isPublic,
  });

  final String name;
  final String description;
  final bool isPublic;
}

Future<_SaveReportDraft?> _showSaveReportDialog(BuildContext context) async {
  final name = TextEditingController();
  final description = TextEditingController();
  var isPublic = false;
  final result = await showDialog<_SaveReportDraft>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) {
        final p = SolidPalette.of(context);
        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                  child: Row(
                    children: [
                      Text(
                        'Create Report',
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      SolidIconButton(
                        tooltip: 'Close',
                        icon: Icons.close_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: name,
                        autofocus: true,
                        decoration: const InputDecoration(labelText: 'Name'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: description,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: () => setDialogState(() => isPublic = !isPublic),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SolidCheckbox(
                                value: isPublic,
                                onChanged: (value) =>
                                    setDialogState(() => isPublic = value),
                              ),
                              const SizedBox(width: 9),
                              Text(
                                'Publicly shareable',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: p.cardBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GhostActionButton(
                        label: 'Cancel',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 6),
                      PrimaryActionButton(
                        label: 'Save Report',
                        onPressed: () {
                          final value = name.text.trim();
                          if (value.isEmpty) return;
                          Navigator.of(context).pop(
                            _SaveReportDraft(
                              name: value,
                              description: description.text.trim(),
                              isPublic: isPublic,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  name.dispose();
  description.dispose();
  return result;
}

Color _hexColor(String value, {required Color fallback}) {
  final parsed = int.tryParse(value.replaceFirst('#', ''), radix: 16);
  return parsed == null ? fallback : Color(parsed | 0xFF000000);
}

String _seededReportColor(String seed) {
  const colors = [
    '#ef5350',
    '#ec407a',
    '#ab47bc',
    '#7e57c2',
    '#5c6bc0',
    '#42a5f5',
    '#29b6f6',
    '#26c6da',
    '#26a69a',
    '#66bb6a',
    '#9ccc65',
    '#d4e157',
    '#ffee58',
    '#ffca28',
    '#ffa726',
    '#ff7043',
    '#8d6e63',
    '#bdbdbd',
    '#78909c',
  ];
  var hash = 0;
  for (final unit in seed.codeUnits) {
    hash = ((hash << 5) - hash + unit).toSigned(32);
    hash = _prandoXorShift(hash);
  }
  final value = _prandoXorShift(hash == 0 ? 1 : hash);
  const min = -2147483648;
  const max = 2147483647;
  final mapped = ((value - min) / (max - min)) * (colors.length - 1 + 1);
  return colors[mapped.floor().clamp(0, colors.length - 1).toInt()];
}

int _prandoXorShift(int input) {
  var value = input.toSigned(32);
  value = (value ^ (value << 13)).toSigned(32);
  value = (value ^ (value >> 17)).toSigned(32);
  value = (value ^ (value << 5)).toSigned(32);
  return value;
}

Color _fallbackPieColor(int index) {
  const colors = [
    Color(0xFF38BDF8),
    Color(0xFF34D399),
    Color(0xFFFBBF24),
    Color(0xFFFB7185),
    Color(0xFFA78BFA),
    Color(0xFFFB923C),
  ];
  return colors[index % colors.length];
}

int _reportWeekNumber(DateTime date) {
  final thursday = date.add(Duration(days: 3 - ((date.weekday + 6) % 7)));
  final firstThursday = DateTime(thursday.year, 1, 4);
  final firstWeekStart = firstThursday.subtract(
    Duration(days: (firstThursday.weekday + 6) % 7),
  );
  return 1 + thursday.difference(firstWeekStart).inDays ~/ 7;
}
