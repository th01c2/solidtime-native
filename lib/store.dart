import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import 'core/formatters.dart';
import 'data/credential_store.dart';
import 'data/solidtime_api.dart';
import 'domain/reporting.dart';
import 'models.dart';

enum AppDestination {
  dashboard,
  time,
  calendar,
  timesheet,
  reporting,
  reportingDetailed,
  reportingShared,
  projects,
  clients,
  members,
  tags,
  importExport,
  settings,
}

class AppStore extends ChangeNotifier {
  AppStore._(
    this._credentials,
    this._api,
    this._endpoint,
    this._clientId,
    this._themeMode,
  );

  final CredentialStore _credentials;
  final SolidtimeApi _api;

  String _endpoint;
  String _clientId;
  String _themeMode;
  String? _accessToken;
  String? _refreshToken;
  String? _errorMessage;
  String? _statusMessage;
  SolidtimeUser? _user;
  List<Membership> _memberships = const <Membership>[];
  Membership? _currentMembership;
  List<ClientItem> _clients = const <ClientItem>[];
  List<ProjectItem> _projects = const <ProjectItem>[];
  List<TagItem> _tags = const <TagItem>[];
  List<TaskItem> _tasks = const <TaskItem>[];
  List<OrganizationMember> _members = const <OrganizationMember>[];
  List<OrganizationInvitation> _invitations = const <OrganizationInvitation>[];
  List<TimeEntryModel> _timeEntries = const <TimeEntryModel>[];
  List<SavedReport> _reports = const <SavedReport>[];
  bool _reportsLoading = false;
  bool _reportsLoaded = false;
  bool _invitationsLoading = false;
  bool _invitationsLoaded = false;
  TimeEntryModel? _activeTimeEntry;
  AppDestination _destination = AppDestination.dashboard;
  bool _initialized = false;
  bool _loading = false;
  bool _authenticating = false;
  String? _pendingOAuthState;

  static Future<AppStore> create() async {
    final credentials = CredentialStore();
    final api = SolidtimeApi();
    final endpoint = await credentials.readEndpoint();
    final clientId = await credentials.readClientId();
    final themeMode = await credentials.readThemeMode();
    final store = AppStore._(credentials, api, endpoint, clientId, themeMode);
    await store._initialize();
    return store;
  }

  bool get initialized => _initialized;
  bool get loading => _loading;
  bool get authenticating => _authenticating;
  bool get authenticated => _accessToken != null && _accessToken!.isNotEmpty;
  String get endpoint => _endpoint;
  String get clientId => _clientId;
  String get themeMode => _themeMode;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  SolidtimeUser? get user => _user;
  List<Membership> get memberships => _memberships;
  Membership? get currentMembership => _currentMembership;
  Organization? get organization => _currentMembership?.organization;
  List<ClientItem> get clients => _clients;
  List<ProjectItem> get projects => _projects;
  List<TagItem> get tags => _tags;
  List<TaskItem> get tasks => _tasks;
  List<OrganizationMember> get members => _members;
  List<OrganizationInvitation> get invitations => _invitations;
  List<TimeEntryModel> get timeEntries => _timeEntries;
  List<SavedReport> get reports => _reports;
  bool get reportsLoading => _reportsLoading;
  bool get reportsLoaded => _reportsLoaded;
  bool get invitationsLoading => _invitationsLoading;
  bool get invitationsLoaded => _invitationsLoaded;
  TimeEntryModel? get activeTimeEntry => _activeTimeEntry;
  AppDestination get destination => _destination;

  bool get use24HourFormat => true;

  Future<void> _initialize() async {
    try {
      final session = await _credentials.readSession();
      if (session.isAuthenticated) {
        _accessToken = session.accessToken;
        _refreshToken = session.refreshToken;
        await _loadSessionData();
      }
    } catch (error) {
      _errorMessage = 'Could not restore the saved session: $error';
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  void selectDestination(AppDestination value) {
    if (_destination == value) return;
    _destination = value;
    notifyListeners();
  }

  void clearMessage() {
    if (_errorMessage == null && _statusMessage == null) return;
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
  }

  Future<void> saveConnectionSettings({
    required String endpoint,
    required String clientId,
  }) async {
    final cleanEndpoint = endpoint.trim().replaceFirst(RegExp(r'/+$'), '');
    final parsed = Uri.tryParse(cleanEndpoint);
    if (parsed == null ||
        !const {'http', 'https'}.contains(parsed.scheme) ||
        parsed.host.isEmpty) {
      _setError('Enter a full http:// or https:// server URL.');
      return;
    }
    final changed = cleanEndpoint != _endpoint || clientId.trim() != _clientId;
    _endpoint = cleanEndpoint;
    _clientId = clientId.trim();
    await _credentials.saveEndpoint(_endpoint);
    await _credentials.saveClientId(_clientId);
    if (changed && authenticated) {
      await logout();
    }
    _setStatus('Connection settings saved.');
  }

  Future<void> setThemeMode(String value) async {
    _themeMode = value;
    await _credentials.saveThemeMode(value);
    notifyListeners();
  }

  Future<void> beginLogin() async {
    if (_authenticating) return;
    try {
      _authenticating = true;
      _clearMessages(silent: true);
      notifyListeners();
      final pkce = OAuthPkce.create();
      _pendingOAuthState = pkce.state;
      await _credentials.savePkce(pkce.verifier, pkce.state);
      final uri = OAuthPkce.authorizationUri(
        endpoint: _endpoint,
        clientId: _clientId,
        request: pkce,
      );
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const ApiException('Could not open the system browser.');
      }
      _setStatus('Complete sign-in in your browser, then return to the app.');
    } catch (error) {
      _setError('Could not start login: $error');
    } finally {
      _authenticating = false;
      notifyListeners();
    }
  }

  Future<void> handleDeepLink(Uri uri) async {
    if (!const {'solidtime', 'solidtime-native'}.contains(uri.scheme) ||
        uri.host != 'oauth' ||
        uri.path != '/callback') {
      return;
    }
    final code = uri.queryParameters['code'];
    final state = uri.queryParameters['state'];
    final oauthError =
        uri.queryParameters['error_description'] ??
        uri.queryParameters['error'];
    if (oauthError != null) {
      _setError('Login was rejected: $oauthError');
      return;
    }
    if (code == null || state == null) {
      _setError('The OAuth callback did not include a code.');
      return;
    }

    try {
      _authenticating = true;
      _setStatus('Finishing sign-in…');
      final pkce = await _credentials.readPkce();
      final expectedState = _pendingOAuthState ?? pkce.state;
      if (expectedState == null || expectedState != state) {
        throw const ApiException('The OAuth state did not match.');
      }
      if (pkce.verifier == null || pkce.verifier!.isEmpty) {
        throw const ApiException('The PKCE verifier was not found.');
      }
      final tokens = await _api.exchangeAuthorizationCode(
        endpoint: _endpoint,
        clientId: _clientId,
        code: code,
        verifier: pkce.verifier!,
      );
      _accessToken = tokens.accessToken;
      _refreshToken = tokens.refreshToken;
      await _credentials.saveSession(tokens.accessToken, tokens.refreshToken);
      await _credentials.clearPkce();
      _pendingOAuthState = null;
      await _loadSessionData();
      _setStatus('Signed in.');
    } catch (error) {
      _setError('Could not finish login: $error');
    } finally {
      _authenticating = false;
      notifyListeners();
    }
  }

  Future<void> _loadSessionData() async {
    _loading = true;
    notifyListeners();
    try {
      final user = await _authorized(
        (token) => _api.currentUser(endpoint: _endpoint, accessToken: token),
      );
      final rawMemberships = await _authorized(
        (token) => _api.memberships(endpoint: _endpoint, accessToken: token),
      );
      final memberships = <Membership>[];
      for (final membership in rawMemberships) {
        final organization = await _authorized(
          (token) => _api.organization(
            endpoint: _endpoint,
            accessToken: token,
            organizationId: membership.organization.id,
          ),
        );
        memberships.add(membership.withOrganization(organization));
      }
      _user = user;
      _memberships = memberships;
      final savedOrganization = await _credentials.readOrganizationId();
      _currentMembership =
          memberships
              .where((item) => item.organization.id == savedOrganization)
              .firstOrNull ??
          memberships.firstOrNull;
      await _loadActiveTimeEntry();
      if (_currentMembership != null) {
        await _loadOrganizationData();
      }
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await logout(showMessage: false);
      }
      rethrow;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadOrganizationData() async {
    final membership = _currentMembership;
    if (membership == null) return;
    final organizationId = membership.organization.id;

    final results = await Future.wait<dynamic>([
      _authorized(
        (token) => _api.clients(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
        ),
      ),
      _authorized(
        (token) => _api.projects(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
        ),
      ),
      _authorized(
        (token) => _api.tags(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
        ),
      ),
      _authorized(
        (token) => _api.tasks(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
        ),
      ),
      _authorized(
        (token) => _api.members(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
        ),
      ),
      _authorized(
        (token) => _api.timeEntries(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: organizationId,
          memberId: membership.id,
          start: DateTime.utc(2020),
          end: DateTime.now().toUtc().add(const Duration(days: 1)),
        ),
      ),
    ]);

    _clients = results[0] as List<ClientItem>;
    _projects = results[1] as List<ProjectItem>;
    _tags = results[2] as List<TagItem>;
    _tasks = results[3] as List<TaskItem>;
    _members = results[4] as List<OrganizationMember>;
    _timeEntries = results[5] as List<TimeEntryModel>
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  Future<void> _loadActiveTimeEntry() async {
    _activeTimeEntry = await _authorized(
      (token) => _api.activeTimeEntry(endpoint: _endpoint, accessToken: token),
    );
  }

  Future<void> refresh() async {
    if (!authenticated) return;
    _loading = true;
    _clearMessages(silent: true);
    notifyListeners();
    try {
      await _loadSessionData();
      _setStatus('Synced with Solidtime.');
    } catch (error) {
      _setError('Refresh failed: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> selectOrganization(String organizationId) async {
    final selected = _memberships
        .where((item) => item.organization.id == organizationId)
        .firstOrNull;
    if (selected == null || selected.organization.id == organization?.id) {
      return;
    }
    _currentMembership = selected;
    _reports = const <SavedReport>[];
    _reportsLoaded = false;
    _invitations = const <OrganizationInvitation>[];
    _invitationsLoaded = false;
    await _credentials.saveOrganizationId(organizationId);
    await _loadActiveTimeEntry();
    await _loadOrganizationData();
    notifyListeners();
  }

  Future<void> startTimer({
    required String description,
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tagIds = const <String>[],
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _loading = true;
    notifyListeners();
    try {
      final project = projectId == null
          ? null
          : _projects.where((item) => item.id == projectId).firstOrNull;
      final entry = await _authorized(
        (token) => _api.startTimer(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          memberId: membership.id,
          start: DateTime.now().toUtc(),
          description: description,
          projectId: projectId,
          taskId: taskId,
          billable: billable || (project?.isBillable ?? false),
          tags: tagIds,
        ),
      );
      _activeTimeEntry = entry;
      _upsertEntry(entry);
      _setStatus('Timer started.');
    } catch (error) {
      _setError('Could not start the timer: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> stopTimer() async {
    final membership = _currentMembership;
    final active = _activeTimeEntry;
    if (membership == null || active == null) return;
    _loading = true;
    notifyListeners();
    try {
      final entry = await _authorized(
        (token) => _api.stopTimer(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          timeEntryId: active.id,
          end: DateTime.now().toUtc(),
        ),
      );
      _activeTimeEntry = null;
      _upsertEntry(entry);
      _setStatus('Timer stopped.');
    } catch (error) {
      _setError('Could not stop the timer: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> createTimeEntry({
    required DateTime start,
    required DateTime end,
    required String description,
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tagIds = const <String>[],
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _loading = true;
    notifyListeners();
    try {
      final project = projectId == null
          ? null
          : _projects.where((item) => item.id == projectId).firstOrNull;
      final entry = await _authorized(
        (token) => _api.createTimeEntry(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          memberId: membership.id,
          start: start.toUtc(),
          end: end.toUtc(),
          description: description,
          projectId: projectId,
          taskId: taskId,
          billable: billable || (project?.isBillable ?? false),
          tags: tagIds,
        ),
      );
      _upsertEntry(entry);
      _setStatus('Time entry added.');
    } catch (error) {
      _setError('Could not add the time entry: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> updateTimeEntry({
    required TimeEntryModel original,
    required DateTime start,
    required DateTime end,
    required String description,
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tagIds = const <String>[],
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _loading = true;
    notifyListeners();
    try {
      final project = projectId == null
          ? null
          : _projects.where((item) => item.id == projectId).firstOrNull;
      final entry = await _authorized(
        (token) => _api.updateTimeEntry(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          timeEntryId: original.id,
          start: start.toUtc(),
          end: end.toUtc(),
          description: description,
          projectId: projectId,
          taskId: taskId,
          billable: billable || (project?.isBillable ?? false),
          tags: tagIds,
        ),
      );
      _upsertEntry(entry);
      _setStatus('Time entry updated.');
    } catch (error) {
      _setError('Could not update the time entry: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> deleteTimeEntry(TimeEntryModel entry) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _loading = true;
    notifyListeners();
    try {
      await _authorized(
        (token) => _api.deleteTimeEntry(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          timeEntryId: entry.id,
        ),
      );
      _timeEntries = _timeEntries
          .where((item) => item.id != entry.id)
          .toList(growable: false);
      if (_activeTimeEntry?.id == entry.id) {
        _activeTimeEntry = null;
      }
      _setStatus('Time entry deleted.');
    } catch (error) {
      _setError('Could not delete the time entry: $error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> createClient(String name) async {
    final membership = _currentMembership;
    if (membership == null || name.trim().isEmpty) return;
    await _mutateCatalog(() async {
      final client = await _authorized(
        (token) => _api.createClient(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          name: name.trim(),
        ),
      );
      _clients = [..._clients, client];
      _setStatus('Client created.');
    });
  }

  Future<void> createProject({
    required String name,
    required String color,
    String? clientId,
    bool billable = false,
    int? billableRate,
  }) async {
    final membership = _currentMembership;
    if (membership == null || name.trim().isEmpty) return;
    await _mutateCatalog(() async {
      final project = await _authorized(
        (token) => _api.createProject(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          name: name.trim(),
          color: color,
          clientId: clientId,
          billable: billable,
          billableRate: billableRate,
        ),
      );
      _projects = [..._projects, project];
      _setStatus('Project created.');
    });
  }

  Future<void> createTag(String name) async {
    final membership = _currentMembership;
    if (membership == null || name.trim().isEmpty) return;
    await _mutateCatalog(() async {
      final tag = await _authorized(
        (token) => _api.createTag(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          name: name.trim(),
        ),
      );
      _tags = [..._tags, tag];
      _setStatus('Tag created.');
    });
  }

  Future<void> updateClient(
    ClientItem original, {
    String? name,
    bool? isArchived,
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    final nextName = (name ?? original.name).trim();
    if (nextName.isEmpty) return;
    await _mutateCatalog(() async {
      final updated = await _authorized(
        (token) => _api.updateClient(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          clientId: original.id,
          name: nextName,
          isArchived: isArchived ?? original.isArchived,
        ),
      );
      _clients = [
        for (final client in _clients)
          if (client.id == updated.id) updated else client,
      ];
      _setStatus(isArchived == true ? 'Client archived.' : 'Client updated.');
    });
  }

  Future<void> deleteClient(ClientItem client) async {
    final membership = _currentMembership;
    if (membership == null) return;
    await _mutateCatalog(() async {
      await _authorized(
        (token) => _api.deleteClient(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          clientId: client.id,
        ),
      );
      _clients = _clients
          .where((item) => item.id != client.id)
          .toList(growable: false);
      _setStatus('Client deleted.');
    });
  }

  Future<void> updateProject(
    ProjectItem original, {
    String? name,
    String? color,
    String? clientId,
    bool clearClient = false,
    bool? billable,
    int? billableRate,
    bool clearBillableRate = false,
    bool? isArchived,
    bool? isPublic,
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    final nextName = (name ?? original.name).trim();
    if (nextName.isEmpty) return;
    final nextBillable = billable ?? original.isBillable;
    final nextRate = clearBillableRate
        ? null
        : billableRate ?? original.billableRate;
    await _mutateCatalog(() async {
      final updated = await _authorized(
        (token) => _api.updateProject(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          projectId: original.id,
          name: nextName,
          color: color ?? original.color,
          clientId: clearClient ? null : clientId ?? original.clientId,
          billable: nextBillable,
          billableRate: nextBillable ? nextRate : null,
          isArchived: isArchived ?? original.isArchived,
          isPublic: isPublic ?? original.isPublic,
        ),
      );
      _projects = [
        for (final project in _projects)
          if (project.id == updated.id) updated else project,
      ];
      _setStatus(
        isArchived == true
            ? 'Project archived.'
            : isArchived == false && original.isArchived
            ? 'Project restored.'
            : 'Project updated.',
      );
    });
  }

  Future<void> deleteProject(ProjectItem project) async {
    final membership = _currentMembership;
    if (membership == null) return;
    await _mutateCatalog(() async {
      await _authorized(
        (token) => _api.deleteProject(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          projectId: project.id,
        ),
      );
      _projects = _projects
          .where((item) => item.id != project.id)
          .toList(growable: false);
      _setStatus('Project deleted.');
    });
  }

  Future<void> updateTag(TagItem original, String name) async {
    final membership = _currentMembership;
    final nextName = name.trim();
    if (membership == null || nextName.isEmpty) return;
    await _mutateCatalog(() async {
      final updated = await _authorized(
        (token) => _api.updateTag(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          tagId: original.id,
          name: nextName,
        ),
      );
      _tags = [
        for (final tag in _tags)
          if (tag.id == updated.id) updated else tag,
      ];
      _setStatus('Tag updated.');
    });
  }

  Future<void> deleteTag(TagItem tag) async {
    final membership = _currentMembership;
    if (membership == null) return;
    await _mutateCatalog(() async {
      await _authorized(
        (token) => _api.deleteTag(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          tagId: tag.id,
        ),
      );
      _tags = _tags.where((item) => item.id != tag.id).toList(growable: false);
      _setStatus('Tag deleted.');
    });
  }

  Future<void> _mutateCatalog(Future<void> Function() mutation) async {
    _loading = true;
    _clearMessages(silent: true);
    notifyListeners();
    try {
      await mutation();
    } catch (error) {
      _setError('$error');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> logout({bool showMessage = true}) async {
    await _credentials.clearSession();
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _memberships = const <Membership>[];
    _currentMembership = null;
    _clients = const <ClientItem>[];
    _projects = const <ProjectItem>[];
    _tags = const <TagItem>[];
    _tasks = const <TaskItem>[];
    _members = const <OrganizationMember>[];
    _invitations = const <OrganizationInvitation>[];
    _invitationsLoaded = false;
    _timeEntries = const <TimeEntryModel>[];
    _reports = const <SavedReport>[];
    _reportsLoaded = false;
    _activeTimeEntry = null;
    _destination = AppDestination.dashboard;
    if (showMessage) _setStatus('Signed out.');
    notifyListeners();
  }

  Future<bool> testConnection() async {
    if (authenticated) {
      try {
        await _authorized(
          (token) => _api.currentUser(endpoint: _endpoint, accessToken: token),
        );
        return true;
      } catch (_) {
        return false;
      }
    }
    return _api.probeEndpoint(endpoint: _endpoint);
  }

  ProjectItem? projectById(String? id) {
    if (id == null) return null;
    return _projects.where((item) => item.id == id).firstOrNull;
  }

  ClientItem? clientById(String? id) {
    if (id == null) return null;
    return _clients.where((item) => item.id == id).firstOrNull;
  }

  int rateForEntry(TimeEntryModel entry) {
    if (!entry.billable) return 0;
    final project = projectById(entry.projectId);
    return project?.billableRate ?? organization?.billableRate ?? 0;
  }

  int costForEntry(TimeEntryModel entry) {
    final rate = rateForEntry(entry);
    if (rate == 0) return 0;
    return (entry.durationSeconds() * rate / 3600).round();
  }

  ReportSummary report({
    required DateTime start,
    required DateTime end,
    String? clientId,
  }) {
    final org = organization;
    if (org == null) {
      return const ReportSummary(
        totalSeconds: 0,
        billableSeconds: 0,
        costCents: 0,
        byClient: <ReportGroup>[],
        byDay: <ReportGroup>[],
      );
    }
    return ReportCalculator.calculate(
      entries: _timeEntries,
      projects: _projects,
      clients: _clients,
      organization: org,
      start: start,
      end: end,
      clientId: clientId,
    );
  }

  Future<String?> exportDetailedCsv({
    required DateTime start,
    required DateTime end,
    String? clientId,
    String? projectId,
    String? memberId,
    String? taskId,
    String? tagId,
    bool? billable,
    String? roundingType,
    int? roundingMinutes,
  }) async {
    final selectedMember = memberId == null
        ? null
        : _members.where((item) => item.id == memberId).firstOrNull;
    final rows = _timeEntries.where((entry) {
      if (entry.isBreak) return false;
      final local = entry.start.toLocal();
      if (local.isBefore(start) || local.isAfter(end)) return false;
      final project = projectById(entry.projectId);
      if (clientId != null && project?.clientId != clientId) return false;
      if (projectId != null && entry.projectId != projectId) return false;
      if (selectedMember != null && entry.userId != selectedMember.userId) {
        return false;
      }
      if (taskId != null && entry.taskId != taskId) return false;
      if (tagId != null && !entry.tags.contains(tagId)) return false;
      if (billable != null && entry.billable != billable) return false;
      return true;
    }).toList()..sort((a, b) => b.start.compareTo(a.start));

    String escape(Object? value) {
      final text = value?.toString() ?? '';
      if (text.contains(',') ||
          text.contains('"') ||
          text.contains('\n') ||
          text.contains('\r')) {
        return '"${text.replaceAll('"', '""')}"';
      }
      return text;
    }

    final buffer = StringBuffer()
      ..writeln(
        'Description,Task,Project,Client,User,Start,End,Duration,Duration (decimal),Billable,Break,Tags,Rate,Cost',
      );
    for (final entry in rows) {
      final project = projectById(entry.projectId);
      final client = clientById(project?.clientId);
      final rawSeconds = entry.durationSeconds();
      final unit = (roundingMinutes ?? 0) * 60;
      final seconds = roundingType == null || unit < 60
          ? rawSeconds
          : switch (roundingType) {
              'up' => ((rawSeconds + unit - 1) ~/ unit) * unit,
              'down' => (rawSeconds ~/ unit) * unit,
              _ => ((rawSeconds + unit ~/ 2) ~/ unit) * unit,
            };
      final cost = (seconds * rateForEntry(entry) / 3600).round();
      final task = entry.taskId == null
          ? null
          : _tasks.where((item) => item.id == entry.taskId).firstOrNull;
      buffer.writeln(
        [
          entry.description,
          task?.name ?? '',
          project?.name ?? '',
          client?.name ?? '',
          _user?.name ?? '',
          entry.start.toLocal().toIso8601String(),
          entry.end?.toLocal().toIso8601String() ?? '',
          formatDuration(seconds),
          (seconds / 3600).toStringAsFixed(4),
          entry.billable ? 'Yes' : 'No',
          'No',
          entry.tags.join(', '),
          (rateForEntry(entry) / 100).toStringAsFixed(2),
          (cost / 100).toStringAsFixed(2),
        ].map(escape).join(','),
      );
    }

    final location = await getSaveLocation(
      suggestedName: 'solidtime-report.csv',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'CSV', extensions: ['csv'], mimeTypes: ['text/csv']),
      ],
    );
    if (location == null) return null;
    final file = XFile.fromData(
      Uint8List.fromList(utf8.encode(buffer.toString())),
      mimeType: 'text/csv',
      name: 'solidtime-report.csv',
    );
    await file.saveTo(location.path);
    _setStatus('CSV export saved.');
    return location.path;
  }

  Future<void> exportAggregatedReport({
    required String format,
    required String group,
    required String subGroup,
    required DateTime start,
    required DateTime end,
    String? clientId,
    String? projectId,
    String? memberId,
    String? taskId,
    String? tagId,
    bool? billable,
    String? roundingType,
    int? roundingMinutes,
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _clearMessages(silent: true);
    notifyListeners();
    try {
      final daySpan = end.difference(start).inDays;
      final historyGroup = daySpan <= 31
          ? 'day'
          : daySpan <= 200
          ? 'week'
          : 'month';
      final url = await _authorized(
        (token) => _api.exportAggregatedReport(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          format: format,
          group: group,
          subGroup: subGroup,
          historyGroup: historyGroup,
          start: start,
          end: end,
          clientId: clientId,
          projectId: projectId,
          memberId: memberId,
          taskId: taskId,
          tagId: tagId,
          billable: billable,
          roundingType: roundingType,
          roundingMinutes: roundingMinutes,
        ),
      );
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const ApiException('Could not open the download URL.');
      }
      _setStatus('${format.toUpperCase()} export opened.');
    } catch (error) {
      _setError('Export failed: $error');
    }
  }

  Future<void> loadReports({bool force = false}) async {
    final membership = _currentMembership;
    if (membership == null || _reportsLoading || (!force && _reportsLoaded)) {
      return;
    }
    _reportsLoading = true;
    notifyListeners();
    try {
      _reports = await _authorized(
        (token) => _api.reports(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
        ),
      );
      _reportsLoaded = true;
    } catch (error) {
      _setError('Could not load shared reports: $error');
    } finally {
      _reportsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadInvitations({bool force = false}) async {
    final membership = _currentMembership;
    if (membership == null ||
        _invitationsLoading ||
        (!force && _invitationsLoaded)) {
      return;
    }
    _invitationsLoading = true;
    notifyListeners();
    try {
      _invitations = await _authorized(
        (token) => _api.invitations(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
        ),
      );
      _invitationsLoaded = true;
    } catch (error) {
      _setError('Could not load invitations: $error');
    } finally {
      _invitationsLoading = false;
      notifyListeners();
    }
  }

  Future<bool> inviteMember({
    required String email,
    required String role,
  }) async {
    final membership = _currentMembership;
    final cleanEmail = email.trim();
    if (membership == null || cleanEmail.isEmpty) return false;
    _invitationsLoading = true;
    notifyListeners();
    try {
      await _authorized(
        (token) => _api.inviteMember(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          email: cleanEmail,
          role: role,
        ),
      );
      _invitations = [
        ..._invitations,
        OrganizationInvitation(
          id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
          email: cleanEmail,
          role: role,
        ),
      ];
      _setStatus('Invitation sent.');
      _invitationsLoaded = false;
      _invitationsLoading = false;
      await loadInvitations(force: true);
      return true;
    } catch (error) {
      _setError('Could not invite member: $error');
      return false;
    } finally {
      _invitationsLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteInvitation(OrganizationInvitation invitation) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _invitationsLoading = true;
    notifyListeners();
    try {
      await _authorized(
        (token) => _api.deleteInvitation(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          invitationId: invitation.id,
        ),
      );
      _invitations = _invitations
          .where((item) => item.id != invitation.id)
          .toList(growable: false);
      _setStatus('Invitation removed.');
    } catch (error) {
      _setError('Could not remove invitation: $error');
    } finally {
      _invitationsLoading = false;
      notifyListeners();
    }
  }

  Future<SavedReport?> createReport({
    required String name,
    required String description,
    required bool isPublic,
    required DateTime start,
    required DateTime end,
    required String group,
    required String subGroup,
    String? clientId,
    String? projectId,
    String? memberId,
    String? taskId,
    String? tagId,
    bool? billable,
    String? roundingType,
    int? roundingMinutes,
  }) async {
    final membership = _currentMembership;
    if (membership == null || name.trim().isEmpty) return null;
    _reportsLoading = true;
    notifyListeners();
    try {
      final daySpan = end.difference(start).inDays;
      final historyGroup = daySpan <= 31
          ? 'day'
          : daySpan <= 200
          ? 'week'
          : 'month';
      final report = await _authorized(
        (token) => _api.createReport(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          name: name.trim(),
          description: description.trim(),
          isPublic: isPublic,
          start: start.toUtc(),
          end: end.toUtc(),
          group: group,
          subGroup: subGroup,
          historyGroup: historyGroup,
          clientId: clientId,
          projectId: projectId,
          memberId: memberId,
          taskId: taskId,
          tagId: tagId,
          billable: billable,
          roundingType: roundingType,
          roundingMinutes: roundingMinutes,
        ),
      );
      _reports = [report, ..._reports.where((item) => item.id != report.id)];
      _reportsLoaded = true;
      _setStatus(isPublic ? 'Public report created.' : 'Report saved.');
      return report;
    } catch (error) {
      _setError('Could not save the report: $error');
      return null;
    } finally {
      _reportsLoading = false;
      notifyListeners();
    }
  }

  Future<void> setReportPublic(
    SavedReport report, {
    required bool isPublic,
  }) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _reportsLoading = true;
    notifyListeners();
    try {
      final updated = await _authorized(
        (token) => _api.updateReport(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          reportId: report.id,
          isPublic: isPublic,
        ),
      );
      _reports = [
        for (final item in _reports)
          if (item.id == updated.id) updated else item,
      ];
      _setStatus(isPublic ? 'Report is now public.' : 'Report is now private.');
    } catch (error) {
      _setError('Could not update the report: $error');
    } finally {
      _reportsLoading = false;
      notifyListeners();
    }
  }

  Future<void> deleteReport(SavedReport report) async {
    final membership = _currentMembership;
    if (membership == null) return;
    _reportsLoading = true;
    notifyListeners();
    try {
      await _authorized(
        (token) => _api.deleteReport(
          endpoint: _endpoint,
          accessToken: token,
          organizationId: membership.organization.id,
          reportId: report.id,
        ),
      );
      _reports = _reports
          .where((item) => item.id != report.id)
          .toList(growable: false);
      _setStatus('Report deleted.');
    } catch (error) {
      _setError('Could not delete the report: $error');
    } finally {
      _reportsLoading = false;
      notifyListeners();
    }
  }

  Future<T> _authorized<T>(
    Future<T> Function(String accessToken) operation,
  ) async {
    final token = _accessToken;
    if (token == null || token.isEmpty) {
      throw const ApiException('Please sign in first.', statusCode: 401);
    }
    try {
      return await operation(token);
    } on ApiException catch (error) {
      if (!error.isUnauthorized) rethrow;
      final refreshed = await _refreshAccessToken();
      return operation(refreshed);
    }
  }

  Future<String> _refreshAccessToken() async {
    final refreshToken = _refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      throw const ApiException('Your session has expired.', statusCode: 401);
    }
    final tokens = await _api.refreshToken(
      endpoint: _endpoint,
      clientId: _clientId,
      refreshToken: refreshToken,
    );
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    await _credentials.saveSession(tokens.accessToken, tokens.refreshToken);
    return tokens.accessToken;
  }

  void _upsertEntry(TimeEntryModel entry) {
    final next = [..._timeEntries.where((item) => item.id != entry.id), entry]
      ..sort((a, b) => b.start.compareTo(a.start));
    _timeEntries = next;
  }

  void _clearMessages({bool silent = false}) {
    _errorMessage = null;
    _statusMessage = null;
    if (!silent) notifyListeners();
  }

  void _setError(String value) {
    _errorMessage = value;
    _statusMessage = null;
    notifyListeners();
  }

  void _setStatus(String value) {
    _statusMessage = value;
    _errorMessage = null;
    notifyListeners();
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull {
    final iterator = this.iterator;
    return iterator.moveNext() ? iterator.current : null;
  }
}
