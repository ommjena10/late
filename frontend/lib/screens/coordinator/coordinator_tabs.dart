import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/decision_card.dart';
import '../../widgets/request_card.dart';
import '../notifications_screen.dart';

/// Coordinator home: permission requests from the hostel that wait for a decision.
class CoordinatorHomeTab extends StatelessWidget {
  const CoordinatorHomeTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final me = appStore.users.firstWhere((u) => u.id == user.id, orElse: () => user);
        final pending = appStore
            .pendingForHostel(me.hostel)
            .where((r) => r.type != RequestType.lateEntry)
            .toList();
        final approved = appStore
            .requestsForHostel(me.hostel, status: RequestStatus.approved)
            .where((r) => r.type != RequestType.lateEntry)
            .length;
        final club = me.clubName.isEmpty ? 'Student Coordinator' : me.clubName;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(club, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
                        Text(
                          me.name,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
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
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      value: '${pending.length}',
                      label: 'Waiting for you',
                      background: AppColors.accentSoft,
                      foreground: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: StatCard(value: '$approved', label: 'Approved so far')),
                ],
              ),
              const SizedBox(height: 22),
              const SectionTitle('Permission requests'),
              const SizedBox(height: 4),
              const Text(
                'Approve or reject requests from your hostel. Add a note when you reject.',
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 14),
              LoadMoreList<LeaveRequest>(
                items: pending,
                emptyIcon: Icons.task_alt,
                emptyMessage: 'No requests are waiting for you.',
                itemBuilder: (context, request) => DecisionCard(request: request, actor: me),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Every permission, leave and outing request from the coordinator's hostel, with status.
class CoordinatorRequestsTab extends StatefulWidget {
  const CoordinatorRequestsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<CoordinatorRequestsTab> createState() => _CoordinatorRequestsTabState();
}

class _CoordinatorRequestsTabState extends State<CoordinatorRequestsTab> {
  RequestStatus? _filter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final all = appStore
            .requestsForHostel(widget.user.hostel)
            .where((r) => r.type != RequestType.lateEntry)
            .toList();
        final items = _filter == null ? all : all.where((r) => r.status == _filter).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Requests',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${all.length} from ${widget.user.hostel}',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              FilterRow<RequestStatus?>(
                options: const [null, RequestStatus.pending, RequestStatus.approved, RequestStatus.rejected],
                selected: _filter,
                labelOf: (v) => v?.label ?? 'All',
                onChanged: (v) => setState(() => _filter = v),
              ),
              const SizedBox(height: 16),
              LoadMoreList<LeaveRequest>(
                items: items,
                emptyIcon: Icons.inbox_outlined,
                emptyMessage: 'No requests in this list.',
                itemBuilder: (context, request) => RequestCard(
                  request: request,
                  showStudent: true,
                  footer: request.decisionNote.isEmpty
                      ? null
                      : Text(
                          'Note: ${request.decisionNote}',
                          style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
