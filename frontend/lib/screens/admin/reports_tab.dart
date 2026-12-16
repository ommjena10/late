import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

/// Faculty reports tab. The figures, then one list at a time (hostels or alerts), on one
/// screen. In landscape the figures sit on the left and the list on the right.
class AdminReportsTab extends StatelessWidget {
  const AdminReportsTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return FitPage(
      children: [
        const Text(
          'Reports',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        const Text(
          'Permission and late-entry activity, hostel monitoring and office alerts.',
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: AppColors.inkMuted,
          ),
        ),
        const SizedBox(height: 12),
        ReportFigures(user: user),
        const SizedBox(height: 12),
        Expanded(child: ReportList(user: user)),
      ],
    );
  }
}

/// The figures only, as the Super Admin's pushed reports page uses them.
/// Give it a bounded height: the list takes whatever is left.
class AdminReportsBody extends StatelessWidget {
  const AdminReportsBody({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportFigures(user: user),
        const SizedBox(height: 12),
        Expanded(child: ReportList(user: user)),
      ],
    );
  }
}

/// Six compact figures in two rows: permissions, then late entries for this month.
class ReportFigures extends StatelessWidget {
  const ReportFigures({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final now = DateTime.now();
        final permissions = appStore.requests
            .where((r) => r.type != RequestType.lateEntry)
            .toList();
        final lateThisMonth = appStore.requests
            .where(
              (r) =>
                  r.type == RequestType.lateEntry &&
                  r.from.year == now.year &&
                  r.from.month == now.month,
            )
            .toList();

        int countStatus(List<LeaveRequest> list, RequestStatus status) =>
            list.where((r) => r.status == status).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    value: '${countStatus(permissions, RequestStatus.pending)}',
                    label: 'Permissions pending',
                    background: AppColors.accentSoft,
                    foreground: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    value:
                        '${countStatus(permissions, RequestStatus.approved)}',
                    label: 'Approved',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    value:
                        '${countStatus(permissions, RequestStatus.rejected)}',
                    label: 'Rejected',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    value: '${lateThisMonth.length}',
                    label: 'Late entries this month',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    value:
                        '${countStatus(lateThisMonth, RequestStatus.approved)}',
                    label: 'Late entries approved',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniStat(
                    value:
                        '${countStatus(lateThisMonth, RequestStatus.pending)}',
                    label: 'Late entries pending',
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

enum _ReportList { hostels, alerts }

/// Hostels or alerts, one at a time, with the export button under the list.
class ReportList extends StatefulWidget {
  const ReportList({super.key, required this.user});

  final AppUser user;

  @override
  State<ReportList> createState() => _ReportListState();
}

class _ReportListState extends State<ReportList> {
  _ReportList _list = _ReportList.hostels;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final now = DateTime.now();
        final permissions = appStore.requests
            .where((r) => r.type != RequestType.lateEntry)
            .toList();
        final lateThisMonth = appStore.requests
            .where(
              (r) =>
                  r.type == RequestType.lateEntry &&
                  r.from.year == now.year &&
                  r.from.month == now.month,
            )
            .toList();
        final alerts = appStore
            .noticesFor(widget.user)
            .where((n) => n.kind == NoticeKind.alert)
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentPicker<_ReportList>(
              options: const [
                SegmentOption(_ReportList.hostels, 'Hostels'),
                SegmentOption(_ReportList.alerts, 'Alerts'),
              ],
              selected: _list,
              onChanged: (v) => setState(() => _list = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _list == _ReportList.hostels
                  ? PagedList<Hostel>(
                      items: appStore.hostels,
                      rowHeight: 76,
                      emptyMessage: 'No hostels yet.',
                      itemBuilder: (context, hostel) =>
                          _HostelRow(hostel: hostel),
                    )
                  : PagedList<AppNotice>(
                      items: alerts,
                      rowHeight: 124,
                      emptyIcon: Icons.campaign_outlined,
                      emptyMessage: 'No alerts yet. Alerts are sent when a late entry is approved.',
                      itemBuilder: (context, notice) =>
                          _AlertCard(notice: notice),
                    ),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: 'Export report (CSV)',
              icon: Icons.download_outlined,
              onPressed: () async {
                final csv = await appStore.exportReportsCsvAsync();
                if (!context.mounted) return;
                if (csv == null) {
                  showAppMessage(
                    context,
                    'Exported ${permissions.length + lateThisMonth.length} rows',
                  );
                  return;
                }
                final lines = csv.trim().split('\n').length;
                showAppMessage(
                  context,
                  'Exported $lines report row(s) from CSV',
                );
              },
            ),
          ],
        );
      },
    );
  }
}

/// A compact figure: a number above a short label.
class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.value,
    required this.label,
    this.background = AppColors.surface,
    this.foreground = AppColors.ink,
  });

  final String value;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final isWhite = background == AppColors.surface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWhite
              ? AppColors.border.withValues(alpha: 0.7)
              : Colors.transparent,
        ),
        boxShadow: isWhite ? AppShadows.card : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              height: 1.2,
              color: foreground.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}

class _HostelRow extends StatelessWidget {
  const _HostelRow({required this.hostel});

  final Hostel hostel;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hostel.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${appStore.pendingRequestsFor(hostel.name)} pending requests',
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
            label: '${appStore.insideCountFor(hostel.name)} in',
            background: AppColors.successSoft,
            foreground: AppColors.success,
          ),
          const SizedBox(width: 6),
          StatusPill(
            label: '${appStore.outsideCountFor(hostel.name)} out',
            background: AppColors.accentSoft,
            foreground: AppColors.accent,
          ),
        ],
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.notice});

  final AppNotice notice;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            notice.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            notice.body,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${formatDate(notice.at)} · ${formatTime(notice.at)}',
            maxLines: 1,
            style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
