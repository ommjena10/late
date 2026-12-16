import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/gate_pass_sheet.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/request_card.dart';
import '../notifications_screen.dart';
import 'new_request_screen.dart';
import 'student_history_tab.dart';

/// Student dashboard on one screen: name and hostel, late-entry allowance, quick actions,
/// and the latest requests as a short paged list.
class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final me = appStore.users.firstWhere(
          (u) => u.id == user.id,
          orElse: () => user,
        );
        final limit = appStore.settings.lateEntryMonthlyLimit;
        final used = appStore.lateEntriesUsedThisMonth(me);
        final remaining = appStore.lateEntriesRemaining(me);
        final ratio = used >= limit ? 1.0 : used / limit;
        final inside = !appStore.isOutside(me);
        final hostel = appStore.hostelNamed(me.hostel);

        return FitPage(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    me.initials,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      Text(
                        me.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${hostel.name} · ${inside ? 'Inside' : 'Outside'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: inside ? AppColors.success : AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
                NotificationBell(
                  count: appStore.unreadCountFor(me),
                  onTap: () => openPage(context, NotificationsScreen(user: me)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Late entries this month',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '$used of $limit used',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 8,
                      backgroundColor: AppColors.field,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: remaining > 0
                        ? 'Request late entry'
                        : 'Monthly limit reached',
                    icon: Icons.nightlight_outlined,
                    onPressed: remaining > 0
                        ? () => openPage(
                            context,
                            NewRequestScreen(
                              user: me,
                              initialType: RequestType.lateEntry,
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _QuickAction(
                    icon: Icons.qr_code_2,
                    label: 'Gate pass',
                    onTap: () => showGatePass(context, me),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.assignment_outlined,
                    label: 'Permission',
                    onTap: () => openPage(context, NewRequestScreen(user: me)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _QuickAction(
                    icon: Icons.history,
                    label: 'History',
                    onTap: () => openPage(
                      context,
                      AppPage(
                        title: 'Entry & exit history',
                        fill: true,
                        children: [
                          Expanded(child: StudentHistoryBody(user: me)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionTitle('Recent requests'),
            const SizedBox(height: 10),
            Expanded(
              child: PagedList<LeaveRequest>(
                items: appStore.requestsFor(me),
                rowHeight: 74,
                emptyMessage:
                    'No requests yet. Use the quick actions to start.',
                itemBuilder: (context, request) =>
                    RequestCard(request: request, compact: true),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.surfaceMuted,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
