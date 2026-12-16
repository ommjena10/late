import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/decision_card.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';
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
        final me = appStore.users.firstWhere(
          (u) => u.id == user.id,
          orElse: () => user,
        );
        final pending = appStore
            .pendingForHostel(me.hostel)
            .where((r) => r.type != RequestType.lateEntry)
            .toList();
        final approved = appStore
            .requestsForHostel(me.hostel, status: RequestStatus.approved)
            .where((r) => r.type != RequestType.lateEntry)
            .length;
        final club = me.clubName.isEmpty ? 'Student Coordinator' : me.clubName;

        return FitPage(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        club,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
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
                Expanded(
                  child: StatCard(value: '$approved', label: 'Approved so far'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const SectionTitle('Permission requests'),
            const SizedBox(height: 4),
            const Text(
              'Approve or reject requests from your hostel.',
              style: TextStyle(fontSize: 12.5, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<LeaveRequest>(
                items: pending,
                heightOf: (request) => request.reason.isEmpty ? 150 : 196,
                emptyIcon: Icons.task_alt,
                emptyMessage: 'No requests are waiting for you.',
                itemBuilder: (context, request) =>
                    DecisionCard(request: request, actor: me),
              ),
            ),
          ],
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
        final items = _filter == null
            ? all
            : all.where((r) => r.status == _filter).toList();

        return FitPage(
          children: [
            const Text(
              'Requests',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              '${all.length} from ${widget.user.hostel}',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            FilterRow<RequestStatus?>(
              options: const [
                null,
                RequestStatus.pending,
                RequestStatus.approved,
                RequestStatus.rejected,
              ],
              selected: _filter,
              labelOf: (v) => v?.label ?? 'All',
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<LeaveRequest>(
                items: items,
                heightOf: _rowHeight,
                emptyMessage: 'No requests in this list.',
                itemBuilder: (context, request) => RequestCard(
                  request: request,
                  showStudent: true,
                  footer: request.decisionNote.isEmpty
                      ? null
                      : Text(
                          'Note: ${request.decisionNote}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                          ),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Row height for a request: the card, the reason when there is one, and the decision note.
double _rowHeight(LeaveRequest request) {
  var height = 78.0;
  if (request.reason.isNotEmpty) height += 50;
  if (request.decisionNote.isNotEmpty) height += 46;
  return height;
}
