import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models.dart';
import '../../store.dart';
import '../common.dart';

Future<bool> showTimeEntryEditor(
  BuildContext context,
  AppStore store, {
  TimeEntryModel? original,
  DateTime? initialStart,
  DateTime? initialEnd,
  String? initialProjectId,
  String? initialTaskId,
  bool? initialBillable,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => _TimeEntryEditorDialog(
          store: store,
          original: original,
          initialStart: initialStart,
          initialEnd: initialEnd,
          initialProjectId: initialProjectId,
          initialTaskId: initialTaskId,
          initialBillable: initialBillable,
        ),
      ) ??
      false;
}

class _TimeEntryEditorDialog extends StatefulWidget {
  const _TimeEntryEditorDialog({
    required this.store,
    this.original,
    this.initialStart,
    this.initialEnd,
    this.initialProjectId,
    this.initialTaskId,
    this.initialBillable,
  });

  final AppStore store;
  final TimeEntryModel? original;
  final DateTime? initialStart;
  final DateTime? initialEnd;
  final String? initialProjectId;
  final String? initialTaskId;
  final bool? initialBillable;

  @override
  State<_TimeEntryEditorDialog> createState() => _TimeEntryEditorDialogState();
}

class _TimeEntryEditorDialogState extends State<_TimeEntryEditorDialog> {
  late final TextEditingController _description;
  late DateTime _start;
  late DateTime _end;
  String? _projectId;
  String? _taskId;
  bool _billable = false;
  late Set<String> _tagIds;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final original = widget.original;
    final now = DateTime.now();
    _description = TextEditingController(text: original?.description ?? '');
    final defaultStart = DateTime(now.year, now.month, now.day, 9);
    final defaultEnd = DateTime(now.year, now.month, now.day, 17);
    _start = original?.start.toLocal() ?? widget.initialStart ?? defaultStart;
    _end = original?.end?.toLocal() ?? widget.initialEnd ?? defaultEnd;
    _projectId = original?.projectId ?? widget.initialProjectId;
    _taskId = original?.taskId ?? widget.initialTaskId;
    _billable = original?.billable ?? widget.initialBillable ?? false;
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
        taskId: _taskId,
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
        taskId: _taskId,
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
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final projects = widget.store.projects
        .where((project) => !project.isArchived)
        .toList(growable: false);
    final tasks = widget.store.tasks
        .where(
          (task) =>
              task.projectId == _projectId &&
              (!task.isDone || task.id == _taskId),
        )
        .toList(growable: false);
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              child: Row(
                children: [
                  Text(
                    widget.original == null
                        ? 'Create manual time entry'
                        : 'Edit time entry',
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
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: p.cardBorder),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _description,
                      autofocus: true,
                      onSubmitted: (_) => _save(),
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'What did you work on?',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String?>(
                      initialValue: _projectId,
                      decoration: const InputDecoration(labelText: 'Project'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('No Project'),
                        ),
                        for (final project in projects)
                          DropdownMenuItem<String?>(
                            value: project.id,
                            child: Row(
                              children: [
                                ProjectDot(color: project.color, size: 9),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    project.name,
                                    maxLines: 1,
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
                          _taskId = null;
                          final project = value == null
                              ? null
                              : widget.store.projectById(value);
                          if (project != null) {
                            _billable = project.isBillable;
                          }
                        });
                      },
                    ),
                    if (tasks.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String?>(
                        key: ValueKey('editor-task-${_projectId ?? 'none'}'),
                        initialValue: tasks.any((task) => task.id == _taskId)
                            ? _taskId
                            : null,
                        decoration: const InputDecoration(labelText: 'Task'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No Task'),
                          ),
                          for (final task in tasks)
                            DropdownMenuItem<String?>(
                              value: task.id,
                              child: Text(task.name),
                            ),
                        ],
                        onChanged: (value) => setState(() => _taskId = value),
                      ),
                    ],
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final start = _EditorDateField(
                          label: 'Start',
                          value: _start,
                          onTap: () async {
                            final picked = await _pickDateTime(_start);
                            if (picked != null) setState(() => _start = picked);
                          },
                        );
                        final end = _EditorDateField(
                          label: 'End',
                          value: _end,
                          onTap: () async {
                            final picked = await _pickDateTime(_end);
                            if (picked != null) setState(() => _end = picked);
                          },
                        );
                        if (constraints.maxWidth < 480) {
                          return Column(
                            children: [start, const SizedBox(height: 10), end],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: start),
                            const SizedBox(width: 10),
                            Expanded(child: end),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => setState(() => _billable = !_billable),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SolidCheckbox(
                              value: _billable,
                              onChanged: (value) =>
                                  setState(() => _billable = value),
                            ),
                            const SizedBox(width: 9),
                            Text(
                              'Billable',
                              style: TextStyle(
                                color: p.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Apply this project’s billable rate',
                              style: TextStyle(
                                color: p.textTertiary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.store.tags.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        'Tags',
                        style: TextStyle(
                          color: p.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final tag in widget.store.tags)
                            _TagChoice(
                              label: tag.name,
                              selected: _tagIds.contains(tag.id),
                              onTap: () {
                                setState(() {
                                  if (!_tagIds.add(tag.id)) {
                                    _tagIds.remove(tag.id);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(color: p.danger, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: p.cardBorder),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GhostActionButton(
                    label: 'Cancel',
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 6),
                  PrimaryActionButton(
                    label: _saving ? 'Saving…' : 'Save',
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorDateField extends StatelessWidget {
  const _EditorDateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: p.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: p.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: BorderSide(color: p.inputBorder),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: onTap,
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: p.textTertiary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${formatShortDate(value)} · ${formatClock(value)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.textPrimary,
                          fontSize: 13,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TagChoice extends StatelessWidget {
  const _TagChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Material(
      color: selected ? p.tertiary : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: p.inputBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 12, color: p.textPrimary),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
