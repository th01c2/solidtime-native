import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';
import 'screens/time_entry_editor.dart';

/// Native port of `Components/TimeTracker.vue`.
class SolidTimeTracker extends StatefulWidget {
  const SolidTimeTracker({super.key, required this.store});

  final AppStore store;

  @override
  State<SolidTimeTracker> createState() => _SolidTimeTrackerState();
}

class _SolidTimeTrackerState extends State<SolidTimeTracker> {
  final _description = TextEditingController();
  String? _projectId;
  String? _taskId;
  bool _billable = false;
  Set<String> _tagIds = <String>{};
  String? _syncedActiveId;
  bool _simpleMode = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncFromActive();
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  void _syncFromActive() {
    final active = widget.store.activeTimeEntry;
    if (active?.id == _syncedActiveId) return;
    _syncedActiveId = active?.id;
    if (active == null) return;
    _description.text = active.description;
    _projectId = active.projectId;
    _taskId = active.taskId;
    _billable = active.billable;
    _tagIds = {...active.tags};
  }

  void _selectProject(String? value) {
    setState(() {
      _projectId = value;
      _taskId = null;
      final project = value == null ? null : widget.store.projectById(value);
      _billable = project?.isBillable ?? false;
    });
  }

  Future<void> _toggleTimer() async {
    final store = widget.store;
    if (store.loading) return;
    if (store.activeTimeEntry != null) {
      await store.stopTimer();
      return;
    }
    await store.startTimer(
      description: _description.text.trim(),
      projectId: _projectId,
      taskId: _taskId,
      billable:
          _billable ||
          (widget.store.projectById(_projectId)?.isBillable ?? false),
      tagIds: _tagIds.toList(growable: false),
    );
  }

  Future<void> _pickTags() async {
    final tags = widget.store.tags;
    if (tags.isEmpty) return;
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => _TagPickerDialog(tags: tags, selected: _tagIds),
    );
    if (result != null && mounted) {
      setState(() => _tagIds = result);
    }
  }

  Future<void> _openManualEntry() async {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    await showTimeEntryEditor(
      context,
      widget.store,
      initialStart: end.subtract(const Duration(hours: 1)),
      initialEnd: end,
    );
  }

  Future<void> _discardActiveTimer() async {
    final active = widget.store.activeTimeEntry;
    if (active != null) {
      await widget.store.deleteTimeEntry(active);
    }
  }

  @override
  Widget build(BuildContext context) {
    _syncFromActive();
    final store = widget.store;
    final p = SolidPalette.of(context);
    final active = store.activeTimeEntry;
    final project = store.projectById(_projectId);
    final tasks = store.tasks
        .where((task) => task.projectId == _projectId && !task.isDone)
        .toList(growable: false);
    final taskMatches = tasks
        .where((item) => item.id == _taskId)
        .toList(growable: false);
    final task = taskMatches.isEmpty ? null : taskMatches.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SolidCardTitle(title: 'Time Tracker', icon: Icons.access_time_filled),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final projectControl = _TrackerProjectMenu(
              project: project,
              projects: store.projects
                  .where((item) => !item.isArchived)
                  .toList(growable: false),
              onSelected: _selectProject,
              compact: !wide,
            );
            final taskControl = tasks.isEmpty
                ? const SizedBox.shrink()
                : _TrackerTaskMenu(
                    task: task,
                    tasks: tasks,
                    onSelected: (value) => setState(() => _taskId = value),
                    compact: !wide,
                  );
            final actionControls = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SolidIconButton(
                  tooltip: _tagIds.isEmpty
                      ? 'Tags'
                      : 'Tags (${_tagIds.length})',
                  icon: _tagIds.isEmpty
                      ? Icons.sell_outlined
                      : Icons.sell_rounded,
                  color: _tagIds.isEmpty ? p.textQuaternary : p.textPrimary,
                  size: wide ? 34 : 30,
                  iconSize: wide ? 17 : 15,
                  onPressed: _pickTags,
                ),
                SolidIconButton(
                  tooltip: _billable ? 'Billable' : 'Non Billable',
                  icon: _billable
                      ? Icons.verified_rounded
                      : Icons.verified_outlined,
                  color: _billable ? p.accent : p.textQuaternary,
                  size: wide ? 34 : 30,
                  iconSize: wide ? 17 : 15,
                  onPressed: () => setState(() => _billable = !_billable),
                ),
              ],
            );

            final entryInput = TextField(
              controller: _description,
              enabled: active == null,
              maxLines: 1,
              onSubmitted: (_) => _toggleTimer(),
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
              decoration: InputDecoration(
                hintText: 'What are you working on?',
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                constraints: const BoxConstraints(minHeight: 40),
              ),
            );

            final cardBody = wide
                ? Row(
                    children: [
                      Expanded(child: entryInput),
                      if (!_simpleMode) ...[
                        projectControl,
                        if (tasks.isNotEmpty) taskControl,
                        actionControls,
                      ],
                      _TrackerDuration(entry: active),
                    ],
                  )
                : _simpleMode
                ? Row(
                    children: [
                      Expanded(child: entryInput),
                      _TrackerDuration(entry: active),
                    ],
                  )
                : Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: entryInput),
                          _TrackerDuration(entry: active),
                        ],
                      ),
                      Divider(height: 1, color: p.border),
                      SizedBox(
                        height: 42,
                        child: Row(
                          children: [
                            const SizedBox(width: 8),
                            projectControl,
                            if (tasks.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              taskControl,
                            ],
                            const Spacer(),
                            actionControls,
                            const SizedBox(width: 4),
                          ],
                        ),
                      ),
                    ],
                  );

            final trackerCard = SurfaceCard(
              padding: EdgeInsets.zero,
              shadow: true,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: wide || _simpleMode ? 40 : 82,
                ),
                child: cardBody,
              ),
            );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: trackerCard),
                const SizedBox(width: 12),
                _LargeTrackerButton(
                  active: active != null,
                  onPressed: store.loading ? null : _toggleTimer,
                ),
                const SizedBox(width: 12),
                _TrackerMoreOptionsMenu(
                  hasActiveTimer: active != null,
                  simpleMode: _simpleMode,
                  onManualEntry: _openManualEntry,
                  onToggleMode: () =>
                      setState(() => _simpleMode = !_simpleMode),
                  onDiscard: _discardActiveTimer,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TrackerProjectMenu extends StatelessWidget {
  const _TrackerProjectMenu({
    required this.project,
    required this.projects,
    required this.onSelected,
    this.compact = false,
  });

  final ProjectItem? project;
  final List<ProjectItem> projects;
  final ValueChanged<String?> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String?>(
      tooltip: 'Project',
      offset: const Offset(0, 38),
      onSelected: (value) => onSelected(value == '__none__' ? null : value),
      itemBuilder: (_) => [
        PopupMenuItem<String?>(
          value: '__none__',
          height: 34,
          child: Row(
            children: [
              Icon(
                Icons.remove_circle_outline_rounded,
                size: 16,
                color: p.textTertiary,
              ),
              const SizedBox(width: 8),
              const Text('No Project'),
            ],
          ),
        ),
        for (final item in projects)
          PopupMenuItem<String?>(
            value: item.id,
            height: 34,
            child: Row(
              children: [
                ProjectDot(color: item.color, size: 9),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        width: compact ? 98 : 132,
        height: 34,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          border: Border.all(color: p.inputBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            if (project != null)
              ProjectDot(color: project!.color, size: 9)
            else
              Icon(Icons.folder_outlined, size: 15, color: p.textQuaternary),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                project?.name ?? 'No Project',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: project == null ? p.textSecondary : p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: p.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackerTaskMenu extends StatelessWidget {
  const _TrackerTaskMenu({
    required this.task,
    required this.tasks,
    required this.onSelected,
    this.compact = false,
  });

  final TaskItem? task;
  final List<TaskItem> tasks;
  final ValueChanged<String?> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String?>(
      tooltip: 'Task',
      offset: const Offset(0, 38),
      onSelected: (value) => onSelected(value == '__none__' ? null : value),
      itemBuilder: (_) => [
        const PopupMenuItem<String?>(
          value: '__none__',
          height: 34,
          child: Row(
            children: [
              SizedBox(width: 16),
              SizedBox(width: 8),
              Text('No Task'),
            ],
          ),
        ),
        for (final item in tasks)
          PopupMenuItem<String?>(
            value: item.id,
            height: 34,
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 15,
                  color: p.textTertiary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        width: compact ? 98 : 120,
        height: 34,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          border: Border.all(color: p.inputBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 14,
              color: p.textQuaternary,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                task?.name ?? 'No Task',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: task == null ? p.textSecondary : p.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: p.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackerDuration extends StatefulWidget {
  const _TrackerDuration({required this.entry});

  final TimeEntryModel? entry;

  @override
  State<_TrackerDuration> createState() => _TrackerDurationState();
}

class _TrackerDurationState extends State<_TrackerDuration> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.entry?.isRunning == true) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final duration = widget.entry?.durationSeconds() ?? 0;
    return SizedBox(
      width: 116,
      height: 40,
      child: Center(
        child: Text(
          formatDuration(duration),
          style: TextStyle(
            color: widget.entry == null ? p.textQuaternary : p.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

class _LargeTrackerButton extends StatelessWidget {
  const _LargeTrackerButton({required this.active, required this.onPressed});

  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final background = active
        ? const Color(0xCCF87171)
        : const Color(0xB37DD3FC);
    return Material(
      color: background,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        hoverColor: active ? const Color(0xFFEF4444) : const Color(0xCC38BDF8),
        child: SizedBox.square(
          dimension: 44,
          child: Icon(
            active ? Icons.stop_rounded : Icons.play_arrow_rounded,
            size: 20,
            color: active ? Colors.white : p.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _TrackerMoreOptionsMenu extends StatelessWidget {
  const _TrackerMoreOptionsMenu({
    required this.hasActiveTimer,
    required this.simpleMode,
    required this.onManualEntry,
    required this.onToggleMode,
    required this.onDiscard,
  });

  final bool hasActiveTimer;
  final bool simpleMode;
  final VoidCallback onManualEntry;
  final VoidCallback onToggleMode;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: 'Time entry actions',
      offset: const Offset(0, 38),
      constraints: const BoxConstraints(minWidth: 150),
      onSelected: (value) {
        switch (value) {
          case 'manual':
            onManualEntry();
          case 'mode':
            onToggleMode();
          case 'discard':
            onDiscard();
        }
      },
      itemBuilder: (_) => [
        _menuItem(
          context,
          value: 'manual',
          icon: Icons.add_rounded,
          label: 'Manual time entry',
        ),
        _menuItem(
          context,
          value: 'mode',
          icon: Icons.access_time_filled,
          label: simpleMode
              ? 'Switch to project mode'
              : 'Switch to simple mode',
        ),
        if (hasActiveTimer) ...[
          const PopupMenuDivider(height: 8),
          _menuItem(
            context,
            value: 'discard',
            icon: Icons.close_rounded,
            label: 'Discard',
            destructive: true,
          ),
        ],
      ],
      child: SizedBox.square(
        dimension: 32,
        child: Icon(
          Icons.more_vert_rounded,
          size: 20,
          color: p.textSecondary.withValues(alpha: 0.72),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    BuildContext context, {
    required String value,
    required IconData icon,
    required String label,
    bool destructive = false,
  }) {
    final p = SolidPalette.of(context);
    final color = destructive ? p.danger : p.textPrimary;
    return PopupMenuItem<String>(
      value: value,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: destructive ? p.danger : p.textTertiary),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _TagPickerDialog extends StatefulWidget {
  const _TagPickerDialog({required this.tags, required this.selected});

  final List<TagItem> tags;
  final Set<String> selected;

  @override
  State<_TagPickerDialog> createState() => _TagPickerDialogState();
}

class _TagPickerDialogState extends State<_TagPickerDialog> {
  late final Set<String> _selected = {...widget.selected};

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tags',
                style: TextStyle(
                  color: p.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final tag in widget.tags)
                      InkWell(
                        onTap: () {
                          setState(() {
                            if (!_selected.add(tag.id)) {
                              _selected.remove(tag.id);
                            }
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            children: [
                              SolidCheckbox(
                                value: _selected.contains(tag.id),
                                onChanged: (value) {
                                  setState(() {
                                    if (value) {
                                      _selected.add(tag.id);
                                    } else {
                                      _selected.remove(tag.id);
                                    }
                                  });
                                },
                              ),
                              const SizedBox(width: 10),
                              Text(
                                tag.name,
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: PrimaryActionButton(
                  label: 'Apply',
                  compact: true,
                  onPressed: () => Navigator.of(context).pop(_selected),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
