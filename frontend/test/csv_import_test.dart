import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/csv_import.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/utils/validators.dart';

void main() {
  test('reads quoted fields that contain commas', () {
    final lines = readCsv('Name,"Reg, No",Email/Phone\n"Dr. Rao, A",R1,a@b.co');
    expect(lines[1].cells, ['Dr. Rao, A', 'R1', 'a@b.co']);
  });

  test('accepts header aliases such as Email/Phone and Room No', () {
    const csv = 'Student Name,Reg No,Email/Phone,Hostel Name,Room No\n'
        'Asha Menon,24ME033,asha@college.edu,Sunrise Hostel,305\n';
    final result = parseStudentCsv(
      csv,
      hostelBlocks: const {'Sunrise Hostel': 'Block A'},
      existingCodes: const {},
    );
    expect(result.issues, isEmpty);
    expect(result.valid.single.code, '24ME033');
    expect(result.valid.single.block, 'Block A'); // filled from the hostel
  });

  test('reports missing required columns', () {
    final result = parseStudentCsv(
      'Name,Hostel\nAsha,Sunrise Hostel',
      hostelBlocks: const {'Sunrise Hostel': 'Block A'},
      existingCodes: const {},
    );
    expect(result.valid, isEmpty);
    expect(result.issues.single.message, contains('Missing column'));
  });

  test('flags duplicates, unknown hostels, bad contacts and existing numbers', () {
    const csv = 'Name,Registration Number,Email/Phone,Hostel,Room No\n'
        'Asha Menon,R1,a@college.edu,Sunrise Hostel,101\n'
        'Ravi Kumar,R1,ravi@college.edu,Sunrise Hostel,102\n'
        'Meena Das,R3,12345,Unknown Hostel,103\n'
        'Tara Bose,R4,tara@college.edu,Sunrise Hostel,104\n';
    final result = parseStudentCsv(
      csv,
      hostelBlocks: const {'Sunrise Hostel': 'Block A'},
      existingCodes: const {'R4'},
    );

    expect(result.valid.map((r) => r.code), ['R1']);
    expect(result.issues.length, 3);
    expect(result.issues[0].message, contains('duplicate'));
    expect(result.issues[1].message, contains('unknown hostel'));
    expect(result.issues[1].message, contains('email or phone is invalid'));
    expect(result.issues[2].message, contains('already exists'));
  });

  test('attendance rows accept common status words and flag bad ones', () {
    const csv = 'Registration Number,Status\n'
        '21CS101,Present\n'
        '21EC204,absent\n'
        '22ME017,On leave\n'
        '22IT042,maybe\n';
    final result = parseAttendanceCsv(csv);
    expect(result.valid.map((r) => r.status), [
      AttendanceStatus.present,
      AttendanceStatus.absent,
      AttendanceStatus.onLeave,
    ]);
    expect(result.issues.single.message, contains('maybe'));
  });

  test('contact check accepts an email or a 10 digit phone', () {
    expect(isValidContact('asha@college.edu'), isTrue);
    expect(isValidContact('9876543210'), isTrue);
    expect(isValidContact('+919876543210'), isTrue);
    expect(isValidContact('not-a-contact'), isFalse);
    expect(isValidContact('12345'), isFalse);
  });
}
