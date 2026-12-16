import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';
import '../common/student_search_view.dart';
import 'attendance_reports_screen.dart';
import 'attendance_upload_screen.dart';

/// Take attendance for the hostel: mark each student Present, Absent or On leave,
/// save, or upload a CSV for the same day. Fits one screen; the student list pages.
class AttendanceTab extends StatefulWidget {
  const AttendanceTab({super.key, required this.user});

  final AppUser user;

  @override
  State<AttendanceTab> createState() => _AttendanceTabState();
}

class _AttendanceTabState extends State<AttendanceTab> {
  int _daysAgo = 0;
  String _room = 'All rooms';
  Map<String, AttendanceStatus> _draft = {};
  bool _saving = false;

  String get _hostelName {
    final managed = appStore.managedHostels(widget.user);
    return managed.isEmpty ? widget.user.hostel : managed.first;
  }

  DateTime get _day {
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: _daysAgo));
  }

  @override
  void initState() {
    super.initState();
    _draft = Map.of(appStore.attendanceFor(_hostelName, _day));
    _syncDraft();
  }

  Future<void> _syncDraft() async {
    await appStore.loadAttendanceSessionAsync(_hostelName, _day);
    if (mounted) {
      setState(
        () => _draft = Map.of(appStore.attendanceFor(_hostelName, _day)),
      );
    }
  }

  int _changedCount(String hostel) {
    final saved = appStore.attendanceFor(hostel, _day);
    var changed = 0;
    for (final entry in _draft.entries) {
      if (saved[entry.key] != entry.value) changed++;
    }
    return changed;
  }

  Future<void> _save(String hostel) async {
    if (_saving) return;
    setState(() => _saving = true);
    final result = await appStore.saveAttendanceAsync(
      hostelName: hostel,
      day: _day,
      marks: Map.of(_draft),
      actor: widget.user,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      _draft = Map.of(appStore.attendanceFor(_hostelName, _day));
    });
    showAppMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final hostel = _hostelName;
        final rooms = ['All rooms', ...appStore.roomsOf(hostel)];
        final students = appStore
            .studentsOf(hostel)
            .where((s) => _room == 'All rooms' || s.room == _room)
            .toList();

        int countOf(AttendanceStatus? status) =>
            students.where((s) => _draft[s.id] == status).length;
        final unmarked = students
            .where((s) => !_draft.containsKey(s.id))
            .length;
        final changed = _changedCount(hostel);

        return FitPage(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Attendance',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$hostel · ${formatDate(_day)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                CircleIconButton(
                  icon: Icons.insights_outlined,
                  onTap: () => openPage(
                    context,
                    AttendanceReportsScreen(
                      user: widget.user,
                      hostelName: hostel,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CircleIconButton(
                  icon: Icons.people_outline,
                  onTap: () => openPage(
                    context,
                    AppPage(
                      title: 'Students',
                      fill: true,
                      children: [
                        Expanded(
                          child: StudentSearchView(
                            user: widget.user,
                            hostel: hostel,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilterRow<int>(
              options: const [0, 1, 2],
              selected: _daysAgo,
              labelOf: (d) =>
                  d == 0 ? 'Today' : (d == 1 ? 'Yesterday' : '2 days ago'),
              onChanged: (d) {
                setState(() {
                  _daysAgo = d;
                  _draft = Map.of(appStore.attendanceFor(_hostelName, _day));
                });
                _syncDraft();
              },
            ),
            const SizedBox(height: 8),
            FilterRow<String>(
              options: rooms,
              selected: _room,
              labelOf: (v) => v,
              onChanged: (v) => setState(() => _room = v),
            ),
            const SizedBox(height: 10),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              child: Row(
                children: [
                  _Count(
                    label: 'Present',
                    value: countOf(AttendanceStatus.present),
                    color: AppColors.success,
                  ),
                  _Count(
                    label: 'Absent',
                    value: countOf(AttendanceStatus.absent),
                    color: AppColors.danger,
                  ),
                  _Count(
                    label: 'Leave',
                    value: countOf(AttendanceStatus.onLeave),
                    color: AppColors.accent,
                  ),
                  _Count(
                    label: 'Not marked',
                    value: unmarked,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Mark all present',
                    icon: Icons.done_all,
                    onPressed: () => setState(() {
                      for (final s in students) {
                        _draft.putIfAbsent(
                          s.id,
                          () => AttendanceStatus.present,
                        );
                      }
                    }),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: 'Upload CSV',
                    icon: Icons.upload_file,
                    onPressed: () => openPage(
                      context,
                      AttendanceUploadScreen(
                        user: widget.user,
                        hostelName: hostel,
                        day: _day,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: PagedList<AppUser>(
                items: students,
                rowHeight: 72,
                emptyIcon: Icons.meeting_room_outlined,
                emptyMessage: 'No students in this room.',
                itemBuilder: (context, student) => _AttendanceRow(
                  student: student,
                  status: _draft[student.id],
                  onChanged: (v) => setState(() => _draft[student.id] = v),
                ),
              ),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              label: _saving
                  ? 'Saving...'
                  : (changed == 0
                        ? 'Nothing to save'
                        : 'Save attendance ($changed)'),
              icon: Icons.save_outlined,
              onPressed: (changed == 0 || _saving) ? null : () => _save(hostel),
            ),
          ],
        );
      },
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _AttendanceRow extends StatelessWidget {
  const _AttendanceRow({
    required this.student,
    required this.status,
    required this.onChanged,
  });

  final AppUser student;
  final AttendanceStatus? status;
  final ValueChanged<AttendanceStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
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
          SegmentPicker<AttendanceStatus>(
            options: const [
              SegmentOption(AttendanceStatus.present, 'P'),
              SegmentOption(AttendanceStatus.absent, 'A'),
              SegmentOption(AttendanceStatus.onLeave, 'L'),
            ],
            selected: status,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
