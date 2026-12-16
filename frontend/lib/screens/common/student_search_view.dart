import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';

/// Search students by name, registration number or room. Used by wardens (their hostel)
/// and guards (their hostel, with manual entry and exit buttons).
class StudentSearchView extends StatefulWidget {
  const StudentSearchView({
    super.key,
    required this.user,
    this.hostel,
    this.guardMode = false,
  });

  final AppUser user;
  final String? hostel;
  final bool guardMode;

  @override
  State<StudentSearchView> createState() => _StudentSearchViewState();
}

class _StudentSearchViewState extends State<StudentSearchView> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(AppUser student) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _StudentSheet(
        student: student,
        actor: widget.user,
        guardMode: widget.guardMode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final items = appStore.searchStudents(_query, hostel: widget.hostel);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              controller: _search,
              hint: 'Name, registration number or room',
              icon: Icons.search,
              onChanged: (v) {
                setState(() => _query = v);
                if (v.trim().length >= 2) {
                  appStore.searchStudentsAsync(v, hostel: widget.hostel);
                }
              },
            ),
            const SizedBox(height: 8),
            Text(
              '${items.length} student${items.length == 1 ? '' : 's'} found',
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<AppUser>(
                items: items,
                rowHeight: 72,
                emptyIcon: Icons.search_off,
                emptyMessage: 'No student matches that search.',
                itemBuilder: (context, student) =>
                    _StudentTile(student: student, onTap: () => _open(student)),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({required this.student, required this.onTap});

  final AppUser student;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outside = appStore.isOutside(student);
    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.surfaceMuted,
              child: Text(
                student.initials,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    student.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${student.code} · Room ${student.room.isEmpty ? '-' : student.room}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            StatusPill(
              label: outside ? 'Outside' : 'Inside',
              background: outside
                  ? AppColors.accentSoft
                  : AppColors.successSoft,
              foreground: outside ? AppColors.accent : AppColors.success,
            ),
          ],
        ),
      ),
    );
  }
}

/// Full details for one student. Guards can record entry or exit from here.
class _StudentSheet extends StatelessWidget {
  const _StudentSheet({
    required this.student,
    required this.actor,
    required this.guardMode,
  });

  final AppUser student;
  final AppUser actor;
  final bool guardMode;

  Future<void> _record(BuildContext context, bool entering) async {
    final res = await appStore.scanStudentAsync(
      student,
      entering: entering,
      guard: actor.name,
    );
    if (!context.mounted) return;
    final scan = res.scan;
    if (scan == null) {
      showAppMessage(context, res.error ?? 'Could not record gate event');
      return;
    }
    showAppMessage(
      context,
      scan.allowed
          ? '${entering ? 'Entry' : 'Exit'} recorded for ${student.name}'
          : 'Blocked: ${scan.reason}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final outside = appStore.isOutside(student);
        final now = DateTime.now();
        final expected = appStore
            .expectedLateEntriesToday(student.hostel)
            .where((r) => r.student.id == student.id)
            .toList();
        final attendance = appStore.studentAttendance(
          student,
          now.subtract(const Duration(days: 6)),
          now,
        );

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              16,
              24,
              24 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    student.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${student.code} · ${student.hostel}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        KeyValueRow(
                          label: 'Room',
                          value: student.room.isEmpty
                              ? ''
                              : '${student.room} · ${student.block}',
                        ),
                        const SizedBox(height: 8),
                        KeyValueRow(label: 'Branch', value: student.branch),
                        const SizedBox(height: 8),
                        KeyValueRow(
                          label: 'Year / semester',
                          value: student.yearSem,
                        ),
                        const SizedBox(height: 8),
                        KeyValueRow(label: 'Contact', value: student.contact),
                        const SizedBox(height: 8),
                        KeyValueRow(
                          label: 'Status now',
                          value: outside ? 'Outside' : 'Inside',
                        ),
                        const SizedBox(height: 8),
                        KeyValueRow(
                          label: 'Late entry today',
                          value: expected.isEmpty
                              ? 'None'
                              : 'Expected back at ${expected.first.arrivalTime}',
                        ),
                        const SizedBox(height: 8),
                        KeyValueRow(
                          label: 'Attendance (7 days)',
                          value: attendance.marked == 0
                              ? 'Not marked'
                              : '${attendance.percent.round()}% · P ${attendance.present} · '
                                    'A ${attendance.absent} · L ${attendance.onLeave}',
                        ),
                      ],
                    ),
                  ),
                  if (guardMode) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryButton(
                            label: 'Record entry',
                            icon: Icons.login,
                            onPressed: () => _record(context, true),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SecondaryButton(
                            label: 'Record exit',
                            icon: Icons.logout,
                            onPressed: () => _record(context, false),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Close',
                    icon: Icons.close,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
