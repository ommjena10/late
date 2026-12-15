import '../models/models.dart';
import '../utils/validators.dart';

/// One line of a CSV file, with its line number (the header is line 1).
class CsvLine {
  const CsvLine(this.number, this.cells);

  final int number;
  final List<String> cells;
}

/// A student row that passed validation, ready to import.
class StudentImportRow {
  const StudentImportRow({
    required this.row,
    required this.name,
    required this.code,
    required this.contact,
    required this.hostel,
    required this.block,
    required this.room,
    required this.branch,
    required this.yearSem,
  });

  final int row;
  final String name;
  final String code;
  final String contact;
  final String hostel;
  final String block;
  final String room;
  final String branch;
  final String yearSem;
}

class StudentParseResult {
  const StudentParseResult({
    required this.valid,
    required this.issues,
    required this.totalRows,
  });

  final List<StudentImportRow> valid;
  final List<ImportIssue> issues;
  final int totalRows;
}

/// One row of an attendance sheet: a registration number and a status.
class AttendanceImportRow {
  const AttendanceImportRow({
    required this.row,
    required this.code,
    required this.status,
  });

  final int row;
  final String code;
  final AttendanceStatus status;
}

class AttendanceParseResult {
  const AttendanceParseResult({
    required this.valid,
    required this.issues,
    required this.totalRows,
  });

  final List<AttendanceImportRow> valid;
  final List<ImportIssue> issues;
  final int totalRows;
}

const sampleStudentCsv = '''Student Name,Registration Number,Email/Phone,Hostel Name,Block,Room Number,Branch/Department,Year/Semester
Naina Gupta,24CS901,naina@college.edu,Sunrise Hostel,Block A,305,CSE,1st / 2
Om Prakash,24EE007,9876543210,Lotus Hostel,Block B,217,EE,1st / 2
Asha Menon,24ME033,asha.menon@college.edu,Pine Hostel,Block C,412,ME,1st / 2
Bad Row,,not-a-contact,Unknown Hostel,Block Z,,CSE,1st / 2
''';

const studentCsvTemplate =
    'Student Name,Registration Number,Email/Phone,Hostel Name,Block,Room Number,Branch/Department,Year/Semester';

const sampleAttendanceCsv = '''Registration Number,Status
21CS101,Present
21EC204,Absent
22ME017,On leave
99XX999,Present
''';

/// Splits one CSV line into cells. Supports quoted fields with commas and "" escapes.
List<String> splitCsvLine(String line) {
  final cells = <String>[];
  final buffer = StringBuffer();
  var inQuotes = false;
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        buffer.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      cells.add(buffer.toString().trim());
      buffer.clear();
    } else {
      buffer.write(ch);
    }
  }
  cells.add(buffer.toString().trim());
  return cells;
}

/// Reads all non-blank lines of a CSV text, keeping each line's number.
List<CsvLine> readCsv(String text) {
  final lines = <CsvLine>[];
  final raw = text.replaceAll('\r\n', '\n').split('\n');
  for (var i = 0; i < raw.length; i++) {
    final cells = splitCsvLine(raw[i]);
    if (cells.every((c) => c.isEmpty)) continue;
    lines.add(CsvLine(i + 1, cells));
  }
  return lines;
}

const _headerAliases = {
  'student_name': 'name',
  'full_name': 'name',
  'reg_no': 'registration_number',
  'registration_no': 'registration_number',
  'registration': 'registration_number',
  'roll_no': 'registration_number',
  'email': 'contact',
  'phone': 'contact',
  'email_or_phone': 'contact',
  'email_phone': 'contact',
  'email_phone_number': 'contact',
  'phone_number': 'contact',
  'contact_number': 'contact',
  'hostel_name': 'hostel',
  'room_number': 'room',
  'room_no': 'room',
  'department': 'branch',
  'branch_department': 'branch',
  'year': 'year_semester',
  'semester': 'year_semester',
  'year_sem': 'year_semester',
  'year_and_semester': 'year_semester',
};

/// Turns a header such as "Email/Phone" or "Room No." into a canonical key.
String canonicalHeader(String raw) {
  final key = raw
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  return _headerAliases[key] ?? key;
}

class _Columns {
  _Columns(List<String> header)
      : _index = {
          for (var i = 0; i < header.length; i++)
            if (header[i].isNotEmpty) header[i]: i,
        };

  final Map<String, int> _index;

  bool has(String key) => _index.containsKey(key);

  String read(List<String> cells, String key) {
    final i = _index[key];
    if (i == null || i >= cells.length) return '';
    return cells[i].trim();
  }
}

/// Validates a student CSV. Every row is checked; bad rows are reported, not imported.
/// [hostelBlocks] maps each known hostel name to its block, which is used when the
/// Block column is left empty. [existingCodes] are registration numbers already in use.
StudentParseResult parseStudentCsv(
  String text, {
  required Map<String, String> hostelBlocks,
  required Set<String> existingCodes,
}) {
  final lines = readCsv(text);
  if (lines.isEmpty) {
    return const StudentParseResult(
      valid: [],
      issues: [ImportIssue(row: 1, message: 'The file is empty')],
      totalRows: 0,
    );
  }

  final header = lines.first.cells.map(canonicalHeader).toList();
  final columns = _Columns(header);
  const requiredColumns = ['name', 'registration_number', 'contact', 'hostel', 'room'];
  final missing = requiredColumns.where((c) => !columns.has(c)).toList();
  if (missing.isNotEmpty) {
    return StudentParseResult(
      valid: const [],
      issues: [
        ImportIssue(row: 1, message: 'Missing column(s): ${missing.join(', ')}'),
      ],
      totalRows: lines.length - 1,
    );
  }

  final valid = <StudentImportRow>[];
  final issues = <ImportIssue>[];
  final firstLineOfCode = <String, int>{};

  for (final line in lines.skip(1)) {
    final name = columns.read(line.cells, 'name');
    final code = columns.read(line.cells, 'registration_number').toUpperCase();
    final contact = columns.read(line.cells, 'contact');
    final hostel = columns.read(line.cells, 'hostel');
    final room = columns.read(line.cells, 'room');
    var block = columns.read(line.cells, 'block');
    final branch = columns.read(line.cells, 'branch');
    final yearSem = columns.read(line.cells, 'year_semester');

    final problems = <String>[];
    if (name.length < 3) problems.add('name is missing');
    if (code.isEmpty) {
      problems.add('registration number is missing');
    } else if (firstLineOfCode.containsKey(code)) {
      problems.add('duplicate registration number (also on line ${firstLineOfCode[code]})');
    } else if (existingCodes.contains(code)) {
      problems.add('registration number already exists');
    }
    if (!hostelBlocks.containsKey(hostel)) {
      problems.add(hostel.isEmpty ? 'hostel is missing' : 'unknown hostel "$hostel"');
    }
    if (room.isEmpty) problems.add('room number is missing');
    if (!isValidContact(contact)) problems.add('email or phone is invalid');

    if (problems.isNotEmpty) {
      issues.add(ImportIssue(row: line.number, message: problems.join('; ')));
      continue;
    }

    if (block.isEmpty) block = hostelBlocks[hostel] ?? '';
    firstLineOfCode[code] = line.number;
    valid.add(
      StudentImportRow(
        row: line.number,
        name: name,
        code: code,
        contact: contact,
        hostel: hostel,
        block: block,
        room: room,
        branch: branch,
        yearSem: yearSem,
      ),
    );
  }

  return StudentParseResult(
    valid: valid,
    issues: issues,
    totalRows: lines.length - 1,
  );
}

AttendanceStatus? parseAttendanceStatus(String raw) {
  switch (raw.trim().toLowerCase()) {
    case 'present':
    case 'p':
      return AttendanceStatus.present;
    case 'absent':
    case 'a':
      return AttendanceStatus.absent;
    case 'on leave':
    case 'onleave':
    case 'on_leave':
    case 'leave':
    case 'l':
      return AttendanceStatus.onLeave;
    default:
      return null;
  }
}

/// Validates an attendance CSV with "registration number" and "status" columns.
/// Whether each registration number belongs to the hostel is checked by the store.
AttendanceParseResult parseAttendanceCsv(String text) {
  final lines = readCsv(text);
  if (lines.isEmpty) {
    return const AttendanceParseResult(
      valid: [],
      issues: [ImportIssue(row: 1, message: 'The file is empty')],
      totalRows: 0,
    );
  }

  final columns = _Columns(lines.first.cells.map(canonicalHeader).toList());
  final missing = ['registration_number', 'status'].where((c) => !columns.has(c)).toList();
  if (missing.isNotEmpty) {
    return AttendanceParseResult(
      valid: const [],
      issues: [
        ImportIssue(row: 1, message: 'Missing column(s): ${missing.join(', ')}'),
      ],
      totalRows: lines.length - 1,
    );
  }

  final valid = <AttendanceImportRow>[];
  final issues = <ImportIssue>[];
  final seen = <String>{};

  for (final line in lines.skip(1)) {
    final code = columns.read(line.cells, 'registration_number').toUpperCase();
    final statusText = columns.read(line.cells, 'status');
    final status = parseAttendanceStatus(statusText);

    if (code.isEmpty) {
      issues.add(ImportIssue(row: line.number, message: 'registration number is missing'));
    } else if (status == null) {
      issues.add(ImportIssue(row: line.number, message: 'status "$statusText" is not Present, Absent or On leave'));
    } else if (!seen.add(code)) {
      issues.add(ImportIssue(row: line.number, message: 'duplicate row for $code'));
    } else {
      valid.add(AttendanceImportRow(row: line.number, code: code, status: status));
    }
  }

  return AttendanceParseResult(
    valid: valid,
    issues: issues,
    totalRows: lines.length - 1,
  );
}
