import '../core/formatters.dart';
import '../models.dart';

class ReportCalculator {
  static ReportSummary calculate({
    required List<TimeEntryModel> entries,
    required List<ProjectItem> projects,
    required List<ClientItem> clients,
    required Organization organization,
    required DateTime start,
    required DateTime end,
    String? clientId,
    int Function(TimeEntryModel entry)? durationForEntry,
  }) {
    final projectsById = {for (final project in projects) project.id: project};
    final clientsById = {for (final client in clients) client.id: client};
    final totals = <String, _MutableTotal>{};
    final daily = <String, _MutableTotal>{};
    var totalSeconds = 0;
    var billableSeconds = 0;
    var totalCost = 0;

    for (final entry in entries) {
      if (entry.isBreak || entry.isRunning) continue;
      final localStart = entry.start.toLocal();
      if (localStart.isBefore(start) || localStart.isAfter(end)) continue;
      final project = entry.projectId == null
          ? null
          : projectsById[entry.projectId];
      final resolvedClientId = project?.clientId;
      if (clientId != null && resolvedClientId != clientId) continue;

      final seconds = durationForEntry?.call(entry) ?? entry.durationSeconds();
      totalSeconds += seconds;
      if (entry.billable) billableSeconds += seconds;

      final rate = entry.billable
          ? (project?.billableRate ?? organization.billableRate ?? 0)
          : 0;
      final cost = rate == 0 ? 0 : (seconds * rate / 3600).round();
      totalCost += cost;

      final clientName = resolvedClientId == null
          ? 'No client'
          : clientsById[resolvedClientId]?.name ?? 'Unknown client';
      totals
          .putIfAbsent(clientName, () => _MutableTotal(color: project?.color))
          .add(seconds, cost);

      final dayLabel = formatShortDate(entry.start);
      daily.putIfAbsent(dayLabel, _MutableTotal.new).add(seconds, cost);
    }

    final byClient =
        totals.entries
            .map(
              (entry) => ReportGroup(
                label: entry.key,
                seconds: entry.value.seconds,
                costCents: entry.value.costCents,
                color: entry.value.color,
              ),
            )
            .toList(growable: false)
          ..sort((a, b) => b.seconds.compareTo(a.seconds));
    final byDay = daily.entries
        .map(
          (entry) => ReportGroup(
            label: entry.key,
            seconds: entry.value.seconds,
            costCents: entry.value.costCents,
          ),
        )
        .toList(growable: false);

    return ReportSummary(
      totalSeconds: totalSeconds,
      billableSeconds: billableSeconds,
      costCents: totalCost,
      byClient: byClient,
      byDay: byDay,
    );
  }
}

class _MutableTotal {
  _MutableTotal({this.color});

  final String? color;
  int seconds = 0;
  int costCents = 0;

  void add(int addSeconds, int addCost) {
    seconds += addSeconds;
    costCents += addCost;
  }
}
