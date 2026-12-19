class SolidtimeUser {
  const SolidtimeUser({
    required this.id,
    required this.name,
    required this.email,
    this.profilePhotoUrl = '',
    this.timezone = 'UTC',
    this.weekStart = 'monday',
  });

  final String id;
  final String name;
  final String email;
  final String profilePhotoUrl;
  final String timezone;
  final String weekStart;

  factory SolidtimeUser.fromJson(Map<String, dynamic> json) => SolidtimeUser(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    profilePhotoUrl: json['profile_photo_url'] as String? ?? '',
    timezone: json['timezone'] as String? ?? 'UTC',
    weekStart: json['week_start'] as String? ?? 'monday',
  );
}

class Organization {
  const Organization({
    required this.id,
    required this.name,
    required this.currency,
    this.billableRate,
    this.currencySymbol = '',
    this.currencyFormat = 'iso-code-after-with-space',
    this.numberFormat = 'point-comma',
    this.dateFormat = 'hyphen-separated-yyyy-mm-dd',
    this.breaksEnabled = false,
    this.preventOverlappingTimeEntries = false,
    this.canUseBillableRates = true,
  });

  final String id;
  final String name;
  final String currency;
  final int? billableRate;
  final String currencySymbol;
  final String currencyFormat;
  final String numberFormat;
  final String dateFormat;
  final bool breaksEnabled;
  final bool preventOverlappingTimeEntries;
  final bool canUseBillableRates;

  factory Organization.fromJson(Map<String, dynamic> json) {
    final currency = json['currency'] as String? ?? 'EUR';
    return Organization(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      currency: currency,
      billableRate: _intOrNull(json['billable_rate']),
      currencySymbol:
          json['currency_symbol'] as String? ??
          _fallbackCurrencySymbol(currency),
      currencyFormat:
          json['currency_format'] as String? ?? 'iso-code-after-with-space',
      numberFormat: json['number_format'] as String? ?? 'point-comma',
      dateFormat:
          json['date_format'] as String? ?? 'hyphen-separated-yyyy-mm-dd',
      breaksEnabled: json['breaks_enabled'] as bool? ?? false,
      preventOverlappingTimeEntries:
          json['prevent_overlapping_time_entries'] as bool? ?? false,
      canUseBillableRates: json['can_use_billable_rates'] as bool? ?? true,
    );
  }

  Organization copyWith({
    String? name,
    String? currency,
    int? billableRate,
    String? currencySymbol,
    String? currencyFormat,
    String? numberFormat,
    String? dateFormat,
    bool? breaksEnabled,
    bool? preventOverlappingTimeEntries,
    bool? canUseBillableRates,
  }) {
    return Organization(
      id: id,
      name: name ?? this.name,
      currency: currency ?? this.currency,
      billableRate: billableRate ?? this.billableRate,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      currencyFormat: currencyFormat ?? this.currencyFormat,
      numberFormat: numberFormat ?? this.numberFormat,
      dateFormat: dateFormat ?? this.dateFormat,
      breaksEnabled: breaksEnabled ?? this.breaksEnabled,
      preventOverlappingTimeEntries:
          preventOverlappingTimeEntries ?? this.preventOverlappingTimeEntries,
      canUseBillableRates: canUseBillableRates ?? this.canUseBillableRates,
    );
  }
}

String _fallbackCurrencySymbol(String currency) => switch (currency) {
  'EUR' => '€',
  'USD' => r'$',
  'GBP' => '£',
  'RON' => 'lei',
  _ => currency,
};

class Membership {
  const Membership({
    required this.id,
    required this.role,
    required this.organization,
  });

  final String id;
  final String role;
  final Organization organization;

  bool get canManage => role == 'owner' || role == 'admin' || role == 'manager';

  factory Membership.fromJson(Map<String, dynamic> json) => Membership(
    id: json['id'] as String,
    role: json['role'] as String? ?? 'employee',
    organization: Organization.fromJson(
      (json['organization'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{},
    ),
  );

  Membership withOrganization(Organization value) =>
      Membership(id: id, role: role, organization: value);
}

class ClientItem {
  const ClientItem({
    required this.id,
    required this.name,
    this.isArchived = false,
  });

  final String id;
  final String name;
  final bool isArchived;

  factory ClientItem.fromJson(Map<String, dynamic> json) => ClientItem(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    isArchived: json['is_archived'] as bool? ?? false,
  );

  ClientItem copyWith({String? name, bool? isArchived}) => ClientItem(
    id: id,
    name: name ?? this.name,
    isArchived: isArchived ?? this.isArchived,
  );
}

class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.name,
    required this.color,
    this.clientId,
    this.billableRate,
    this.isBillable = false,
    this.isArchived = false,
    this.isPublic = false,
    this.spentTime = 0,
  });

  final String id;
  final String name;
  final String color;
  final String? clientId;
  final int? billableRate;
  final bool isBillable;
  final bool isArchived;
  final bool isPublic;
  final int spentTime;

  factory ProjectItem.fromJson(Map<String, dynamic> json) => ProjectItem(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    color: json['color'] as String? ?? '#38bdf8',
    clientId: json['client_id'] as String?,
    billableRate: _intOrNull(json['billable_rate']),
    isBillable: json['is_billable'] as bool? ?? false,
    isArchived: json['is_archived'] as bool? ?? false,
    isPublic: json['is_public'] as bool? ?? false,
    spentTime: _intOrZero(json['spent_time']),
  );

  ProjectItem copyWith({
    String? name,
    String? color,
    String? clientId,
    bool clearClient = false,
    int? billableRate,
    bool clearBillableRate = false,
    bool? isBillable,
    bool? isArchived,
    bool? isPublic,
    int? spentTime,
  }) => ProjectItem(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    clientId: clearClient ? null : clientId ?? this.clientId,
    billableRate: clearBillableRate ? null : billableRate ?? this.billableRate,
    isBillable: isBillable ?? this.isBillable,
    isArchived: isArchived ?? this.isArchived,
    isPublic: isPublic ?? this.isPublic,
    spentTime: spentTime ?? this.spentTime,
  );
}

class TagItem {
  const TagItem({required this.id, required this.name});

  final String id;
  final String name;

  factory TagItem.fromJson(Map<String, dynamic> json) =>
      TagItem(id: json['id'] as String, name: json['name'] as String? ?? '');

  TagItem copyWith({String? name}) => TagItem(id: id, name: name ?? this.name);
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.name,
    this.projectId,
    this.isDone = false,
  });

  final String id;
  final String name;
  final String? projectId;
  final bool isDone;

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    projectId: json['project_id'] as String?,
    isDone: json['is_done'] as bool? ?? false,
  );
}

class OrganizationMember {
  const OrganizationMember({
    required this.id,
    required this.userId,
    required this.name,
    this.email = '',
    this.role = '',
  });

  final String id;
  final String userId;
  final String name;
  final String email;
  final String role;

  factory OrganizationMember.fromJson(Map<String, dynamic> json) =>
      OrganizationMember(
        id: json['id'] as String,
        userId: json['user_id'] as String? ?? '',
        name:
            json['name'] as String? ??
            ((json['user'] as Map?)?['name'] as String?) ??
            '',
        email:
            json['email'] as String? ??
            ((json['user'] as Map?)?['email'] as String?) ??
            '',
        role: json['role'] as String? ?? '',
      );
}

class OrganizationInvitation {
  const OrganizationInvitation({
    required this.id,
    required this.email,
    required this.role,
  });

  final String id;
  final String email;
  final String role;

  factory OrganizationInvitation.fromJson(Map<String, dynamic> json) =>
      OrganizationInvitation(
        id: json['id'] as String,
        email: json['email'] as String? ?? '',
        role: json['role'] as String? ?? '',
      );
}

class TimeEntryModel {
  const TimeEntryModel({
    required this.id,
    required this.userId,
    required this.organizationId,
    required this.start,
    this.end,
    this.description = '',
    this.projectId,
    this.taskId,
    this.tags = const <String>[],
    this.billable = false,
    this.type = 'work',
    this.isImported = false,
  });

  final String id;
  final String userId;
  final String organizationId;
  final DateTime start;
  final DateTime? end;
  final String description;
  final String? projectId;
  final String? taskId;
  final List<String> tags;
  final bool billable;
  final String type;
  final bool isImported;

  bool get isRunning => end == null;
  bool get isBreak => type == 'break';

  int durationSeconds([DateTime? now]) {
    final effectiveEnd = end ?? now ?? DateTime.now().toUtc();
    return effectiveEnd
        .difference(start)
        .inSeconds
        .clamp(0, 2147483647)
        .toInt();
  }

  factory TimeEntryModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'] as List? ?? const <dynamic>[];
    return TimeEntryModel(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      organizationId: json['organization_id'] as String? ?? '',
      start: DateTime.parse(json['start'] as String).toUtc(),
      end: json['end'] == null
          ? null
          : DateTime.parse(json['end'] as String).toUtc(),
      description: json['description'] as String? ?? '',
      projectId: json['project_id'] as String?,
      taskId: json['task_id'] as String?,
      tags: rawTags
          .map((tag) {
            if (tag is String) return tag;
            if (tag is Map && tag['id'] is String) return tag['id'] as String;
            return '';
          })
          .where((tag) => tag.isNotEmpty)
          .toList(growable: false),
      billable: json['billable'] as bool? ?? false,
      type: json['type'] as String? ?? 'work',
      isImported: json['is_imported'] as bool? ?? false,
    );
  }
}

class CatalogData {
  const CatalogData({
    required this.clients,
    required this.projects,
    required this.tags,
    required this.members,
  });

  final List<ClientItem> clients;
  final List<ProjectItem> projects;
  final List<TagItem> tags;
  final List<OrganizationMember> members;
}

class ReportGroup {
  const ReportGroup({
    required this.label,
    required this.seconds,
    required this.costCents,
    this.color,
  });

  final String label;
  final int seconds;
  final int costCents;
  final String? color;
}

class ReportSummary {
  const ReportSummary({
    required this.totalSeconds,
    required this.billableSeconds,
    required this.costCents,
    required this.byClient,
    required this.byDay,
  });

  final int totalSeconds;
  final int billableSeconds;
  final int costCents;
  final List<ReportGroup> byClient;
  final List<ReportGroup> byDay;
}

class SavedReport {
  const SavedReport({
    required this.id,
    required this.name,
    this.description = '',
    this.isPublic = false,
    this.shareableLink,
    this.publicUntil,
    this.createdAt,
  });

  final String id;
  final String name;
  final String description;
  final bool isPublic;
  final String? shareableLink;
  final DateTime? publicUntil;
  final DateTime? createdAt;

  factory SavedReport.fromJson(Map<String, dynamic> json) => SavedReport(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    isPublic: json['is_public'] as bool? ?? false,
    shareableLink: json['shareable_link'] as String?,
    publicUntil: json['public_until'] == null
        ? null
        : DateTime.tryParse(json['public_until'] as String),
    createdAt: json['created_at'] == null
        ? null
        : DateTime.tryParse(json['created_at'] as String),
  );
}

int? _intOrNull(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

int _intOrZero(Object? value) => _intOrNull(value) ?? 0;
