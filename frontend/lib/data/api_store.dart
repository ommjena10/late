part of 'mock_store.dart';

class _RemoteHostelMeta {
  const _RemoteHostelMeta({
    required this.id,
    required this.name,
    required this.block,
    required this.wardenName,
    required this.coordinatorName,
    required this.studentCount,
    required this.insideCount,
    required this.outsideCount,
    required this.pendingRequests,
  });

  final int id;
  final String name;
  final String block;
  final String wardenName;
  final String coordinatorName;
  final int studentCount;
  final int insideCount;
  final int outsideCount;
  final int pendingRequests;
}

/// Live store backed by the Spring Boot `/api/v1` REST API.
///
/// Extends [MockStore] so every widget, getter and `ListenableBuilder` in the app
/// keeps working identically without changing any UI component or theme, while
/// every authentication step, read refresh and mutation talks to the backend.
class ApiStore extends MockStore {
  ApiStore({ApiClient? client, super.clock}) : _client = client ?? ApiClient() {
    _client.onSessionExpired = () {
      _currentUser = null;
      _clearRemoteState();
      notifyListeners();
    };
  }

  final ApiClient _client;
  bool _busy = false;

  final Map<String, int> _hostelIdByName = {};
  final Map<String, _RemoteHostelMeta> _hostelMetaByName = {};
  final Map<String, String> _studentIdByCode = {};
  final Map<String, bool> _studentOutsideByCode = {};
  final Map<String, int> _usedLateByCode = {};
  final Map<String, AttendanceTotals> _attendance7DaysByCode = {};
  final Set<String> _arrivedTodayCodes = {};
  final List<LeaveRequest> _expectedLateCache = [];
  bool _expectedLateLoaded = false;
  String? _lastImportJobId;
  final Map<String, ({int distance, int pending})> _coverMetaByUserId = {};

  @override
  bool get isRemoteMode => true;

  @override
  bool get isBusy => _busy;

  @override
  String get apiBaseUrl => _client.baseUrl;

  @override
  String? get lastImportJobId => _lastImportJobId;

  void _setBusy(bool value) {
    if (_busy == value) return;
    _busy = value;
    notifyListeners();
  }

  void _clearRemoteState() {
    _users.clear();
    _requests.clear();
    _scans.clear();
    _logs.clear();
    _dataRequests.clear();
    _absences.clear();
    _registrations.clear();
    _notices.clear();
    _attendance.clear();
    _studentIdByCode.clear();
    _studentOutsideByCode.clear();
    _usedLateByCode.clear();
    _attendance7DaysByCode.clear();
    _arrivedTodayCodes.clear();
    _expectedLateCache.clear();
    _expectedLateLoaded = false;
    _lastImportJobId = null;
    _coverMetaByUserId.clear();
  }

  // ------------------------------------------------------------ overrides on sync reads

  @override
  bool isOutside(AppUser student) {
    final cached = _studentOutsideByCode[student.code];
    if (cached != null) return cached;
    return super.isOutside(student);
  }

  @override
  int get outsideCount {
    if (_hostelMetaByName.isNotEmpty && _currentUser != null) {
      var sum = 0;
      for (final m in _hostelMetaByName.values) {
        sum += m.outsideCount;
      }
      return sum;
    }
    return super.outsideCount;
  }

  @override
  int get insideCount {
    if (_hostelMetaByName.isNotEmpty && _currentUser != null) {
      var sum = 0;
      for (final m in _hostelMetaByName.values) {
        sum += m.insideCount;
      }
      return sum;
    }
    return super.insideCount;
  }

  @override
  int insideCountFor(String hostelName) {
    final meta = _hostelMetaByName[hostelName];
    if (meta != null && _currentUser != null) return meta.insideCount;
    return super.insideCountFor(hostelName);
  }

  @override
  int outsideCountFor(String hostelName) {
    final meta = _hostelMetaByName[hostelName];
    if (meta != null && _currentUser != null) return meta.outsideCount;
    return super.outsideCountFor(hostelName);
  }

  @override
  int studentCountFor(String hostelName) {
    final meta = _hostelMetaByName[hostelName];
    if (meta != null && _currentUser != null) return meta.studentCount;
    return super.studentCountFor(hostelName);
  }

  @override
  int pendingRequestsFor(String hostelName) {
    final meta = _hostelMetaByName[hostelName];
    if (meta != null && _currentUser != null) return meta.pendingRequests;
    return super.pendingRequestsFor(hostelName);
  }

  @override
  AppUser? coordinatorOf(String hostelName) {
    final direct = super.coordinatorOf(hostelName);
    if (direct != null) return direct;
    final meta = _hostelMetaByName[hostelName];
    if (meta != null &&
        meta.coordinatorName.isNotEmpty &&
        meta.coordinatorName != 'Not assigned') {
      return AppUser(
        id: 'coord:$hostelName',
        name: meta.coordinatorName,
        code: 'SC',
        role: UserRole.coordinator,
        hostel: hostelName,
      );
    }
    return null;
  }

  @override
  AppUser? wardenOf(String hostelName) {
    final direct = super.wardenOf(hostelName);
    if (direct != null) return direct;
    final meta = _hostelMetaByName[hostelName];
    if (meta != null &&
        meta.wardenName.isNotEmpty &&
        meta.wardenName != 'Not assigned') {
      return AppUser(
        id: 'warden:$hostelName',
        name: meta.wardenName,
        code: 'WD',
        role: UserRole.warden,
        hostel: hostelName,
      );
    }
    return null;
  }

  @override
  List<LeaveRequest> requestsFor(AppUser student) {
    return _requests
        .where((r) => r.student.id == student.id || r.student.code == student.code)
        .toList();
  }

  @override
  int lateEntriesUsedThisMonth(AppUser student, {DateTime? on}) {
    final ref = on ?? _nowTime;
    final now = _nowTime;
    if (ref.year == now.year && ref.month == now.month) {
      final exact = _usedLateByCode[student.code];
      if (exact != null) return exact;
    }
    final fromReqs = _requests
        .where((r) =>
            (r.student.id == student.id || r.student.code == student.code) &&
            r.type == RequestType.lateEntry &&
            r.status != RequestStatus.rejected &&
            r.from.year == ref.year &&
            r.from.month == ref.month)
        .length;
    return fromReqs;
  }

  @override
  List<LeaveRequest> expectedLateEntriesToday(String hostelName) {
    if (_expectedLateLoaded) {
      return _expectedLateCache
          .where((r) => r.student.hostel == hostelName)
          .toList();
    }
    return super.expectedLateEntriesToday(hostelName);
  }

  @override
  bool hasArrivedToday(AppUser student) {
    if (_arrivedTodayCodes.contains(student.code)) return true;
    return _scans.any((s) =>
        (s.student.id == student.id || s.student.code == student.code) &&
        s.entering &&
        s.allowed &&
        MockStore._day(s.at) == _today);
  }

  @override
  AttendanceTotals studentAttendance(AppUser student, DateTime from, DateTime to) {
    final computed = super.studentAttendance(student, from, to);
    if (computed.marked > 0) return computed;
    final days = to.difference(from).inDays.abs();
    if (days <= 7 && _attendance7DaysByCode.containsKey(student.code)) {
      return _attendance7DaysByCode[student.code]!;
    }
    return computed;
  }

  @override
  List<AppNotice> noticesFor(AppUser user) {
    final me = _currentUser;
    if (me != null && (user.id == me.id || user.code == me.code)) {
      return List.unmodifiable(_notices);
    }
    return super.noticesFor(user);
  }

  @override
  bool canDecide(AppUser actor, LeaveRequest request) {
    if (request.status != RequestStatus.pending) return false;
    final who = _latest(actor);
    if (request.type == RequestType.lateEntry) {
      return (who.role == UserRole.admin || who.role == UserRole.superAdmin) &&
          hasPermission(who, AppPermission.approveLateEntries);
    }
    return who.role == UserRole.coordinator &&
        who.hostel == request.student.hostel &&
        who.active;
  }

  // ------------------------------------------------------------ auth & hydration

  @override
  Future<void> loadPublicHostels() async {
    try {
      final data = await _client.getJson('/hostels/public', auth: false);
      if (data is List) {
        _applyHostelDtos(data);
        notifyListeners();
      }
    } catch (_) {
      // Keep fallback hostel list until backend responds.
    }
  }

  static String _demoCodeForRole(UserRole role) => switch (role) {
        UserRole.student => '21CS101',
        UserRole.coordinator => 'SC-2026-01',
        UserRole.admin => 'FA-0412',
        UserRole.warden => 'WD-07',
        UserRole.guard => 'GD-03',
        UserRole.superAdmin => 'SA-001',
      };

  @override
  Future<RequestResult> signInAsync({
    required String identifier,
    required String password,
    UserRole? fallbackRole,
  }) async {
    final cleanId = identifier.trim();
    final cleanPass = password;

    late final String effectiveId;
    late final String effectivePass;

    if (cleanId.isEmpty && cleanPass.isEmpty && fallbackRole != null) {
      effectiveId = _demoCodeForRole(fallbackRole);
      effectivePass = 'Password@123';
    } else if (cleanId.isEmpty || cleanPass.isEmpty) {
      return const RequestResult(false, 'Enter both your ID / email and password');
    } else {
      effectiveId = cleanId;
      effectivePass = cleanPass;
    }

    _setBusy(true);
    try {
      final res = await _client.postJson(
        '/auth/login',
        auth: false,
        body: {
          'identifier': effectiveId,
          'password': effectivePass,
          'deviceInfo': 'Flutter App',
        },
      ) as Map<String, dynamic>;

      final access = res['accessToken'] as String;
      final refresh = res['refreshToken'] as String;
      final userJson = res['user'] as Map<String, dynamic>;

      _client.setTokens(accessToken: access, refreshToken: refresh);
      _clearRemoteState();
      final user = _userFromSummary(userJson);
      _upsertUser(user);
      _currentUser = user;

      await refreshSessionData();
      return RequestResult(true, 'Signed in as ${user.name}');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    } finally {
      _setBusy(false);
    }
  }

  @override
  Future<void> signOutAsync() async {
    final rt = _client.refreshToken;
    try {
      if (_client.hasTokens) {
        await _client.postJson('/auth/logout', body: {'refreshToken': rt});
      }
    } catch (_) {
      // Always clear local session even if server is already unreachable.
    } finally {
      _client.clearTokens();
      _currentUser = null;
      _clearRemoteState();
      notifyListeners();
    }
  }

  @override
  void signOut() {
    unawaited(signOutAsync());
  }

  @override
  Future<RequestResult> changePasswordAsync({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _client.postJson('/auth/change-password', body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      });
      return const RequestResult(true, 'Password updated successfully');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<void> refreshSessionData() async {
    final user = _currentUser;
    if (user == null || !_client.hasTokens) return;

    await Future.wait([
      _fetchSafe(() async {
        final j = await _client.getJson('/auth/me');
        if (j is Map<String, dynamic>) {
          final updated = _userFromSummary(j);
          _upsertUser(updated);
          _currentUser = updated;
        }
      }),
      _fetchSafe(() async {
        final j = await _client.getJson('/hostels');
        if (j is List) _applyHostelDtos(j);
      }),
      _fetchSafe(() async {
        final j = await _client.getJson('/admin/settings');
        if (j is Map<String, dynamic>) _applySettings(j);
      }),
      _fetchSafe(() async {
        final j = await _client.getJson('/notifications/cursor', query: {'size': '100'});
        _applyNotificationsPage(j);
      }),
    ]);

    switch (user.role) {
      case UserRole.student:
        await Future.wait([
          _fetchSafe(() async {
            final j = await _client.getJson('/students/me');
            if (j is Map<String, dynamic>) _absorbStudentDto(j);
          }),
          _fetchSafe(() async {
            final j = await _client.getJson('/late-entries/my-quota');
            if (j is Map<String, dynamic>) {
              final used = (j['approvedCount'] as num?)?.toInt() ?? 0;
              _usedLateByCode[user.code] = used;
            }
          }),
          _fetchSafe(_loadMyRequests),
          _fetchSafe(() async {
            final j = await _client.getJson('/gate/recent-events/cursor', query: {'size': '50'});
            _applyGateEventsPage(j);
          }),
          _fetchSafe(() async {
            final j = await _client.getJson('/students/me/attendance');
            _applyStudentAttendanceList(user.id, j);
          }),
        ]);
        break;

      case UserRole.coordinator:
        await Future.wait([
          _fetchSafe(() => _loadScopedRequests(includeLateEntries: false)),
        ]);
        break;

      case UserRole.admin:
        await Future.wait([
          _fetchSafe(() => _loadScopedRequests(includeLateEntries: true)),
          _fetchSafe(_loadRegistrations),
          _fetchSafe(_loadDelegations),
          _fetchSafe(() => _loadStudentsPage(size: 200)),
        ]);
        break;

      case UserRole.warden:
        await Future.wait([
          _fetchSafe(_loadDelegations),
          _fetchSafe(_loadCrossHostelRequests),
          _fetchSafe(() => _loadScopedRequests(includeLateEntries: true)),
          _fetchSafe(() => _fetchGateRecentCursor(100)),
          _fetchSafe(() => _loadStudentsPage(size: 200)),
        ]);
        final managed = managedHostels(user);
        final today = _today;
        await Future.wait([
          for (final hName in managed) ...[
            _fetchSafe(() => _fetchAttendanceSessionRaw(hName, today)),
            _fetchSafe(() => _fetchAttendanceSessionRaw(hName, today.subtract(const Duration(days: 1)))),
            _fetchSafe(() => _fetchAttendanceSessionRaw(hName, today.subtract(const Duration(days: 2)))),
          ],
        ]);
        break;

      case UserRole.guard:
        await Future.wait([
          _fetchSafe(_loadExpectedLateToday),
          _fetchSafe(() => _fetchGateRecentCursor(100)),
          _fetchSafe(() => _loadStudentsPage(size: 200)),
        ]);
        break;

      case UserRole.superAdmin:
        await Future.wait([
          _fetchSafe(_loadAdminUsers),
          _fetchSafe(() => _loadStudentsPage(size: 200)),
          _fetchSafe(() => _loadScopedRequests(includeLateEntries: true)),
          _fetchSafe(_loadRegistrations),
          _fetchSafe(() => _fetchGateRecentCursor(100)),
          _fetchSafe(_loadAuditLogs),
          _fetchSafe(() async {
            final j = await _client.getJson('/admin/security/jwt/status');
            if (j is Map<String, dynamic>) {
              _jwtKeyVersion = (j['keyVersion'] as num?)?.toInt() ?? _jwtKeyVersion;
            }
          }),
          _fetchSafe(_loadDelegations),
          _fetchSafe(_loadCrossHostelRequests),
        ]);
        break;
    }

    notifyListeners();
  }

  Future<void> _fetchSafe(Future<void> Function() task) async {
    try {
      await task();
    } catch (_) {
      // Individual partial section failure does not discard the rest of the dashboard.
    }
  }

  Future<void> _fetchGateRecentCursor(int size) async {
    final j = await _client.getJson('/gate/recent-events/cursor', query: {'size': '$size'});
    _applyGateEventsPage(j);
  }

  Future<void> _loadMyRequests() async {
    final permData = await _client.getJson('/permissions/my-requests');
    final lateData = await _client.getJson('/late-entries/my-requests');
    final merged = <LeaveRequest>[];
    if (permData is List) {
      for (final item in permData) {
        if (item is Map<String, dynamic>) merged.add(_requestFromDto(item));
      }
    }
    if (lateData is List) {
      for (final item in lateData) {
        if (item is Map<String, dynamic>) merged.add(_requestFromDto(item));
      }
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _requests
      ..clear()
      ..addAll(merged);
  }

  Future<void> _loadScopedRequests({required bool includeLateEntries}) async {
    final permPage = await _client.getJson('/permissions', query: {'size': '150'});
    final merged = <LeaveRequest>[];
    if (permPage is Map<String, dynamic> && permPage['items'] is List) {
      for (final item in permPage['items'] as List) {
        if (item is Map<String, dynamic>) merged.add(_requestFromDto(item));
      }
    }
    if (includeLateEntries) {
      final latePage = await _client.getJson('/late-entries', query: {'size': '150'});
      if (latePage is Map<String, dynamic> && latePage['items'] is List) {
        for (final item in latePage['items'] as List) {
          if (item is Map<String, dynamic>) merged.add(_requestFromDto(item));
        }
      }
    }
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    _requests
      ..clear()
      ..addAll(merged);
  }

  Future<void> _loadExpectedLateToday() async {
    final list = await _client.getJson('/gate/today/expected-late-entries');
    if (list is List) {
      _expectedLateLoaded = true;
      _expectedLateCache.clear();
      _arrivedTodayCodes.clear();
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final req = _requestFromDto(item);
          _expectedLateCache.add(req);
          if (req.arrivedToday) _arrivedTodayCodes.add(req.student.code);
        }
      }
    }
  }

  Future<void> _loadStudentsPage({int size = 200, String query = '', int? hostelId}) async {
    final res = await _client.getJson('/students/cursor', query: {
      'size': '$size',
      if (query.isNotEmpty) 'q': query,
      if (hostelId != null) 'hostelId': '$hostelId',
    });
    if (res is Map<String, dynamic> && res['items'] is List) {
      for (final item in res['items'] as List) {
        if (item is Map<String, dynamic>) _absorbStudentDto(item);
      }
    }
  }

  Future<void> _loadAdminUsers() async {
    final res = await _client.getJson('/admin/users', query: {'size': '200'});
    if (res is Map<String, dynamic> && res['items'] is List) {
      for (final item in res['items'] as List) {
        if (item is Map<String, dynamic>) {
          _upsertUser(_userFromSummary(item));
        }
      }
    }
  }

  Future<void> _loadRegistrations() async {
    final res = await _client.getJson('/registrations');
    if (res is List) {
      _registrations
        ..clear()
        ..addAll(res.whereType<Map<String, dynamic>>().map(_registrationFromDto));
    }
  }

  Future<void> _loadDelegations() async {
    final res = await _client.getJson('/warden/delegations');
    if (res is List) {
      _absences.clear();
      for (final item in res.whereType<Map<String, dynamic>>()) {
        final status = (item['status']?.toString() ?? '').toUpperCase();
        if (status != 'APPROVED' && status != 'PENDING') continue;
        final hostelName = item['hostelName']?.toString() ?? '';
        final primary = _findOrStubUser(
          id: item['primaryWardenId']?.toString() ?? '',
          name: item['primaryWardenName']?.toString() ?? 'Warden',
          role: UserRole.warden,
          hostel: hostelName,
        );
        final cover = _findOrStubUser(
          id: item['actingWardenId']?.toString() ?? '',
          name: item['actingWardenName']?.toString() ?? 'Cover Warden',
          role: UserRole.warden,
          hostel: '',
        );
        final from = _parseDate(item['startDate']?.toString());
        final to = _parseDate(item['endDate']?.toString());
        _absences.add(WardenAbsence(warden: primary, from: from, to: to, cover: cover));
      }
    }
  }

  Future<void> _loadCrossHostelRequests() async {
    final res = await _client.getJson('/cross-hostel/access-requests');
    if (res is List) {
      _dataRequests
        ..clear()
        ..addAll(res.whereType<Map<String, dynamic>>().map(_crossHostelFromDto));
    }
  }

  Future<void> _loadAuditLogs() async {
    final res = await _client.getJson('/admin/audit-logs/cursor', query: {'size': '150'});
    if (res is Map<String, dynamic> && res['items'] is List) {
      _logs
        ..clear()
        ..addAll((res['items'] as List).whereType<Map<String, dynamic>>().map((j) {
          final actor = j['actorName']?.toString() ?? 'System';
          final onBehalf = j['onBehalfOfName']?.toString();
          return AuditLog(
            at: _parseInstant(j['createdAt']?.toString()),
            actor: (onBehalf != null && onBehalf.isNotEmpty)
                ? '$actor (on behalf of $onBehalf)'
                : actor,
            action: j['action']?.toString() ?? '',
          );
        }));
    }
  }

  // ------------------------------------------------------------ mutations

  @override
  Future<RequestResult> submitRegistrationAsync({
    required UserRole role,
    required String name,
    required String code,
    required String hostel,
    required String room,
    required String branch,
    required String yearSem,
    required String contact,
    required String clubName,
    required String password,
  }) async {
    if (password.length < 6) {
      return const RequestResult(false, 'Password must be at least 6 characters');
    }
    try {
      final res = await _client.postJson(
        '/auth/register',
        auth: false,
        body: {
          'role': _roleToApi(role),
          'name': name.trim(),
          'code': code.trim().toUpperCase(),
          'contact': contact.trim(),
          'hostelName': hostel,
          'hostelId': _hostelIdByName[hostel],
          'room': room.trim(),
          'branch': branch.trim(),
          'yearSem': yearSem.trim(),
          'clubName': clubName.trim(),
          'password': password,
        },
      ) as Map<String, dynamic>?;
      final msg = res?['message']?.toString() ??
          'Registration submitted. A Super Admin or Faculty will approve it.';
      return RequestResult(true, msg);
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> decideRegistrationAsync(Registration reg, bool approve, AppUser actor) async {
    try {
      final path = '/registrations/${reg.id}/${approve ? 'approve' : 'reject'}';
      await _client.patchJson(path);
      await refreshSessionData();
      return RequestResult(true, approve ? '${reg.name} approved' : '${reg.name} rejected');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> addHostelAsync({
    required String name,
    required String block,
    required String warden,
    required AppUser actor,
  }) async {
    try {
      await _client.postJson('/hostels', body: {
        'name': name.trim(),
        'blockLabel': block.trim(),
        'wardenName': warden.trim(),
      });
      await refreshSessionData();
      return RequestResult(true, 'Added hostel ${name.trim()}');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> assignRoleAsync(AppUser target, UserRole role, AppUser actor) async {
    try {
      final updatedJson = await _client.patchJson(
        '/admin/users/${target.id}/role',
        body: {'role': _roleToApi(role)},
      ) as Map<String, dynamic>;
      _upsertUser(_userFromSummary(updatedJson));
      await _fetchSafe(_loadAuditLogs);
      notifyListeners();
      return RequestResult(true, 'Assigned ${role.shortLabel} role to ${target.name}');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> setPermissionAsync(AppUser target, AppPermission perm, bool granted, AppUser actor) async {
    try {
      final updatedJson = await _client.patchJson(
        '/admin/users/${target.id}/permissions',
        body: {'permission': _permToApi(perm), 'granted': granted},
      ) as Map<String, dynamic>;
      _upsertUser(_userFromSummary(updatedJson));
      await _fetchSafe(_loadAuditLogs);
      notifyListeners();
      return RequestResult(true, '${granted ? 'Granted' : 'Removed'} "${perm.label}"');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> setActiveAsync(AppUser target, bool active, AppUser actor) async {
    try {
      final updatedJson = await _client.patchJson(
        '/admin/users/${target.id}/status',
        body: {'active': active},
      ) as Map<String, dynamic>;
      _upsertUser(_userFromSummary(updatedJson));
      await _fetchSafe(_loadAuditLogs);
      notifyListeners();
      return RequestResult(true, active ? 'Activated ${target.name}' : 'Deactivated ${target.name}');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> rotateJwtKeyAsync(AppUser actor) async {
    try {
      final res = await _client.postJson('/admin/security/jwt/rotate') as Map<String, dynamic>;
      _jwtKeyVersion = (res['keyVersion'] as num?)?.toInt() ?? (_jwtKeyVersion + 1);
      await _fetchSafe(_loadAuditLogs);
      notifyListeners();
      return RequestResult(true, 'Signing key rotated to v$_jwtKeyVersion');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> updateSettingsAsync({
    required AppUser actor,
    int? lateLimit,
    int? curfewHour,
    int? curfewMinute,
    int? graceMinutes,
    bool? pushNotifications,
    bool? maintenanceMode,
  }) async {
    try {
      final res = await _client.putJson('/admin/settings', body: {
        'lateEntryMonthlyLimit': lateLimit ?? _settings.lateEntryMonthlyLimit,
        'curfewHour': curfewHour ?? _settings.curfewHour,
        'curfewMinute': curfewMinute ?? _settings.curfewMinute,
        'graceMinutes': graceMinutes ?? _settings.graceMinutes,
        'pushNotificationsEnabled': pushNotifications ?? _settings.pushNotifications,
        'maintenanceMode': maintenanceMode ?? _settings.maintenanceMode,
      }) as Map<String, dynamic>;
      _applySettings(res);
      await _fetchSafe(_loadAuditLogs);
      notifyListeners();
      return const RequestResult(true, 'Settings saved');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<BarcodePass?> fetchMyBarcodePass(AppUser user) async {
    try {
      final res = await _client.getJson('/students/me/barcode');
      if (res is Map<String, dynamic>) {
        return BarcodePass(
          registrationNumber: res['registrationNumber']?.toString() ?? user.code,
          studentName: res['studentName']?.toString() ?? user.name,
          hostelName: res['hostelName']?.toString() ?? user.hostel,
          roomNumber: res['roomNumber']?.toString() ?? user.room,
          qrPayload: res['qrPayload']?.toString() ?? user.code,
          issuedAt: _parseInstant(res['issuedAt']?.toString()),
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<RequestResult> submitRequestAsync({
    required AppUser student,
    required RequestType type,
    required DateTime from,
    required DateTime to,
    required String reason,
    String arrivalTime = '',
    int? arrivalHour,
    int? arrivalMinute,
    bool emergencyOverride = false,
    String overrideReason = '',
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.length < 8) {
      return const RequestResult(false, 'Please write the reason (at least 8 characters)');
    }
    try {
      if (type == RequestType.lateEntry) {
        if (arrivalTime.trim().isEmpty && arrivalHour == null) {
          return const RequestResult(false, 'Choose your expected arrival time');
        }
        final hhmmss = _formatTime24(arrivalHour, arrivalMinute, arrivalTime);
        await _client.postJson('/late-entries', body: {
          'requestDate': _isoDate(from),
          'expectedReturnTime': hhmmss,
          'expectedReturnLabel': arrivalTime.trim(),
          'reason': cleanReason,
          'emergencyOverride': emergencyOverride,
          if (overrideReason.trim().isNotEmpty) 'overrideReason': overrideReason.trim(),
        });
      } else {
        await _client.postJson('/permissions', body: {
          'type': _permissionTypeToApi(type),
          'fromDate': _isoDate(from),
          'toDate': _isoDate(to),
          'reason': cleanReason,
        });
      }
      await refreshSessionData();
      return const RequestResult(true, 'Request submitted');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> cancelRequestAsync(LeaveRequest request) async {
    try {
      final path = request.type == RequestType.lateEntry
          ? '/late-entries/${request.id}/cancel'
          : '/permissions/${request.id}/cancel';
      await _client.patchJson(path);
      await refreshSessionData();
      return const RequestResult(true, 'Request cancelled');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> decideRequestAsync(
    LeaveRequest request,
    RequestStatus status,
    AppUser actor, {
    String note = '',
    bool emergencyOverride = false,
    String overrideReason = '',
  }) async {
    if (status == RequestStatus.pending) {
      return const RequestResult(false, 'Choose Approve or Reject');
    }
    final approve = status == RequestStatus.approved;
    final prefix = request.type == RequestType.lateEntry ? 'late-entries' : 'permissions';
    final path = '/$prefix/${request.id}/${approve ? 'approve' : 'reject'}';
    try {
      await _client.patchJson(path, body: {
        'note': note.trim(),
        'emergencyOverride': emergencyOverride,
        if (overrideReason.trim().isNotEmpty) 'overrideReason': overrideReason.trim(),
      });
      await refreshSessionData();
      return RequestResult(
        true,
        approve ? 'Approved for ${request.student.name}' : 'Rejected. ${request.student.name} has been told.',
      );
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<({GateScan? scan, String? error})> scanBarcodeAsync(
    String code, {
    required bool entering,
    String guard = 'Gate',
  }) async {
    try {
      final gateHostelId = _currentUser != null ? _hostelIdByName[_currentUser!.hostel] : null;
      final j = await _client.postJson('/gate/scan', body: {
        'token': code.trim(),
        'gateHostelId': ?gateHostelId,
        'action': entering ? 'ENTRY' : 'EXIT',
        'idempotencyKey': 'scan-${DateTime.now().microsecondsSinceEpoch}',
      }) as Map<String, dynamic>;
      final scan = _gateScanFromDto(j);
      _scans.insert(0, scan);
      if (scan.allowed) {
        _studentOutsideByCode[scan.student.code] = !scan.entering;
        if (scan.entering) _arrivedTodayCodes.add(scan.student.code);
      }
      await _fetchSafe(() async {
        final h = await _client.getJson('/hostels');
        if (h is List) _applyHostelDtos(h);
      });
      notifyListeners();
      return (scan: scan, error: null);
    } on ApiException catch (e) {
      return (scan: null, error: e.message);
    }
  }

  @override
  Future<({GateScan? scan, String? error})> scanStudentAsync(
    AppUser student, {
    required bool entering,
    String guard = 'Gate',
    String? correctionReason,
  }) async {
    try {
      final j = await _client.postJson('/gate/scan', body: {
        'studentCode': student.code,
        'action': entering ? 'ENTRY' : 'EXIT',
        if (correctionReason != null && correctionReason.trim().isNotEmpty)
          'correctionReason': correctionReason.trim(),
        'idempotencyKey': 'manual-${student.code}-${DateTime.now().microsecondsSinceEpoch}',
      }) as Map<String, dynamic>;
      final scan = _gateScanFromDto(j);
      _scans.insert(0, scan);
      if (scan.allowed) {
        _studentOutsideByCode[scan.student.code] = !scan.entering;
        if (scan.entering) _arrivedTodayCodes.add(scan.student.code);
      }
      await _fetchSafe(() async {
        final h = await _client.getJson('/hostels');
        if (h is List) _applyHostelDtos(h);
      });
      notifyListeners();
      return (scan: scan, error: null);
    } on ApiException catch (e) {
      return (scan: null, error: e.message);
    }
  }

  @override
  Future<({GateScan? scan, String? error})> simulateScanAsync({
    required bool entering,
    String guard = 'Gate',
  }) async {
    final all = students;
    if (all.isEmpty) {
      return (scan: null, error: 'No students found for this hostel');
    }
    final matching = all.where((s) => isOutside(s) == entering).toList();
    final pool = matching.isEmpty ? all : matching;
    final target = pool[_scans.length % pool.length];
    return scanStudentAsync(target, entering: entering, guard: guard);
  }

  @override
  Future<List<AppUser>> searchStudentsAsync(String query, {String? hostel}) async {
    try {
      final hid = hostel != null ? _hostelIdByName[hostel] : null;
      await _loadStudentsPage(size: 100, query: query.trim(), hostelId: hid);
      notifyListeners();
    } catch (_) {
      // Fall back to cached students on transient error.
    }
    return searchStudents(query, hostel: hostel);
  }

  @override
  Future<Map<String, AttendanceTotals>> fetchAttendanceReportAsync({
    required String hostelName,
    required String view,
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final hid = _hostelIdByName[hostelName];
      final res = await _client.getJson('/attendance/reports', query: {
        if (hid != null) 'hostelId': '$hid',
        'view': view,
        'from': _isoDate(from),
        'to': _isoDate(to),
      });
      if (res is List) {
        final out = <String, AttendanceTotals>{};
        for (final row in res.whereType<Map<String, dynamic>>()) {
          final label = row['label']?.toString() ?? '';
          final t = row['totals'];
          if (label.isNotEmpty && t is Map<String, dynamic>) {
            out[label] = AttendanceTotals(
              present: (t['present'] as num?)?.toInt() ?? 0,
              absent: (t['absent'] as num?)?.toInt() ?? 0,
              onLeave: (t['onLeave'] as num?)?.toInt() ?? 0,
            );
          }
        }
        return out;
      }
    } catch (_) {
      // Fallback below.
    }
    return super.fetchAttendanceReportAsync(
      hostelName: hostelName,
      view: view,
      from: from,
      to: to,
    );
  }

  @override
  Future<void> loadAttendanceSessionAsync(String hostelName, DateTime day) async {
    await _fetchSafe(() => _fetchAttendanceSessionRaw(hostelName, day));
    notifyListeners();
  }

  Future<void> _fetchAttendanceSessionRaw(String hostelName, DateTime day) async {
    final hid = _hostelIdByName[hostelName];
    final res = await _client.getJson('/attendance/hostel', query: {
      if (hid != null) 'hostelId': '$hid',
      'hostelName': hostelName,
      'date': _isoDate(day),
    });
    if (res is! Map<String, dynamic>) return;
    final marksMap = res['marksByStudentId'];
    final records = res['records'];
    final studentsInHostel = studentsOf(hostelName);
    final byUuid = <String, AppUser>{};
    for (final s in studentsInHostel) {
      final sid = _studentIdByCode[s.code];
      if (sid != null) byUuid[sid] = s;
      byUuid[s.id] = s;
    }

    if (records is List) {
      for (final r in records.whereType<Map<String, dynamic>>()) {
        final regNo = r['registrationNumber']?.toString() ?? '';
        final status = _attendanceStatusFromApi(r['status']?.toString());
        final match = studentsInHostel.where((s) => s.code == regNo).toList();
        if (match.isNotEmpty) {
          _attendance[_attendanceKey(match.first.id, day)] = status;
        }
      }
    } else if (marksMap is Map) {
      marksMap.forEach((key, val) {
        final student = byUuid[key.toString()];
        if (student != null) {
          _attendance[_attendanceKey(student.id, day)] = _attendanceStatusFromApi(val?.toString());
        }
      });
    }
  }

  @override
  Future<RequestResult> saveAttendanceAsync({
    required String hostelName,
    required DateTime day,
    required Map<String, AttendanceStatus> marks,
    required AppUser actor,
    String? correctionReason,
  }) async {
    if (marks.isEmpty) {
      return const RequestResult(false, 'No attendance marks to save');
    }
    final byId = {for (final s in studentsOf(hostelName)) s.id: s};
    final items = <Map<String, dynamic>>[];
    for (final entry in marks.entries) {
      final student = byId[entry.key];
      if (student == null) continue;
      final sid = _studentIdByCode[student.code];
      items.add({
        'studentId': ?sid,
        'registrationNumber': student.code,
        'status': _attendanceStatusToApi(entry.value),
      });
    }
    if (items.isEmpty) {
      return const RequestResult(false, 'No students matched');
    }
    try {
      final res = await _client.postJson('/attendance/records', body: {
        if (_hostelIdByName[hostelName] != null) 'hostelId': _hostelIdByName[hostelName],
        'hostelName': hostelName,
        'date': _isoDate(day),
        'marks': items,
        if (correctionReason != null && correctionReason.trim().isNotEmpty)
          'correctionReason': correctionReason.trim(),
      }) as Map<String, dynamic>;
      final saved = (res['saved'] as num?)?.toInt() ?? items.length;
      await _fetchSafe(() => _fetchAttendanceSessionRaw(hostelName, day));
      notifyListeners();
      return RequestResult(true, 'Saved $saved attendance records');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<ImportReport> importAttendanceAsync({
    required String hostelName,
    required DateTime day,
    required List<AttendanceImportRow> rows,
    required AppUser actor,
  }) async {
    try {
      final res = await _client.postJson('/attendance/bulk-upload', body: {
        if (_hostelIdByName[hostelName] != null) 'hostelId': _hostelIdByName[hostelName],
        'hostelName': hostelName,
        'date': _isoDate(day),
        'rows': rows
            .map((r) => {
                  'registrationNumber': r.code,
                  'status': _attendanceStatusToApi(r.status),
                })
            .toList(),
      }) as Map<String, dynamic>;
      final imported = (res['imported'] as num?)?.toInt() ?? 0;
      final issues = <ImportIssue>[];
      if (res['issues'] is List) {
        for (final i in (res['issues'] as List).whereType<Map<String, dynamic>>()) {
          issues.add(ImportIssue(
            row: (i['row'] as num?)?.toInt() ?? 0,
            message: i['message']?.toString() ?? 'Invalid row',
          ));
        }
      }
      await _fetchSafe(() => _fetchAttendanceSessionRaw(hostelName, day));
      notifyListeners();
      return ImportReport(imported: imported, issues: issues);
    } on ApiException catch (e) {
      return ImportReport(issues: [ImportIssue(row: 0, message: e.message)]);
    }
  }

  @override
  Future<ImportReport> importStudentsCsvAsync({
    required String fileName,
    required String csvContent,
    required List<StudentImportRow> fallbackRows,
    required AppUser actor,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final res = await _client.postJson(
        '/imports/students',
        query: {'async': 'true'},
        body: {
          'fileName': fileName,
          'csvContent': csvContent,
          'idempotencyKey': 'csv-${fileName.hashCode}-${DateTime.now().millisecondsSinceEpoch}',
        },
      ) as Map<String, dynamic>;

      var job = res;
      final jobId = job['id']?.toString();
      _lastImportJobId = jobId;
      var attempts = 0;
      while (jobId != null &&
          attempts < 60 &&
          (job['status'] == 'PENDING' || job['status'] == 'PROCESSING')) {
        onProgress?.call(((job['progress'] as num?)?.toDouble() ?? 0.2).clamp(0.0, 0.95));
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final polled = await _client.getJson('/imports/$jobId');
        if (polled is Map<String, dynamic>) {
          job = polled;
        }
        attempts++;
      }

      onProgress?.call(1.0);
      final issues = <ImportIssue>[];
      if (job['issues'] is List) {
        for (final i in (job['issues'] as List).whereType<Map<String, dynamic>>()) {
          issues.add(ImportIssue(
            row: (i['row'] as num?)?.toInt() ?? 0,
            message: i['message']?.toString() ?? 'Import error',
          ));
        }
      }
      final imported = (job['successCount'] as num?)?.toInt() ?? 0;
      await refreshSessionData();
      return ImportReport(imported: imported, issues: issues);
    } on ApiException catch (e) {
      return ImportReport(issues: [ImportIssue(row: 0, message: e.message)]);
    }
  }

  @override
  Future<String?> fetchImportErrorsCsvAsync([String? jobId]) async {
    final targetId = jobId ?? _lastImportJobId;
    if (targetId == null || targetId.isEmpty) return null;
    try {
      return await _client.getText('/imports/$targetId/errors/csv');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<AppUser>> fetchCoverSuggestionsAsync(
    AppUser absent,
    DateTime from,
    DateTime to,
  ) async {
    try {
      final list = await _client.getJson('/warden/delegations/suggestions', query: {
        'from': _isoDate(from),
        'to': _isoDate(to),
      });
      if (list is List) {
        final result = <AppUser>[];
        for (final j in list.whereType<Map<String, dynamic>>()) {
          final uid = j['userId']?.toString() ?? '';
          final hostelName = j['hostelName']?.toString() ?? '';
          final u = AppUser(
            id: uid,
            name: j['name']?.toString() ?? '',
            code: j['code']?.toString() ?? '',
            role: UserRole.warden,
            hostel: hostelName,
            block: j['blockLabel']?.toString() ?? '',
          );
          _upsertUser(u);
          _coverMetaByUserId[uid] = (
            distance: (j['blockDistance'] as num?)?.toInt() ?? 1,
            pending: (j['pendingRequests'] as num?)?.toInt() ?? 0,
          );
          result.add(u);
        }
        return result;
      }
    } catch (_) {
      // Fallback to local suggestion heuristic below.
    }
    return suggestCovers(absent, from, to);
  }

  @override
  Future<RequestResult> markAbsentAsync({
    required AppUser warden,
    required DateTime from,
    required DateTime to,
    required AppUser cover,
    required AppUser actor,
    String? reason,
  }) async {
    try {
      await _client.postJson('/warden/delegations', body: {
        'actingWardenId': cover.id,
        if (_hostelIdByName[warden.hostel] != null) 'hostelId': _hostelIdByName[warden.hostel],
        'startDate': _isoDate(from),
        'endDate': _isoDate(to),
        'reason': reason ?? 'Warden absence delegation',
        'requireApproval': false,
      });
      await refreshSessionData();
      return RequestResult(true, '${cover.name} will cover ${warden.hostel}');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> submitDataRequestAsync({
    required AppUser requester,
    required String targetHostel,
    required DataScope scope,
    required int days,
    required String reason,
  }) async {
    try {
      await _client.postJson('/cross-hostel/access-requests', body: {
        if (_hostelIdByName[targetHostel] != null) 'targetHostelId': _hostelIdByName[targetHostel],
        'targetHostelName': targetHostel,
        'scope': _scopeToApi(scope),
        'days': days,
        'reason': reason.trim(),
      });
      await refreshSessionData();
      final targetWarden = wardenOf(targetHostel)?.name ?? targetHostel;
      return RequestResult(true, 'Request sent to $targetWarden');
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<RequestResult> decideDataRequestAsync(
    DataRequest request,
    RequestStatus status,
    AppUser actor,
  ) async {
    if (status == RequestStatus.pending) {
      return const RequestResult(false, 'Choose Approve or Reject');
    }
    final approve = status == RequestStatus.approved;
    try {
      await _client.patchJson('/cross-hostel/access-requests/${request.id}/${approve ? 'approve' : 'reject'}');
      await refreshSessionData();
      return RequestResult(
        true,
        approve ? 'Access granted for ${request.days} day(s)' : 'Request rejected',
      );
    } on ApiException catch (e) {
      return RequestResult(false, e.message);
    }
  }

  @override
  Future<CrossHostelDataBundle?> fetchCrossHostelDataAsync(DataRequest request) async {
    try {
      final res = await _client.getJson('/cross-hostel/access-requests/${request.id}/data');
      if (res is! Map<String, dynamic>) return null;
      final reqDto = res['request'] is Map<String, dynamic>
          ? _crossHostelFromDto(res['request'] as Map<String, dynamic>)
          : request;

      final roster = <AppUser>[];
      if (res['roster'] is List) {
        for (final item in (res['roster'] as List).whereType<Map<String, dynamic>>()) {
          _absorbStudentDto(item);
          roster.add(_userFromStudentDto(item));
        }
      }

      final gateLogs = <GateScan>[];
      if (res['gateLogs'] is List) {
        for (final item in (res['gateLogs'] as List).whereType<Map<String, dynamic>>()) {
          gateLogs.add(_gateScanFromDto(item));
        }
      }

      final leaves = <LeaveRequest>[];
      if (res['leaves'] is List) {
        for (final item in (res['leaves'] as List).whereType<Map<String, dynamic>>()) {
          leaves.add(_requestFromDto(item));
        }
      }

      return CrossHostelDataBundle(
        request: reqDto,
        roster: roster,
        gateLogs: gateLogs,
        leaves: leaves,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> exportAuditLogsCsvAsync({String query = ''}) async {
    try {
      return await _client.getText('/admin/audit-logs/export', query: {
        if (query.isNotEmpty) 'q': query,
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> exportAttendanceReportCsvAsync({
    required String hostelName,
    required String view,
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final hid = _hostelIdByName[hostelName];
      return await _client.getText('/attendance/reports/export', query: {
        if (hid != null) 'hostelId': '$hid',
        'view': view,
        'from': _isoDate(from),
        'to': _isoDate(to),
      });
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> exportReportsCsvAsync() async {
    try {
      return await _client.getText('/reports/export');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> markAllReadAsync(AppUser user) async {
    markAllRead(user);
    await _fetchSafe(() => _client.patchJson('/notifications/read-all'));
  }

  @override
  Future<void> markReadAsync(AppNotice notice) async {
    markRead(notice);
    await _fetchSafe(() => _client.patchJson('/notifications/${notice.id}/read'));
  }

  // ------------------------------------------------------------ JSON mappers

  void _applyHostelDtos(List<dynamic> list) {
    final mapped = <Hostel>[];
    for (final raw in list.whereType<Map<String, dynamic>>()) {
      final id = (raw['id'] as num?)?.toInt();
      final name = raw['name']?.toString() ?? '';
      if (name.isEmpty) continue;
      final block = raw['blockLabel']?.toString() ?? 'Block A';
      final wardenName = raw['wardenName']?.toString() ?? 'Not assigned';
      final coordName = raw['coordinatorName']?.toString() ?? 'Not assigned';
      if (id != null) _hostelIdByName[name] = id;
      _hostelMetaByName[name] = _RemoteHostelMeta(
        id: id ?? 0,
        name: name,
        block: block,
        wardenName: wardenName,
        coordinatorName: coordName,
        studentCount: (raw['studentCount'] as num?)?.toInt() ?? 0,
        insideCount: (raw['insideCount'] as num?)?.toInt() ?? 0,
        outsideCount: (raw['outsideCount'] as num?)?.toInt() ?? 0,
        pendingRequests: (raw['pendingRequests'] as num?)?.toInt() ?? 0,
      );

      final rawAmenities = (raw['amenities'] is List)
          ? (raw['amenities'] as List).map((e) => e.toString()).toList()
          : const <String>[];
      mapped.add(
        Hostel(
          name: name,
          block: block,
          warden: wardenName,
          description: raw['description']?.toString() ?? '',
          rating: (raw['rating'] as num?)?.toDouble() ?? 4.5,
          floors: (raw['floorsCount'] as num?)?.toInt() ?? 4,
          beds: (raw['bedsPerRoom'] as num?)?.toInt() ?? 2,
          amenities: rawAmenities.isEmpty ? _sharedAmenities : rawAmenities.map(_amenityFromName).toList(),
        ),
      );
    }
    if (mapped.isNotEmpty) {
      _hostels
        ..clear()
        ..addAll(mapped);
    }
  }

  Amenity _amenityFromName(String label) {
    final l = label.toLowerCase();
    if (l.contains('wi-fi') || l.contains('wifi')) return Amenity(label, Icons.wifi);
    if (l.contains('study') || l.contains('reading')) return Amenity(label, Icons.menu_book);
    if (l.contains('laundry')) return Amenity(label, Icons.local_laundry_service);
    if (l.contains('gym') || l.contains('fitness')) return Amenity(label, Icons.fitness_center);
    return Amenity(label, Icons.check_circle_outline);
  }

  void _applySettings(Map<String, dynamic> j) {
    _settings.lateEntryMonthlyLimit = (j['lateEntryMonthlyLimit'] as num?)?.toInt() ?? 5;
    _settings.curfewHour = (j['curfewHour'] as num?)?.toInt() ?? 22;
    _settings.curfewMinute = (j['curfewMinute'] as num?)?.toInt() ?? 0;
    _settings.graceMinutes = (j['graceMinutes'] as num?)?.toInt() ?? 10;
    _settings.pushNotifications = (j['pushNotificationsEnabled'] as bool?) ?? true;
    _settings.maintenanceMode = (j['maintenanceMode'] as bool?) ?? false;
  }

  void _applyNotificationsPage(dynamic j) {
    if (j is! Map<String, dynamic> || j['items'] is! List) return;
    _notices.clear();
    for (final item in (j['items'] as List).whereType<Map<String, dynamic>>()) {
      final n = AppNotice(
        id: item['id']?.toString() ?? '',
        recipientKey: item['recipientKey']?.toString() ?? '',
        title: item['title']?.toString() ?? '',
        body: item['body']?.toString() ?? '',
        kind: _noticeKindFromApi(item['kind']?.toString()),
        at: _parseInstant(item['createdAt']?.toString()),
      )..read = (item['read'] as bool?) ?? false;
      _notices.add(n);
    }
  }

  void _applyGateEventsPage(dynamic j) {
    if (j is! Map<String, dynamic> || j['items'] is! List) return;
    _scans.clear();
    for (final item in (j['items'] as List).whereType<Map<String, dynamic>>()) {
      _scans.add(_gateScanFromDto(item));
    }
  }

  void _applyStudentAttendanceList(String studentUserId, dynamic j) {
    final List<dynamic> records;
    if (j is List) {
      records = j;
    } else if (j is Map<String, dynamic> && j['records'] is List) {
      records = j['records'] as List;
    } else {
      return;
    }
    for (final item in records.whereType<Map<String, dynamic>>()) {
      final date = _parseDate(item['date']?.toString());
      final status = _attendanceStatusFromApi(item['status']?.toString());
      _attendance[_attendanceKey(studentUserId, date)] = status;
    }
  }

  void _upsertUser(AppUser user) {
    final idx = _users.indexWhere(
      (u) => u.id == user.id || (u.code.isNotEmpty && u.code == user.code),
    );
    if (idx == -1) {
      _users.add(user);
    } else {
      final existing = _users[idx];
      _users[idx] = AppUser(
        id: existing.id.isNotEmpty ? existing.id : user.id,
        name: user.name.isNotEmpty ? user.name : existing.name,
        code: user.code.isNotEmpty ? user.code : existing.code,
        role: user.role,
        hostel: user.hostel.isNotEmpty ? user.hostel : existing.hostel,
        room: user.room.isNotEmpty ? user.room : existing.room,
        block: user.block.isNotEmpty ? user.block : existing.block,
        branch: user.branch.isNotEmpty ? user.branch : existing.branch,
        yearSem: user.yearSem.isNotEmpty ? user.yearSem : existing.yearSem,
        contact: user.contact.isNotEmpty ? user.contact : existing.contact,
        clubName: user.clubName.isNotEmpty ? user.clubName : existing.clubName,
        active: user.active,
        permissions: user.permissions,
      );
    }
  }

  void _absorbStudentDto(Map<String, dynamic> j) {
    final code = j['registrationNumber']?.toString() ?? '';
    final sid = j['id']?.toString() ?? '';
    if (code.isNotEmpty && sid.isNotEmpty) {
      _studentIdByCode[code] = sid;
    }
    if (code.isNotEmpty) {
      _studentOutsideByCode[code] = (j['outside'] as bool?) ?? false;
      final used = (j['lateEntriesUsedThisMonth'] as num?)?.toInt();
      if (used != null) _usedLateByCode[code] = used;
      final att = j['attendance7Days'];
      if (att is Map<String, dynamic>) {
        _attendance7DaysByCode[code] = AttendanceTotals(
          present: (att['present'] as num?)?.toInt() ?? 0,
          absent: (att['absent'] as num?)?.toInt() ?? 0,
          onLeave: (att['onLeave'] as num?)?.toInt() ?? 0,
        );
      }
    }
    _upsertUser(_userFromStudentDto(j));
  }

  AppUser _userFromStudentDto(Map<String, dynamic> j) {
    final userId = j['userId']?.toString();
    final studentId = j['id']?.toString() ?? '';
    return AppUser(
      id: (userId != null && userId.isNotEmpty) ? userId : studentId,
      name: j['name']?.toString() ?? '',
      code: j['registrationNumber']?.toString() ?? '',
      role: UserRole.student,
      hostel: j['hostelName']?.toString() ?? '',
      room: j['roomNumber']?.toString() ?? '',
      block: j['blockLabel']?.toString() ?? '',
      branch: j['department']?.toString() ?? '',
      yearSem: j['yearSemester']?.toString() ?? '',
      contact: j['contact']?.toString() ?? '',
      active: (j['active'] as bool?) ?? true,
    );
  }

  AppUser _userFromSummary(Map<String, dynamic> j) {
    final perms = <AppPermission>{};
    if (j['permissions'] is List) {
      for (final p in j['permissions'] as List) {
        final mapped = _permFromApi(p?.toString());
        if (mapped != null) perms.add(mapped);
      }
    }
    final role = _roleFromApi(j['role']?.toString());
    final code = j['code']?.toString() ?? '';
    final movement = j['movementStatus']?.toString() ?? '';
    if (code.isNotEmpty && role == UserRole.student) {
      _studentOutsideByCode[code] = movement == 'OUTSIDE_HOSTEL' || movement == 'ON_APPROVED_LEAVE';
    }
    return AppUser(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      code: code,
      role: role,
      hostel: j['hostelName']?.toString() ?? '',
      room: j['room']?.toString() ?? '',
      block: j['block']?.toString() ?? '',
      branch: j['branch']?.toString() ?? '',
      yearSem: j['yearSem']?.toString() ?? '',
      contact: j['contact']?.toString() ?? '',
      clubName: j['clubName']?.toString() ?? '',
      active: (j['active'] as bool?) ?? true,
      permissions: perms,
    );
  }

  LeaveRequest _requestFromDto(Map<String, dynamic> j) {
    final studentCode = j['studentCode']?.toString() ?? '';
    final studentUid = j['studentUserId']?.toString();
    final studentId = j['studentId']?.toString() ?? '';
    if (studentCode.isNotEmpty && studentId.isNotEmpty) {
      _studentIdByCode[studentCode] = studentId;
    }
    final student = AppUser(
      id: (studentUid != null && studentUid.isNotEmpty) ? studentUid : studentId,
      name: j['studentName']?.toString() ?? '',
      code: studentCode,
      role: UserRole.student,
      hostel: j['hostelName']?.toString() ?? '',
      block: j['blockLabel']?.toString() ?? '',
      room: j['roomNumber']?.toString() ?? '',
      branch: j['branch']?.toString() ?? '',
      yearSem: j['yearSem']?.toString() ?? '',
    );

    final type = _requestTypeFromApi(j['category']?.toString(), j['requestType']?.toString());
    final rawStatus = j['status']?.toString() ?? 'PENDING';
    final used = (j['usedThisMonth'] as num?)?.toInt();
    if (used != null && type == RequestType.lateEntry && studentCode.isNotEmpty) {
      _usedLateByCode[studentCode] = used;
    }
    final arrived = (j['arrivedToday'] as bool?) ?? false;
    if (arrived && studentCode.isNotEmpty) {
      _arrivedTodayCodes.add(studentCode);
    }

    return LeaveRequest(
      id: j['id']?.toString() ?? '',
      student: student,
      type: type,
      from: _parseDate(j['fromDate']?.toString()),
      to: _parseDate(j['toDate']?.toString()),
      reason: j['reason']?.toString() ?? '',
      arrivalTime: j['arrivalTime']?.toString() ?? '',
      status: _requestStatusFromApi(rawStatus),
      createdAt: _parseInstant(j['createdAt']?.toString()),
      usedThisMonth: used,
      monthlyLimit: (j['monthlyLimit'] as num?)?.toInt(),
      arrivedToday: arrived,
      emergencyOverride: (j['emergencyOverride'] as bool?) ?? false,
      backendStatus: rawStatus,
    )
      ..decidedBy = j['decidedBy']?.toString() ?? ''
      ..decisionNote = j['decisionNote']?.toString() ?? '';
  }

  GateScan _gateScanFromDto(Map<String, dynamic> j) {
    final code = j['studentCode']?.toString() ?? '';
    final student = _findOrStubUser(
      id: j['studentId']?.toString() ?? code,
      name: j['studentName']?.toString() ?? 'Student',
      code: code,
      role: UserRole.student,
      hostel: j['hostelName']?.toString() ?? '',
      room: j['roomNumber']?.toString() ?? '',
    );
    return GateScan(
      student: student,
      entering: (j['entering'] as bool?) ?? (j['action']?.toString() == 'ENTRY'),
      at: _parseInstant(j['scannedAt']?.toString()),
      allowed: (j['allowed'] as bool?) ?? false,
      reason: j['reason']?.toString(),
      guard: j['guardName']?.toString() ?? 'Gate',
      statusColor: j['statusColor']?.toString() ?? '',
    );
  }

  Registration _registrationFromDto(Map<String, dynamic> j) {
    final reg = Registration(
      id: j['id']?.toString() ?? '',
      role: _roleFromApi(j['role']?.toString()),
      name: j['name']?.toString() ?? '',
      code: j['code']?.toString() ?? '',
      hostel: j['hostelName']?.toString() ?? '',
      room: j['room']?.toString() ?? '',
      branch: j['branch']?.toString() ?? '',
      yearSem: j['yearSem']?.toString() ?? '',
      contact: j['contact']?.toString() ?? '',
      clubName: j['clubName']?.toString() ?? '',
      submittedAt: _parseInstant(j['submittedAt']?.toString()),
    );
    reg.status = _requestStatusFromApi(j['status']?.toString());
    return reg;
  }

  DataRequest _crossHostelFromDto(Map<String, dynamic> j) {
    final requester = _findOrStubUser(
      id: j['requesterId']?.toString() ?? '',
      name: j['requesterName']?.toString() ?? 'Warden',
      role: UserRole.warden,
      hostel: j['requesterHostel']?.toString() ?? '',
    );
    final req = DataRequest(
      id: j['id']?.toString() ?? '',
      requester: requester,
      targetHostel: j['targetHostelName']?.toString() ?? '',
      scope: _scopeFromApi(j['scope']?.toString()),
      days: (j['days'] as num?)?.toInt() ?? 1,
      reason: j['reason']?.toString() ?? '',
      createdAt: _parseInstant(j['createdAt']?.toString()),
    );
    req.status = _requestStatusFromApi(j['status']?.toString());
    final exp = j['expiresAt']?.toString();
    if (exp != null && exp.isNotEmpty) {
      req.expiresAt = _parseInstant(exp);
    }
    return req;
  }

  AppUser _findOrStubUser({
    required String id,
    required String name,
    String code = '',
    required UserRole role,
    required String hostel,
    String room = '',
  }) {
    for (final u in _users) {
      if ((id.isNotEmpty && u.id == id) || (code.isNotEmpty && u.code == code)) {
        return u;
      }
    }
    return AppUser(id: id, name: name, code: code, role: role, hostel: hostel, room: room);
  }

  // ------------------------------------------------------------ enum / date conversions

  static UserRole _roleFromApi(String? r) => switch ((r ?? '').toUpperCase()) {
        'STUDENT' => UserRole.student,
        'STUDENT_COORDINATOR' => UserRole.coordinator,
        'STUDENT_AFFAIRS' => UserRole.admin,
        'HOSTEL_WARDEN' => UserRole.warden,
        'GATE_GUARD' => UserRole.guard,
        'SUPER_ADMIN' => UserRole.superAdmin,
        _ => UserRole.student,
      };

  static String _roleToApi(UserRole r) => switch (r) {
        UserRole.student => 'STUDENT',
        UserRole.coordinator => 'STUDENT_COORDINATOR',
        UserRole.admin => 'STUDENT_AFFAIRS',
        UserRole.warden => 'HOSTEL_WARDEN',
        UserRole.guard => 'GATE_GUARD',
        UserRole.superAdmin => 'SUPER_ADMIN',
      };

  static AppPermission? _permFromApi(String? p) => switch ((p ?? '').toUpperCase()) {
        'APPROVE_REGISTRATIONS' => AppPermission.approveRegistrations,
        'UPLOAD_STUDENTS' => AppPermission.uploadStudents,
        'APPROVE_LATE_ENTRIES' => AppPermission.approveLateEntries,
        'VIEW_REPORTS' => AppPermission.viewReports,
        'MANAGE_HOSTELS' => AppPermission.manageHostels,
        'MANAGE_SETTINGS' => AppPermission.manageSettings,
        _ => null,
      };

  static String _permToApi(AppPermission p) => switch (p) {
        AppPermission.approveRegistrations => 'APPROVE_REGISTRATIONS',
        AppPermission.uploadStudents => 'UPLOAD_STUDENTS',
        AppPermission.approveLateEntries => 'APPROVE_LATE_ENTRIES',
        AppPermission.viewReports => 'VIEW_REPORTS',
        AppPermission.manageHostels => 'MANAGE_HOSTELS',
        AppPermission.manageSettings => 'MANAGE_SETTINGS',
      };

  static RequestType _requestTypeFromApi(String? category, String? requestType) {
    final t = (requestType ?? category ?? '').toUpperCase();
    return switch (t) {
      'LATE_ENTRY' => RequestType.lateEntry,
      'LEAVE' => RequestType.leave,
      'OUTING' => RequestType.outing,
      _ => RequestType.permission,
    };
  }

  static String _permissionTypeToApi(RequestType t) => switch (t) {
        RequestType.permission => 'PERMISSION',
        RequestType.leave => 'LEAVE',
        RequestType.outing => 'OUTING',
        RequestType.lateEntry => 'OUTING',
      };

  static RequestStatus _requestStatusFromApi(String? s) => switch ((s ?? '').toUpperCase()) {
        'APPROVED' || 'COMPLETED' => RequestStatus.approved,
        'REJECTED' || 'CANCELLED' || 'EXPIRED' => RequestStatus.rejected,
        _ => RequestStatus.pending,
      };

  static NoticeKind _noticeKindFromApi(String? k) => switch ((k ?? '').toUpperCase()) {
        'APPROVAL' => NoticeKind.approval,
        'REJECTION' => NoticeKind.rejection,
        'ALERT' => NoticeKind.alert,
        _ => NoticeKind.info,
      };

  static DataScope _scopeFromApi(String? s) => switch ((s ?? '').toUpperCase()) {
        'GATE_LOGS' => DataScope.gateLogs,
        'LEAVES' => DataScope.leaves,
        _ => DataScope.roster,
      };

  static String _scopeToApi(DataScope s) => switch (s) {
        DataScope.roster => 'ROSTER',
        DataScope.gateLogs => 'GATE_LOGS',
        DataScope.leaves => 'LEAVES',
      };

  static AttendanceStatus _attendanceStatusFromApi(String? s) => switch ((s ?? '').toUpperCase()) {
        'ABSENT' => AttendanceStatus.absent,
        'ON_LEAVE' => AttendanceStatus.onLeave,
        _ => AttendanceStatus.present,
      };

  static String _attendanceStatusToApi(AttendanceStatus s) => switch (s) {
        AttendanceStatus.present => 'PRESENT',
        AttendanceStatus.absent => 'ABSENT',
        AttendanceStatus.onLeave => 'ON_LEAVE',
      };

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return DateTime.now();
    return DateTime.tryParse(raw) ?? DateTime.now();
  }

  static DateTime _parseInstant(String? raw) {
    if (raw == null || raw.isEmpty) return DateTime.now();
    final dt = DateTime.tryParse(raw);
    return dt?.toLocal() ?? DateTime.now();
  }

  static String _formatTime24(int? hour, int? minute, String label) {
    if (hour != null && minute != null) {
      return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:00';
    }
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$', caseSensitive: false).firstMatch(label.trim());
    if (m != null) {
      var h = int.parse(m.group(1)!);
      final min = int.parse(m.group(2)!);
      final ampm = (m.group(3) ?? '').toUpperCase();
      if (ampm == 'PM' && h < 12) h += 12;
      if (ampm == 'AM' && h == 12) h = 0;
      return '${h.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}:00';
    }
    return '22:30:00';
  }
}
