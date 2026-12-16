import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Faculty reports tab: a full reports page with its own header.
class AdminReportsTab extends StatelessWidget {
  const AdminReportsTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const Text(
            'Reports',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Permission and late-entry activity, hostel monitoring and office alerts.',
            style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 18),
          AdminReportsBody(user: user),
        ],
      ),
    );
  }
}

/// Report figures and lists, without a header. Used in the tab and on its own page.
class AdminReportsBody extends StatelessWidget {
  const AdminReportsBody({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final now = DateTime.now();
        final permissions = appStore.requests.where((r) => r.type != RequestType.lateEntry).toList();
        final lateThisMonth = appStore.requests
            .where((r) =>
                r.type == RequestType.lateEntry && r.from.year == now.year && r.from.month == now.month)
            .toList();
        final alerts = appStore.noticesFor(user).where((n) => n.kind == NoticeKind.alert).toList();

        int countStatus(List<LeaveRequest> list, RequestStatus status) =>
            list.where((r) => r.status == status).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '${countStatus(permissions, RequestStatus.pending)}',
                    label: 'Permissions pending',
                    background: AppColors.accentSoft,
                    foreground: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${countStatus(permissions, RequestStatus.approved)}',
                    label: 'Approved',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${countStatus(permissions, RequestStatus.rejected)}',
                    label: 'Rejected',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: StatCard(value: '${lateThisMonth.length}', label: 'Late entries this month'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${countStatus(lateThisMonth, RequestStatus.approved)}',
                    label: 'Late entries approved',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${countStatus(lateThisMonth, RequestStatus.pending)}',
                    label: 'Late entries pending',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const SectionTitle('Hostel monitoring'),
            const SizedBox(height: 12),
            LoadMoreList<Hostel>(
              items: appStore.hostels,
              pageSize: 10,
              itemBuilder: (context, hostel) => AppCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(hostel.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            '${appStore.pendingRequestsFor(hostel.name)} pending requests',
                            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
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
              ),
            ),
            const SizedBox(height: 22),
            const SectionTitle('Office and warden alerts'),
            const SizedBox(height: 4),
            const Text(
              'Sent when a late entry is approved.',
              style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            LoadMoreList<AppNotice>(
              items: alerts,
              emptyIcon: Icons.campaign_outlined,
              emptyMessage: 'No alerts yet.',
              itemBuilder: (context, notice) => AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notice.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text(
                      notice.body,
                      style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${formatDate(notice.at)} · ${formatTime(notice.at)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SecondaryButton(
              label: 'Export report (CSV)',
              icon: Icons.download_outlined,
              onPressed: () async {
                final csv = await appStore.exportReportsCsvAsync();
                if (!context.mounted) return;
                if (csv == null) {
                  showAppMessage(context, 'Exported ${permissions.length + lateThisMonth.length} rows');
                  return;
                }
                final lines = csv.trim().split('\n').length;
                showAppMessage(context, 'Exported $lines report row(s) from CSV');
              },
            ),
          ],
        );
      },
    );
  }
}
