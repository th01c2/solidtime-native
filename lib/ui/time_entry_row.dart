import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models.dart';
import '../store.dart';
import 'common.dart';

/// Native port of `packages/ui/src/TimeEntry/TimeEntryRow.vue`.
class SolidTimeEntryRow extends StatelessWidget {
  const SolidTimeEntryRow({
    super.key,
    required this.store,
    required this.entry,
    this.selected = false,
    this.showDate = false,
    this.showMember = false,
    this.isReport = false,
    this.durationSecondsOverride,
    this.onSelected,
    this.onEdit,
    this.onDelete,
    this.onContinue,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final bool selected;
  final bool showDate;
  final bool showMember;
  final bool isReport;
  final int? durationSecondsOverride;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rowBackground = dark ? p.background : p.card;
    return Container(
      decoration: BoxDecoration(
        color: rowBackground,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: MainContainer(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 900) {
              return _desktopRow(context);
            }
            return _mobileRow(context);
          },
        ),
      ),
    );
  }

  Widget _desktopRow(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          SolidCheckbox(
            value: selected,
            onChanged: (value) => onSelected?.call(value),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _Description(entry: entry, onTap: onEdit),
          ),
          const SizedBox(width: 16),
          _ProjectTaskClientBadge(store: store, entry: entry, onTap: onEdit),
          const Spacer(),
          if (showMember) ...[
            _MemberName(store: store, userId: entry.userId),
            const SizedBox(width: 16),
          ],
          _TagTrigger(store: store, entry: entry),
          const SizedBox(width: 4),
          Opacity(
            opacity: 0.5,
            child: SolidIconButton(
              tooltip: entry.billable ? 'Billable' : 'Non Billable',
              icon: entry.billable
                  ? Icons.verified_rounded
                  : Icons.verified_outlined,
              color: entry.billable ? p.accent : p.textQuaternary,
              size: 32,
              iconSize: 20,
              onPressed: onEdit ?? () {},
            ),
          ),
          const SizedBox(width: 4),
          _RangeTrigger(store: store, entry: entry, onTap: onEdit),
          const SizedBox(width: 8),
          _DurationText(
            entry: entry,
            isReport: isReport,
            secondsOverride: durationSecondsOverride,
            onTap: onEdit,
          ),
          const SizedBox(width: 4),
          if (onContinue != null)
            Opacity(
              opacity: 0.6,
              child: SolidIconButton(
                tooltip: 'Continue',
                icon: Icons.play_arrow_rounded,
                color: p.textTertiary,
                size: 32,
                iconSize: 18,
                onPressed: onContinue,
              ),
            ),
          _MoreOptions(onEdit: onEdit, onDelete: onDelete),
        ],
      ),
    );
  }

  Widget _mobileRow(BuildContext context) {
    final p = SolidPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Description(entry: entry, onTap: onEdit),
              ),
              const SizedBox(width: 8),
              _DurationText(
                entry: entry,
                isReport: isReport,
                secondsOverride: durationSecondsOverride,
                onTap: onEdit,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _ProjectTaskClientBadge(
                store: store,
                entry: entry,
                onTap: onEdit,
              ),
              const Spacer(),
              _TagTrigger(store: store, entry: entry, compact: true),
              Opacity(
                opacity: 0.5,
                child: SolidIconButton(
                  tooltip: entry.billable ? 'Billable' : 'Non Billable',
                  icon: entry.billable
                      ? Icons.verified_rounded
                      : Icons.verified_outlined,
                  color: entry.billable ? p.accent : p.textQuaternary,
                  size: 28,
                  iconSize: 17,
                  onPressed: onEdit ?? () {},
                ),
              ),
              if (onContinue != null)
                SolidIconButton(
                  tooltip: 'Continue',
                  icon: Icons.play_arrow_rounded,
                  color: p.textTertiary,
                  size: 28,
                  iconSize: 17,
                  onPressed: onContinue,
                ),
              _MoreOptions(onEdit: onEdit, onDelete: onDelete),
            ],
          ),
        ],
      ),
    );
  }
}

class _Description extends StatelessWidget {
  const _Description({required this.entry, required this.onTap});

  final TimeEntryModel entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 4, top: 4, bottom: 4),
        child: Text(
          entry.description.isEmpty ? 'Add a description' : entry.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: entry.description.isEmpty ? p.textSecondary : p.textPrimary,
            fontSize: 13,
            height: 16 / 13,
          ),
        ),
      ),
    );
  }
}

class _ProjectTaskClientBadge extends StatelessWidget {
  const _ProjectTaskClientBadge({
    required this.store,
    required this.entry,
    required this.onTap,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final project = store.projectById(entry.projectId);
    final taskMatches = store.tasks
        .where((task) => task.id == entry.taskId)
        .toList(growable: false);
    final client = store.clientById(project?.clientId);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        hoverColor: p.tertiary,
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: _projectColor(project?.color, p),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    project?.name ?? 'No Project',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (taskMatches.isNotEmpty) ...[
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 13,
                    color: p.textPrimary,
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Text(
                      taskMatches.first.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
                if (client != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '•',
                    style: TextStyle(color: p.textTertiary, fontSize: 12),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Text(
                      client.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textTertiary, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _projectColor(String? value, SolidPalette p) {
    if (value == null) return p.textTertiary;
    final parsed = int.tryParse(value.replaceFirst('#', ''), radix: 16);
    return parsed == null ? p.textTertiary : Color(parsed | 0xFF000000);
  }
}

class _MemberName extends StatelessWidget {
  const _MemberName({required this.store, required this.userId});

  final AppStore store;
  final String userId;

  @override
  Widget build(BuildContext context) {
    final matches = store.members
        .where((member) => member.userId == userId)
        .toList(growable: false);
    final name = matches.isNotEmpty
        ? matches.first.name
        : store.user?.id == userId
        ? store.user?.name ?? ''
        : '';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        name,
        style: TextStyle(
          color: SolidPalette.of(context).textPrimary,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _TagTrigger extends StatelessWidget {
  const _TagTrigger({
    required this.store,
    required this.entry,
    this.compact = false,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final names = store.tags
        .where((tag) => entry.tags.contains(tag.id))
        .map((tag) => tag.name)
        .toList(growable: false);
    final label = compact && names.isNotEmpty
        ? names.length == 1
              ? '1 tag'
              : '${names.length} tags'
        : names.length >= 3
        ? '${names.first} + ${names.length - 1} more'
        : names.join(', ');
    final showText = label.isNotEmpty && !(compact && names.isEmpty);
    final trigger = SizedBox(
      height: compact ? 28 : 32,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 4 : 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.sell_outlined,
              size: compact ? 17 : 20,
              color: p.textTertiary,
            ),
            if (showText) ...[
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 130),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.textPrimary,
                    fontSize: compact ? 12 : 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    return Tooltip(
      message: label.isEmpty ? 'Tags' : label,
      child: compact ? trigger : Opacity(opacity: 0.5, child: trigger),
    );
  }
}

class _RangeTrigger extends StatelessWidget {
  const _RangeTrigger({
    required this.store,
    required this.entry,
    required this.onTap,
  });

  final AppStore store;
  final TimeEntryModel entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final end = entry.end == null ? '...' : formatClock(entry.end!);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        hoverColor: p.card,
        child: SizedBox(
          width: 100,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${formatClock(entry.start)} - $end',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textSecondary,
                    fontSize: 13,
                    height: 16 / 13,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  formatOrganizationDate(
                    entry.start,
                    store.organization?.dateFormat,
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: p.textTertiary,
                    fontSize: 12,
                    height: 16 / 12,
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

class _DurationText extends StatelessWidget {
  const _DurationText({
    required this.entry,
    required this.isReport,
    required this.onTap,
    this.secondsOverride,
  });

  final TimeEntryModel entry;
  final bool isReport;
  final VoidCallback? onTap;
  final int? secondsOverride;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    final seconds = secondsOverride ?? entry.durationSeconds();
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 80,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Text(
              isReport
                  ? formatReportingDuration(seconds)
                  : formatHumanDuration(seconds),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: p.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreOptions extends StatelessWidget {
  const _MoreOptions({required this.onEdit, required this.onDelete});

  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = SolidPalette.of(context);
    return PopupMenuButton<String>(
      tooltip: 'More options',
      padding: EdgeInsets.zero,
      icon: Icon(Icons.more_vert_rounded, size: 18, color: p.textTertiary),
      onSelected: (value) {
        if (value == 'edit') onEdit?.call();
        if (value == 'delete') onDelete?.call();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'edit',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 16, color: p.textTertiary),
              const SizedBox(width: 9),
              const Text('Edit'),
            ],
          ),
        ),
        const PopupMenuDivider(height: 8),
        PopupMenuItem(
          value: 'delete',
          height: 36,
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 16, color: p.danger),
              const SizedBox(width: 9),
              Text('Delete', style: TextStyle(color: p.danger)),
            ],
          ),
        ),
      ],
    );
  }
}
