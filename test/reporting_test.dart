import 'package:flutter_test/flutter_test.dart';
import 'package:solidtime_native/domain/reporting.dart';
import 'package:solidtime_native/models.dart';

void main() {
  group('ReportCalculator', () {
    final organization = Organization(
      id: 'org',
      name: 'Test',
      currency: 'EUR',
      billableRate: 1000,
    );
    final clients = const [
      ClientItem(id: 'br', name: 'BR ELECTRIMEK'),
      ClientItem(id: 'nelu', name: 'Nelu'),
    ];
    final projects = const [
      ProjectItem(
        id: 'br-project',
        name: 'BR ELECTRIMEK',
        color: '#38BDF8',
        clientId: 'br',
        billableRate: 1900,
        isBillable: true,
      ),
      ProjectItem(
        id: 'nelu-project',
        name: 'Nelu',
        color: '#34D399',
        clientId: 'nelu',
        billableRate: 1800,
        isBillable: true,
      ),
    ];

    test('groups billable value by client and excludes breaks', () {
      final start = DateTime.utc(2026, 12, 1, 8);
      final entries = [
        TimeEntryModel(
          id: '1',
          userId: 'user',
          organizationId: 'org',
          projectId: 'br-project',
          billable: true,
          start: start,
          end: start.add(const Duration(hours: 10)),
        ),
        TimeEntryModel(
          id: '2',
          userId: 'user',
          organizationId: 'org',
          projectId: 'nelu-project',
          billable: true,
          start: start.add(const Duration(days: 1)),
          end: start.add(const Duration(days: 1, hours: 8)),
        ),
        TimeEntryModel(
          id: 'break',
          userId: 'user',
          organizationId: 'org',
          type: 'break',
          start: start,
          end: start.add(const Duration(hours: 1)),
        ),
        TimeEntryModel(
          id: 'running',
          userId: 'user',
          organizationId: 'org',
          projectId: 'br-project',
          billable: true,
          start: start,
        ),
      ];

      final report = ReportCalculator.calculate(
        entries: entries,
        projects: projects,
        clients: clients,
        organization: organization,
        start: DateTime.utc(2026, 11, 30),
        end: DateTime.utc(2026, 12, 3),
      );

      expect(report.totalSeconds, const Duration(hours: 18).inSeconds);
      expect(report.billableSeconds, const Duration(hours: 18).inSeconds);
      expect(report.costCents, 33400);
      expect(report.byClient.first.label, 'BR ELECTRIMEK');
      expect(report.byClient.first.costCents, 19000);
      expect(report.byClient.last.label, 'Nelu');
      expect(report.byClient.last.costCents, 14400);
    });

    test('filters by client', () {
      final start = DateTime.utc(2026, 12, 1);
      final report = ReportCalculator.calculate(
        entries: [
          TimeEntryModel(
            id: '1',
            userId: 'user',
            organizationId: 'org',
            projectId: 'br-project',
            billable: true,
            start: start,
            end: start.add(const Duration(hours: 1)),
          ),
        ],
        projects: projects,
        clients: clients,
        organization: organization,
        start: DateTime.utc(2026, 11, 30),
        end: DateTime.utc(2026, 12, 2),
        clientId: 'nelu',
      );

      expect(report.totalSeconds, 0);
      expect(report.costCents, 0);
    });
  });
}
