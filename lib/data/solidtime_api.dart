import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../models.dart';

const String oauthRedirectUri = String.fromEnvironment(
  'SOLIDTIME_REDIRECT_URI',
  defaultValue: 'solidtime://oauth/callback',
);

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class OAuthTokenPair {
  const OAuthTokenPair({required this.accessToken, required this.refreshToken});

  final String accessToken;
  final String refreshToken;
}

class PkceRequest {
  const PkceRequest({
    required this.verifier,
    required this.challenge,
    required this.state,
  });

  final String verifier;
  final String challenge;
  final String state;
}

class OAuthPkce {
  static const _chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
  static final Random _random = Random.secure();

  static PkceRequest create() {
    final verifier = _randomString(128);
    final state = _randomString(40);
    final digest = sha256.convert(utf8.encode(verifier)).bytes;
    final challenge = base64Url.encode(digest).replaceAll('=', '');
    return PkceRequest(verifier: verifier, challenge: challenge, state: state);
  }

  static Uri authorizationUri({
    required String endpoint,
    required String clientId,
    required PkceRequest request,
  }) {
    final cleanEndpoint = endpoint.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$cleanEndpoint/oauth/authorize').replace(
      queryParameters: {
        'client_id': clientId,
        'redirect_uri': oauthRedirectUri,
        'response_type': 'code',
        'state': request.state,
        'code_challenge': request.challenge,
        'code_challenge_method': 'S256',
        'scope': '*',
      },
    );
  }

  static String _randomString(int length) {
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_chars[_random.nextInt(_chars.length)]);
    }
    return buffer.toString();
  }
}

class SolidtimeApi {
  SolidtimeApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<OAuthTokenPair> exchangeAuthorizationCode({
    required String endpoint,
    required String clientId,
    required String code,
    required String verifier,
  }) async {
    final uri = Uri.parse('${_cleanEndpoint(endpoint)}/oauth/token');
    final response = await _client.post(
      uri,
      headers: const {'Accept': 'application/json'},
      body: {
        'grant_type': 'authorization_code',
        'client_id': clientId,
        'redirect_uri': oauthRedirectUri,
        'code_verifier': verifier,
        'code': code,
      },
    );
    return _parseTokenResponse(response);
  }

  Future<OAuthTokenPair> refreshToken({
    required String endpoint,
    required String clientId,
    required String refreshToken,
  }) async {
    final uri = Uri.parse('${_cleanEndpoint(endpoint)}/oauth/token');
    final response = await _client.post(
      uri,
      headers: const {'Accept': 'application/json'},
      body: {
        'grant_type': 'refresh_token',
        'client_id': clientId,
        'refresh_token': refreshToken,
      },
    );
    return _parseTokenResponse(response);
  }

  Future<SolidtimeUser> currentUser({
    required String endpoint,
    required String accessToken,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'GET',
      path: '/api/v1/users/me',
    );
    return SolidtimeUser.fromJson(
      (json['data'] as Map).cast<String, dynamic>(),
    );
  }

  Future<List<Membership>> memberships({
    required String endpoint,
    required String accessToken,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'GET',
      path: '/api/v1/users/me/memberships',
    );
    return (json['data'] as List)
        .map(
          (item) => Membership.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList(growable: false);
  }

  Future<Organization> organization({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'GET',
      path: '/api/v1/organizations/$organizationId',
    );
    return Organization.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<TimeEntryModel?> activeTimeEntry({
    required String endpoint,
    required String accessToken,
  }) async {
    try {
      final json = await _requestJson(
        endpoint: endpoint,
        accessToken: accessToken,
        method: 'GET',
        path: '/api/v1/users/me/time-entries/active',
      );
      final data = json['data'];
      if (data == null) return null;
      return TimeEntryModel.fromJson((data as Map).cast<String, dynamic>());
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<List<ProjectItem>> projects({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final payload = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/projects',
      query: const {'archived': 'all'},
      limit: 500,
    );
    return payload
        .map(
          (item) => ProjectItem.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList(growable: false);
  }

  Future<List<ClientItem>> clients({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final payload = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/clients',
      query: const {'archived': 'all'},
      limit: 500,
    );
    return payload
        .map(
          (item) => ClientItem.fromJson((item as Map).cast<String, dynamic>()),
        )
        .toList(growable: false);
  }

  Future<List<TagItem>> tags({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final payload = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/tags',
      limit: 500,
    );
    return payload
        .map((item) => TagItem.fromJson((item as Map).cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<List<OrganizationMember>> members({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final payload = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/members',
      limit: 500,
    );
    return payload
        .map(
          (item) => OrganizationMember.fromJson(
            (item as Map).cast<String, dynamic>(),
          ),
        )
        .toList(growable: false);
  }

  Future<List<OrganizationInvitation>> invitations({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final payload = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/invitations',
    );
    return payload
        .map(
          (item) => OrganizationInvitation.fromJson(
            (item as Map).cast<String, dynamic>(),
          ),
        )
        .toList(growable: false);
  }

  Future<void> inviteMember({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String email,
    required String role,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/invitations',
      body: {'email': email, 'role': role},
    );
  }

  Future<void> deleteInvitation({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String invitationId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/invitations/$invitationId',
    );
  }

  Future<List<TimeEntryModel>> timeEntries({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String memberId,
    DateTime? start,
    DateTime? end,
  }) async {
    const pageSize = 500;
    var page = 1;
    var lastPage = 1;
    final result = <TimeEntryModel>[];

    do {
      final query = <String, String>{
        'member_id': memberId,
        'limit': '$pageSize',
        'offset': '${(page - 1) * pageSize}',
        if (start != null) 'start': _isoUtc(start),
        if (end != null) 'end': _isoUtc(end),
      };
      final json = await _requestJson(
        endpoint: endpoint,
        accessToken: accessToken,
        method: 'GET',
        path: '/api/v1/organizations/$organizationId/time-entries',
        query: query,
      );
      final data = json['data'] as List? ?? const <dynamic>[];
      result.addAll(
        data.map(
          (item) =>
              TimeEntryModel.fromJson((item as Map).cast<String, dynamic>()),
        ),
      );
      final meta = (json['meta'] as Map?)?.cast<String, dynamic>();
      lastPage = (meta?['last_page'] as num?)?.toInt() ?? page;
      page++;
    } while (page <= lastPage && page <= 20);

    return result;
  }

  Future<TimeEntryModel> startTimer({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String memberId,
    required DateTime start,
    String description = '',
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tags = const <String>[],
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/time-entries',
      body: {
        'member_id': memberId,
        'start': _isoUtc(start),
        'description': description,
        'project_id': projectId,
        'task_id': taskId,
        'billable': billable,
        'tags': tags,
        'type': 'work',
      },
    );
    return TimeEntryModel.fromJson(
      (json['data'] as Map).cast<String, dynamic>(),
    );
  }

  Future<TimeEntryModel> createTimeEntry({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String memberId,
    required DateTime start,
    required DateTime end,
    String description = '',
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tags = const <String>[],
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/time-entries',
      body: {
        'member_id': memberId,
        'start': _isoUtc(start),
        'end': _isoUtc(end),
        'description': description,
        'project_id': projectId,
        'task_id': taskId,
        'billable': billable,
        'tags': tags,
        'type': 'work',
      },
    );
    return TimeEntryModel.fromJson(
      (json['data'] as Map).cast<String, dynamic>(),
    );
  }

  Future<TimeEntryModel> stopTimer({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String timeEntryId,
    required DateTime end,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/time-entries/$timeEntryId',
      body: {'end': _isoUtc(end)},
    );
    return TimeEntryModel.fromJson(
      (json['data'] as Map).cast<String, dynamic>(),
    );
  }

  Future<TimeEntryModel> updateTimeEntry({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String timeEntryId,
    required DateTime start,
    required DateTime end,
    String description = '',
    String? projectId,
    String? taskId,
    bool billable = false,
    List<String> tags = const <String>[],
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/time-entries/$timeEntryId',
      body: {
        'start': _isoUtc(start),
        'end': _isoUtc(end),
        'description': description,
        'project_id': projectId,
        'task_id': taskId,
        'billable': billable,
        'tags': tags,
      },
    );
    return TimeEntryModel.fromJson(
      (json['data'] as Map).cast<String, dynamic>(),
    );
  }

  Future<void> deleteTimeEntry({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String timeEntryId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/time-entries/$timeEntryId',
    );
  }

  Future<ClientItem> createClient({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String name,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/clients',
      body: {'name': name},
    );
    return ClientItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<ClientItem> updateClient({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String clientId,
    required String name,
    required bool isArchived,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/clients/$clientId',
      body: {'name': name, 'is_archived': isArchived},
    );
    return ClientItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteClient({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String clientId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/clients/$clientId',
    );
  }

  Future<ProjectItem> createProject({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String name,
    required String color,
    String? clientId,
    bool billable = false,
    int? billableRate,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/projects',
      body: {
        'name': name,
        'color': color,
        'client_id': clientId,
        'is_billable': billable,
        'billable_rate': billable ? billableRate : null,
        'is_public': false,
      },
    );
    return ProjectItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<ProjectItem> updateProject({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String projectId,
    required String name,
    required String color,
    required String? clientId,
    required bool billable,
    required int? billableRate,
    required bool isArchived,
    required bool isPublic,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/projects/$projectId',
      body: {
        'name': name,
        'color': color,
        'client_id': clientId,
        'is_billable': billable,
        'billable_rate': billable ? billableRate : null,
        'is_archived': isArchived,
        'is_public': isPublic,
      },
    );
    return ProjectItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteProject({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String projectId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/projects/$projectId',
    );
  }

  Future<TagItem> createTag({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String name,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/tags',
      body: {'name': name},
    );
    return TagItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<List<TaskItem>> tasks({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final rows = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/tasks',
    );
    return rows
        .map((row) => TaskItem.fromJson((row as Map).cast<String, dynamic>()))
        .toList(growable: false);
  }

  Future<TagItem> updateTag({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String tagId,
    required String name,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/tags/$tagId',
      body: {'name': name},
    );
    return TagItem.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteTag({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String tagId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/tags/$tagId',
    );
  }

  Future<List<SavedReport>> reports({
    required String endpoint,
    required String accessToken,
    required String organizationId,
  }) async {
    final rows = await _requestList(
      endpoint: endpoint,
      accessToken: accessToken,
      path: '/api/v1/organizations/$organizationId/reports',
    );
    return rows
        .map(
          (row) => SavedReport.fromJson((row as Map).cast<String, dynamic>()),
        )
        .toList(growable: false);
  }

  Future<SavedReport> createReport({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String name,
    required String description,
    required bool isPublic,
    required DateTime start,
    required DateTime end,
    required String group,
    required String subGroup,
    String historyGroup = 'day',
    String? clientId,
    String? projectId,
    String? memberId,
    String? taskId,
    String? tagId,
    bool? billable,
    String? roundingType,
    int? roundingMinutes,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'POST',
      path: '/api/v1/organizations/$organizationId/reports',
      body: {
        'name': name,
        'description': description.isEmpty ? null : description,
        'is_public': isPublic,
        'properties': {
          'group': group,
          'sub_group': subGroup,
          'history_group': historyGroup,
          'start': _isoUtc(start),
          'end': _isoUtc(end),
          'billable': billable,
          'member_ids': memberId == null ? null : [memberId],
          'client_ids': clientId == null ? null : [clientId],
          'project_ids': projectId == null ? null : [projectId],
          'task_ids': taskId == null ? null : [taskId],
          'tag_ids': tagId == null ? null : [tagId],
          'time_entry_type': 'work',
          'rounding_type': roundingType,
          'rounding_minutes': roundingMinutes,
        },
      },
    );
    return SavedReport.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<SavedReport> updateReport({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String reportId,
    String? name,
    String? description,
    bool? isPublic,
  }) async {
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'PUT',
      path: '/api/v1/organizations/$organizationId/reports/$reportId',
      body: {
        'name': ?name,
        'description': ?description,
        'is_public': ?isPublic,
      },
    );
    return SavedReport.fromJson((json['data'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteReport({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String reportId,
  }) async {
    await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'DELETE',
      path: '/api/v1/organizations/$organizationId/reports/$reportId',
    );
  }

  Future<String> exportAggregatedReport({
    required String endpoint,
    required String accessToken,
    required String organizationId,
    required String format,
    required String group,
    required String subGroup,
    required String historyGroup,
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
    final json = await _requestJson(
      endpoint: endpoint,
      accessToken: accessToken,
      method: 'GET',
      path:
          '/api/v1/organizations/$organizationId/time-entries/aggregate/export',
      query: {
        'format': format,
        'group': group,
        'sub_group': subGroup,
        'history_group': historyGroup,
        'start': _isoUtc(start),
        'end': _isoUtc(end),
        'type': 'work',
        'member_ids[0]': ?memberId,
        'client_ids[0]': ?clientId,
        'project_ids[0]': ?projectId,
        'task_ids[0]': ?taskId,
        'tag_ids[0]': ?tagId,
        if (billable != null) 'billable': billable ? 'true' : 'false',
        'rounding_type': ?roundingType,
        if (roundingMinutes != null) 'rounding_minutes': '$roundingMinutes',
      },
    );
    final url = json['download_url'];
    if (url is! String || url.isEmpty) {
      throw const ApiException('The server did not return a download URL.');
    }
    return url;
  }

  Future<bool> testConnection({
    required String endpoint,
    required String accessToken,
  }) async {
    try {
      await currentUser(endpoint: endpoint, accessToken: accessToken);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> probeEndpoint({required String endpoint}) async {
    try {
      final response = await _client
          .get(
            Uri.parse('${_cleanEndpoint(endpoint)}/api/v1/users/me'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 12));
      return const {200, 401, 403}.contains(response.statusCode);
    } catch (_) {
      return false;
    }
  }

  Future<List<dynamic>> _requestList({
    required String endpoint,
    required String accessToken,
    required String path,
    Map<String, String>? query,
    int limit = 500,
  }) async {
    var page = 1;
    var lastPage = 1;
    final result = <dynamic>[];
    do {
      final json = await _requestJson(
        endpoint: endpoint,
        accessToken: accessToken,
        method: 'GET',
        path: path,
        query: {
          ...?query,
          'limit': '$limit',
          'offset': '${(page - 1) * limit}',
        },
      );
      result.addAll(json['data'] as List? ?? const <dynamic>[]);
      final meta = (json['meta'] as Map?)?.cast<String, dynamic>();
      lastPage = (meta?['last_page'] as num?)?.toInt() ?? page;
      page++;
    } while (page <= lastPage && page <= 100);
    return result;
  }

  Future<Map<String, dynamic>> _requestJson({
    required String endpoint,
    required String accessToken,
    required String method,
    required String path,
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final response = await _request(
      endpoint: endpoint,
      accessToken: accessToken,
      method: method,
      path: path,
      query: query,
      body: body,
    );
    if (response.body.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(response.body);
    if (decoded is Map) return decoded.cast<String, dynamic>();
    return {'data': decoded};
  }

  Future<http.Response> _request({
    required String endpoint,
    required String accessToken,
    required String method,
    required String path,
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('${_cleanEndpoint(endpoint)}$path')
        .replace(queryParameters: query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $accessToken',
        if (body != null) 'Content-Type': 'application/json',
      });
    if (body != null) request.body = jsonEncode(body);

    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 25));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    return response;
  }

  OAuthTokenPair _parseTokenResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        _errorMessage(response),
        statusCode: response.statusCode,
      );
    }
    final json = jsonDecode(response.body) as Map;
    final accessToken = json['access_token'] as String?;
    final refreshToken = json['refresh_token'] as String?;
    if (accessToken == null || refreshToken == null) {
      throw const ApiException(
        'The server returned an invalid token response.',
      );
    }
    return OAuthTokenPair(accessToken: accessToken, refreshToken: refreshToken);
  }

  String _errorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final value =
            decoded['message'] ??
            decoded['error_description'] ??
            decoded['error'];
        if (value != null) return value.toString();
      }
    } catch (_) {}
    if (response.body.trim().isNotEmpty && response.body.length < 300) {
      return response.body.trim();
    }
    return 'Request failed (${response.statusCode}).';
  }

  static String _cleanEndpoint(String value) =>
      value.trim().replaceFirst(RegExp(r'/+$'), '');

  static String _isoUtc(DateTime value) {
    final utc = value.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}-${two(utc.month)}-${two(utc.day)}'
        'T${two(utc.hour)}:${two(utc.minute)}:${two(utc.second)}Z';
  }
}
