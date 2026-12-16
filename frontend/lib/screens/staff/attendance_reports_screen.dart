import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';

/// Attendance reports for a hostel: by hostel, by room or by student, over 7 or 30 days.
/// Fits one screen; the rows page.
class AttendanceReportsScreen extends StatefulWidget {
  const AttendanceReportsScreen({
    super.key,
    required this.user,
    required this.hostelName,
  });

  final AppUser user;
  final String hostelName;

  @override
  State<AttendanceReportsScreen> createState() =>
      _AttendanceReportsScreenState();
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

        String percentText(AttendanceTotals t) =>
            t.marked == 0 ? '-' : '${t.percent.round()}%';
        String detailText(AttendanceTotals t) =>
            'P ${t.present} · A ${t.absent} · L ${t.onLeave}';

        Widget rowFor({
          required String title,
          required AttendanceTotals totals,
        }) {
          return AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detailText(totals),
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
                  label: percentText(totals),
                  background: AppColors.successSoft,
                  foreground: AppColors.success,
                ),
              ],
            ),
          );
        }

        const rowHeight = 72.0;
        final remote = _remoteRows;
        final Widget body;
        if (remote != null) {
          body = PagedList<MapEntry<String, AttendanceTotals>>(
            items: remote.entries.toList(),
            rowHeight: rowHeight,
            emptyMessage: 'No attendance records found.',
            itemBuilder: (context, e) => rowFor(title: e.key, totals: e.value),
          );
        } else {
          body = switch (_view) {
            'hostel' => PagedList<String>(
              items: appStore.managedHostels(widget.user),
              rowHeight: rowHeight,
              emptyMessage: 'No hostel to report on.',
              itemBuilder: (context, name) => rowFor(
                title: name,
                totals: appStore.totalsFor(appStore.studentsOf(name), from, to),
              ),
            ),
            'room' => PagedList<String>(
              items: appStore.roomsOf(widget.hostelName),
              rowHeight: rowHeight,
              emptyMessage: 'No rooms found.',
              itemBuilder: (context, room) => rowFor(
                title: 'Room $room',
                totals: appStore.totalsFor(
                  appStore.studentsInRoom(widget.hostelName, room),
                  from,
                  to,
                ),
              ),
            ),
            _ => PagedList<AppUser>(
              items: appStore.studentsOf(widget.hostelName),
              rowHeight: rowHeight,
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
          fill: true,
          children: [
            Text(
              '${widget.hostelName} · last $_days days',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            SegmentPicker<int>(
              options: const [
                SegmentOption(7, '7 days'),
                SegmentOption(30, '30 days'),
              ],
              selected: _days,
              onChanged: (v) {
                setState(() => _days = v);
                _load();
              },
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 12),
            Expanded(child: body),
            const SizedBox(height: 8),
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
