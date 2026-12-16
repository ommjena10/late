import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/csv_import.dart';
import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

final _csvGroup = XTypeGroup(
  label: 'CSV',
  extensions: ['csv'],
  mimeTypes: ['text/csv'],
);

/// Bulk student upload as a tab (Faculty).
class BulkUploadTab extends StatelessWidget {
  const BulkUploadTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return FitScrollPage(
      children: [
        const Text(
          'Bulk upload',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        BulkUploadBody(user: user),
      ],
    );
  }
}

/// Bulk student upload as a page (Super Admin pushes it from Home).
class BulkUploadScreen extends StatelessWidget {
  const BulkUploadScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Bulk student upload',
      children: [BulkUploadBody(user: user)],
    );
  }
}

/// Pick a CSV, check every row, then import the valid ones in batches.
class BulkUploadBody extends StatefulWidget {
  const BulkUploadBody({super.key, required this.user});

  final AppUser user;

  @override
  State<BulkUploadBody> createState() => _BulkUploadBodyState();
}

class _BulkUploadBodyState extends State<BulkUploadBody> {
  String? _fileName;
  String _csv = '';
  StudentParseResult? _parsed;
  ImportReport? _report;
  bool _importing = false;
  double _progress = 0;

  Future<void> _chooseFile() async {
    final file = await openFile(acceptedTypeGroups: [_csvGroup]);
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
      _fileName = 'sample_students.csv';
      _csv = sampleStudentCsv;
      _parsed = null;
      _report = null;
    });
  }

  void _validate() {
    final blocks = {for (final h in appStore.hostels) h.name: h.block};
    final codes = {for (final u in appStore.users) u.code};
    setState(() {
      _parsed = parseStudentCsv(
        _csv,
        hostelBlocks: blocks,
        existingCodes: codes,
      );
      _report = null;
    });
  }

  Future<void> _import() async {
    final parsed = _parsed;
    if (parsed == null || parsed.valid.isEmpty) return;
    setState(() {
      _importing = true;
      _progress = 0;
    });
    final report = await appStore.importStudentsCsvAsync(
      fileName: _fileName ?? 'students.csv',
      csvContent: _csv,
      fallbackRows: parsed.valid,
      actor: widget.user,
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );
    if (!mounted) return;
    setState(() {
      _importing = false;
      _report = report;
    });
  }

  Future<void> _showErrorsCsv() async {
    final csv = await appStore.fetchImportErrorsCsvAsync();
    if (!mounted) return;
    if (csv == null || csv.trim().isEmpty) {
      showAppMessage(context, 'No error CSV available from server');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Failed rows CSV'),
        content: SingleChildScrollView(
          child: SelectableText(
            csv,
            style: const TextStyle(fontSize: 12, height: 1.4),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showTemplate() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('CSV template'),
        content: const Text(
          'Use this header line. Block and branch may be left empty where unknown.\n\n'
          '$studentCsvTemplate',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final allowed = appStore.hasPermission(
          widget.user,
          AppPermission.uploadStudents,
        );
        if (!allowed) {
          return const AppCard(
            child: Text(
              'You need the "Upload student CSV" permission. Ask a Super Admin to grant it.',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.inkMuted,
              ),
            ),
          );
        }

        final parsed = _parsed;
        final report = _report;
        final lines = _csv.isEmpty ? 0 : _csv.trim().split('\n').length - 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppCard(
              child: Text(
                'Columns: Student Name, Registration Number, Email/Phone, Hostel Name, Block, '
                'Room Number, Branch/Department, Year/Semester. Each row is checked for duplicate '
                'registration numbers, missing fields, unknown hostels and invalid contacts.',
                style: TextStyle(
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
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _showTemplate,
                child: const Text('Show template'),
              ),
            ),
            if (_fileName != null) ...[
              const SizedBox(height: 6),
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
              const SizedBox(height: 18),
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
                const SizedBox(height: 16),
                const SectionTitle('Rows with problems'),
                const SizedBox(height: 10),
                SizedBox(
                  height: 240,
                  child: PagedList<ImportIssue>(
                    items: parsed.issues,
                    rowHeight: 84,
                    emptyMessage: 'No problems found.',
                    itemBuilder: (context, issue) => _IssueTile(issue: issue),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (_importing) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress,
                    minHeight: 8,
                    backgroundColor: AppColors.field,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Importing in batches of 500 · ${(_progress * 100).round()}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                  ),
                ),
              ] else
                PrimaryButton(
                  label:
                      'Import ${parsed.valid.length} valid student${parsed.valid.length == 1 ? '' : 's'}',
                  icon: Icons.cloud_upload_outlined,
                  onPressed: parsed.valid.isEmpty ? null : _import,
                ),
            ],
            if (report != null) ...[
              const SizedBox(height: 18),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Upload report',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Imported: ${report.imported}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Failed at import: ${report.failed}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (report.issues.isNotEmpty) ...[
                const SizedBox(height: 12),
                if (appStore.lastImportJobId != null) ...[
                  SecondaryButton(
                    label: 'Download failed rows CSV',
                    icon: Icons.download_outlined,
                    onPressed: _showErrorsCsv,
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  height: 240,
                  child: PagedList<ImportIssue>(
                    items: report.issues,
                    rowHeight: 84,
                    emptyMessage: 'No problems found.',
                    itemBuilder: (context, issue) => _IssueTile(issue: issue),
                  ),
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue});

  final ImportIssue issue;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            issue.row == 0 ? 'File' : 'Line ${issue.row}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              issue.message,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
