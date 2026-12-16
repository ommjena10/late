import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('ApiClient serializes concurrent 401 token refreshes so refresh token is used once', () async {
    var refreshCalls = 0;
    var protectedCalls = 0;

    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/auth/refresh')) {
        refreshCalls++;
        return http.Response(
          jsonEncode({
            'accessToken': 'access-v2',
            'refreshToken': 'refresh-v2',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      protectedCalls++;
      final auth = request.headers['Authorization'];
      if (auth == 'Bearer access-v1') {
        return http.Response(
          jsonEncode({'message': 'Expired'}),
          401,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'ok': true, 'token': auth}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final client = ApiClient(client: mockHttp, baseUrl: 'http://localhost:8080');
    client.setTokens(accessToken: 'access-v1', refreshToken: 'refresh-v1');

    final results = await Future.wait([
      client.getJson('/auth/me'),
      client.getJson('/hostels'),
    ]);

    expect(refreshCalls, 1);
    expect(protectedCalls, 4);
    expect((results[0] as Map<String, dynamic>)['token'], 'Bearer access-v2');
    expect((results[1] as Map<String, dynamic>)['token'], 'Bearer access-v2');
  });

  test('ApiStore signs in, parses student attendance records, barcode pass, and keyset gate scan', () async {
    final requestsSeen = <String>[];

    final mockHttp = MockClient((request) async {
      final path = request.url.path;
      requestsSeen.add('${request.method} $path');

      if (path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'accessToken': 'jwt-1',
            'refreshToken': 'ref-1',
            'user': {
              'id': 'u-1',
              'code': '21CS101',
              'name': 'Aarav Sharma',
              'role': 'STUDENT',
              'hostelId': 1,
              'hostelName': 'Sunrise Hostel',
              'block': 'Block A',
              'room': '204',
              'branch': 'CSE',
              'yearSem': '3rd / 6',
              'contact': 'aarav@college.edu',
              'active': true,
              'permissions': <String>[],
              'movementStatus': 'INSIDE_HOSTEL',
            },
          }),
          200,
        );
      }
      if (path.endsWith('/auth/me')) {
        return http.Response(
          jsonEncode({
            'id': 'u-1',
            'code': '21CS101',
            'name': 'Aarav Sharma',
            'role': 'STUDENT',
            'hostelId': 1,
            'hostelName': 'Sunrise Hostel',
            'block': 'Block A',
            'room': '204',
            'active': true,
            'permissions': <String>[],
            'movementStatus': 'INSIDE_HOSTEL',
          }),
          200,
        );
      }
      if (path.endsWith('/hostels')) {
        return http.Response(
          jsonEncode([
            {
              'id': 1,
              'name': 'Sunrise Hostel',
              'blockLabel': 'Block A',
              'wardenName': 'Mr. Suresh Kumar',
              'coordinatorName': 'Rohan Mehta',
              'description': 'North campus block',
              'rating': 4.6,
              'floorsCount': 4,
              'bedsPerRoom': 2,
              'amenities': ['Free Wi-Fi'],
              'studentCount': 16,
              'insideCount': 15,
              'outsideCount': 1,
              'pendingRequests': 2,
            },
          ]),
          200,
        );
      }
      if (path.endsWith('/admin/settings')) {
        return http.Response(
          jsonEncode({
            'lateEntryMonthlyLimit': 5,
            'curfewHour': 22,
            'curfewMinute': 0,
            'graceMinutes': 10,
            'pushNotificationsEnabled': true,
            'maintenanceMode': false,
          }),
          200,
        );
      }
      if (path.endsWith('/notifications/cursor')) {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'n-1',
                'recipientKey': 'user:u-1',
                'title': 'Late entry approved',
                'body': 'Expected back at 10:30 PM.',
                'kind': 'APPROVAL',
                'read': false,
                'createdAt': '2026-12-16T05:00:00Z',
              },
            ],
            'nextCursor': null,
            'hasNext': false,
          }),
          200,
        );
      }
      if (path.endsWith('/students/me')) {
        return http.Response(
          jsonEncode({
            'id': 'st-1',
            'userId': 'u-1',
            'registrationNumber': '21CS101',
            'name': 'Aarav Sharma',
            'hostelId': 1,
            'hostelName': 'Sunrise Hostel',
            'blockLabel': 'Block A',
            'roomNumber': '204',
            'outside': false,
            'active': true,
            'lateEntriesUsedThisMonth': 3,
          }),
          200,
        );
      }
      if (path.endsWith('/late-entries/my-quota')) {
        return http.Response(jsonEncode({'approvedCount': 3, 'limit': 5, 'remaining': 2}), 200);
      }
      if (path.endsWith('/permissions/my-requests') || path.endsWith('/late-entries/my-requests')) {
        return http.Response(jsonEncode([]), 200);
      }
      if (path.endsWith('/gate/recent-events/cursor')) {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': 'g-1',
                'studentId': 'st-1',
                'studentCode': '21CS101',
                'studentName': 'Aarav Sharma',
                'hostelId': 1,
                'hostelName': 'Sunrise Hostel',
                'roomNumber': '204',
                'action': 'ENTRY',
                'entering': true,
                'allowed': true,
                'statusColor': 'ORANGE',
                'reason': 'Approved late entry',
                'guardName': 'Ramesh Yadav',
                'scannedAt': '2026-12-16T05:10:00Z',
              },
            ],
            'nextCursor': null,
            'hasNext': false,
          }),
          200,
        );
      }
      if (path.endsWith('/students/me/attendance')) {
        final today = DateTime.now();
        final iso =
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        return http.Response(
          jsonEncode({
            'summary': {'present': 1, 'absent': 0, 'onLeave': 0, 'marked': 1, 'percent': 100.0},
            'records': [
              {
                'id': 'att-1',
                'studentId': 'st-1',
                'registrationNumber': '21CS101',
                'studentName': 'Aarav Sharma',
                'roomNumber': '204',
                'date': iso,
                'status': 'PRESENT',
              },
            ],
          }),
          200,
        );
      }
      if (path.endsWith('/students/me/barcode')) {
        return http.Response(
          jsonEncode({
            'registrationNumber': '21CS101',
            'studentName': 'Aarav Sharma',
            'hostelName': 'Sunrise Hostel',
            'roomNumber': '204',
            'qrPayload': 'HMS-opaque-token.sig',
            'issuedAt': '2026-12-16T05:00:00Z',
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });

    final store = ApiStore(client: ApiClient(client: mockHttp, baseUrl: 'http://localhost:8080'));
    final loginRes = await store.signInAsync(
      identifier: '',
      password: '',
      fallbackRole: UserRole.student,
    );

    expect(loginRes.ok, isTrue);
    expect(store.currentUser?.code, '21CS101');
    expect(store.lateEntriesUsedThisMonth(store.currentUser!), 3);
    expect(store.noticesFor(store.currentUser!).length, 1);
    expect(store.scans.first.statusColor, 'ORANGE');

    final today = DateTime.now();
    final att = store.studentAttendance(store.currentUser!, today.subtract(const Duration(days: 1)), today);
    expect(att.present, 1);

    final pass = await store.fetchMyBarcodePass(store.currentUser!);
    expect(pass?.qrPayload, 'HMS-opaque-token.sig');
    expect(requestsSeen, contains('GET /api/v1/gate/recent-events/cursor'));
  });
}
