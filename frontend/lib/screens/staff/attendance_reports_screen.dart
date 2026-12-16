import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Attendance reports for a hostel: by hostel, by room or by student, over 7 or 30 days.
class AttendanceReportsScreen extends StatefulWidget {
  const AttendanceReportsScreen({
    super.key,
    required this.user,
    required this.hostelName,
  });

  final AppUser user;
  final String hostelName;

  @override
  State<AttendanceReportsScreen> createState() => _AttendanceReportsScreenState();
}

class _AttendanceReportsScreenState extends State<AttendanceReportsScreen> {
  int _days = 7;
  String _view = 'room';
  Map<String, AttendanceTotals>? _remoteRows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final to = DateTime(now.year, now.month, now.day);
    final from = to.subtract(Duration(days: _days - 1));
    final map = await appStore.fetchAttendanceReportAsync(
      hostelName: widget.hostelName,
      view: _view,
      from: from,
      to: to,
    );
    if (mounted) {
      setState(() => _remoteRows = map);
    }
  }

  Future<void> _exportCsv(DateTime from, DateTime to) async {
    final csv = await appStore.exportAttendanceReportCsvAsync(
      hostelName: widget.hostelName,
      view: _view,
      from: from,
      to: to,
    );
    if (!mounted) return;
    if (csv == null) {
      showAppMessage(context, 'Attendance report exported');
      return;
    }
    final lines = csv.trim().split('\n').length;
    showAppMessage(context, 'Exported attendance CSV ($lines lines)');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final now = DateTime.now();
        final to = DateTime(now.year, now.month, now.day);
        final from = to.subtract(Duration(days: _days - 1));

        String percentText(AttendanceTotals t) => t.marked == 0 ? '-' : '${t.percent.round()}%';
        String detailText(AttendanceTotals t) =>
            'P ${t.present} · A ${t.absent} · L ${t.onLeave}';

        Widget rowFor({required String title, required AttendanceTotals totals}) {
          return AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        detailText(totals),
                        style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: percentText(totals),
                  background: AppColors.successSoft,
                  foreground: AppColors.success,
                ),
              ],
            ),
          );
        }

        final remote = _remoteRows;
        final Widget body;
        if (remote != null) {
          final entries = remote.entries.toList();
          body = LoadMoreList<MapEntry<String, AttendanceTotals>>(
            items: entries,
            pageSize: 30,
            emptyMessage: 'No attendance records found.',
            itemBuilder: (context, e) => rowFor(title: e.key, totals: e.value),
          );
        } else {
          body = switch (_view) {
            'hostel' => LoadMoreList<String>(
                items: appStore.managedHostels(widget.user),
                emptyMessage: 'No hostel to report on.',
                itemBuilder: (context, name) => rowFor(
                  title: name,
                  totals: appStore.totalsFor(appStore.studentsOf(name), from, to),
                ),
              ),
            'room' => LoadMoreList<String>(
                items: appStore.roomsOf(widget.hostelName),
                emptyMessage: 'No rooms found.',
                itemBuilder: (context, room) => rowFor(
                  title: 'Room $room',
                  totals: appStore.totalsFor(appStore.studentsInRoom(widget.hostelName, room), from, to),
                ),
              ),
            _ => LoadMoreList<AppUser>(
                items: appStore.studentsOf(widget.hostelName),
                pageSize: 30,
                emptyMessage: 'No students found.',
                itemBuilder: (context, student) => rowFor(
                  title: '${student.name} · ${student.code}',
                  totals: appStore.studentAttendance(student, from, to),
                ),
              ),
          };
        }

        return AppPage(
          title: 'Attendance reports',
          children: [
            Text(
              '${widget.hostelName} · last $_days days',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 14),
            SegmentPicker<int>(
              options: const [SegmentOption(7, '7 days'), SegmentOption(30, '30 days')],
              selected: _days,
              onChanged: (v) {
                setState(() => _days = v);
                _load();
              },
            ),
            const SizedBox(height: 10),
            SegmentPicker<String>(
              options: const [
                SegmentOption('hostel', 'Hostel'),
                SegmentOption('room', 'Room'),
                SegmentOption('student', 'Student'),
              ],
              selected: _view,
              onChanged: (v) {
                setState(() => _view = v);
                _load();
              },
            ),
            const SizedBox(height: 16),
            body,
            const SizedBox(height: 14),
            SecondaryButton(
              label: 'Export report (CSV)',
              icon: Icons.download_outlined,
              onPressed: () => _exportCsv(from, to),
            ),
          ],
        );
      },
    );
  }
}
