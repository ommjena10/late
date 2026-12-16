import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/csv_import.dart';
import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';

final _attendanceCsvGroup = XTypeGroup(
  label: 'CSV',
  extensions: ['csv'],
  mimeTypes: ['text/csv'],
);

/// Upload one day's attendance from a CSV with two columns: Registration Number and Status.
class AttendanceUploadScreen extends StatefulWidget {
  const AttendanceUploadScreen({
    super.key,
    required this.user,
    required this.hostelName,
    required this.day,
  });

  final AppUser user;
  final String hostelName;
  final DateTime day;

  @override
  State<AttendanceUploadScreen> createState() => _AttendanceUploadScreenState();
}

class _AttendanceUploadScreenState extends State<AttendanceUploadScreen> {
  String? _fileName;
  String _csv = '';
  AttendanceParseResult? _parsed;
  ImportReport? _report;

  Future<void> _chooseFile() async {
    final file = await openFile(acceptedTypeGroups: [_attendanceCsvGroup]);
    if (file == null) return;
    final text = await file.readAsString();
    if (!mounted) return;
    setState(() {
      _fileName = file.name;
      _csv = text;
      _parsed = null;
      _report = null;
    });
  }

  void _useSample() {
    setState(() {
      _fileName = 'sample_attendance.csv';
      _csv = sampleAttendanceCsv;
      _parsed = null;
      _report = null;
    });
  }

  void _validate() {
    setState(() {
      _parsed = parseAttendanceCsv(_csv);
      _report = null;
    });
  }

  Future<void> _save() async {
    final parsed = _parsed;
    if (parsed == null || parsed.valid.isEmpty) return;
    final report = await appStore.importAttendanceAsync(
      hostelName: widget.hostelName,
      day: widget.day,
      rows: parsed.valid,
      actor: widget.user,
    );
    if (!mounted) return;
    setState(() => _report = report);
    showAppMessage(context, 'Saved ${report.imported} attendance records');
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final report = _report;
    final lines = _csv.isEmpty ? 0 : _csv.trim().split('\n').length - 1;

    return AppPage(
      title: 'Upload attendance',
      children: [
        AppCard(
          child: Text(
            '${widget.hostelName} · ${formatDate(widget.day)}\n\n'
            'Two columns: Registration Number and Status (Present, Absent or On leave). '
            'Every row is checked before saving.',
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.inkMuted,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Choose CSV',
                icon: Icons.upload_file,
                onPressed: _chooseFile,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SecondaryButton(
                label: 'Use sample',
                icon: Icons.description_outlined,
                onPressed: _useSample,
              ),
            ),
          ],
        ),
        if (_fileName != null) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                const Icon(
                  Icons.insert_drive_file_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '$_fileName · $lines row${lines == 1 ? '' : 's'}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        PrimaryButton(
          label: 'Validate file',
          icon: Icons.fact_check_outlined,
          onPressed: _csv.isEmpty ? null : _validate,
        ),
        if (parsed != null) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '${parsed.totalRows}',
                    label: 'Rows read',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${parsed.valid.length}',
                    label: 'Valid',
                    background: AppColors.successSoft,
                    foreground: AppColors.success,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${parsed.issues.length}',
                    label: 'Invalid',
                    background: AppColors.dangerSoft,
                    foreground: AppColors.danger,
                  ),
                ),
              ],
            ),
          ),
          if (parsed.issues.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 240,
              child: PagedList<ImportIssue>(
                items: parsed.issues,
                rowHeight: 84,
                emptyMessage: 'No problems found.',
                itemBuilder: (context, issue) => AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Line ${issue.row}: ${issue.message}',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label:
                'Save ${parsed.valid.length} valid record${parsed.valid.length == 1 ? '' : 's'}',
            icon: Icons.save_outlined,
            onPressed: parsed.valid.isEmpty || report != null ? null : _save,
          ),
        ],
        if (report != null) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Saved: ${report.imported}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Not in this hostel: ${report.failed}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.danger,
                  ),
                ),
                if (report.issues.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final issue in report.issues.take(10))
                    Text(
                      'Line ${issue.row}: ${issue.message}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          SecondaryButton(
            label: 'Done',
            icon: Icons.check,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ],
    );
  }
}
