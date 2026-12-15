import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/gate_pass_sheet.dart';
import '../../widgets/request_card.dart';
import '../notifications_screen.dart';
import 'new_request_screen.dart';
import 'student_history_tab.dart';

/// Student dashboard: profile and hostel, late-entry allowance, quick actions and recent requests.
class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final me = appStore.users.firstWhere((u) => u.id == user.id, orElse: () => user);
        final limit = appStore.settings.lateEntryMonthlyLimit;
        final used = appStore.lateEntriesUsedThisMonth(me);
        final remaining = appStore.lateEntriesRemaining(me);
        final ratio = used >= limit ? 1.0 : used / limit;
        final inside = !appStore.isOutside(me);
        final recent = appStore.requestsFor(me).take(3).toList();
        final hostel = appStore.hostelNamed(me.hostel);

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      me.initials,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          greeting(),
                          style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                        ),
                        Text(
                          me.name,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  NotificationBell(
                    count: appStore.unreadCountFor(me),
                    onTap: () => openPage(context, NotificationsScreen(user: me)),
                  ),
                  const SizedBox(width: 10),
                  CircleIconButton(
                    icon: Icons.qr_code_2,
                    onTap: () => showGatePass(context, me),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hostel.name,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                        ),
                        StatusPill(
                          label: inside ? 'Inside' : 'Outside',
                          background: inside ? AppColors.successSoft : AppColors.accentSoft,
                          foreground: inside ? AppColors.success : AppColors.accent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    KeyValueRow(label: 'Registration no.', value: me.code),
                    const SizedBox(height: 8),
                    KeyValueRow(
                      label: 'Room',
                      value: me.room.isEmpty ? '' : '${me.room} · ${me.block}',
                    ),
                    const SizedBox(height: 8),
                    KeyValueRow(label: 'Branch', value: me.branch),
                    const SizedBox(height: 8),
                    KeyValueRow(label: 'Year / semester', value: me.yearSem),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Late entries this month',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          '$used of $limit used',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 8,
                        backgroundColor: AppColors.field,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      remaining > 0
                          ? '$remaining left this month. Each late entry needs an arrival time and a reason.'
                          : 'You have used this month\'s late entries.',
                      style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: remaining > 0 ? 'Request late entry' : 'Monthly limit reached',
                      icon: Icons.nightlight_outlined,
                      onPressed: remaining > 0
                          ? () => openPage(
                                context,
                                NewRequestScreen(user: me, initialType: RequestType.lateEntry),
                              )
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const SectionTitle('Quick actions'),
              const SizedBox(height: 12),
              Row(
                children: [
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
                      label: 'Entry history',
                      onTap: () => openPage(
                        context,
                        AppPage(
                          title: 'Entry & exit history',
                          children: [StudentHistoryBody(user: me)],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.notifications_none,
                      label: 'Alerts',
                      onTap: () => openPage(context, NotificationsScreen(user: me)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const SectionTitle('Recent requests'),
              const SizedBox(height: 12),
              if (recent.isEmpty)
                const EmptyState(
                  icon: Icons.inbox_outlined,
                  message: 'No requests yet. Use the quick actions to start.',
                )
              else
                ...recent.expand(
                  (r) => [RequestCard(request: r), const SizedBox(height: 12)],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.surfaceMuted,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
