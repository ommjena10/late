import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/decision_card.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

/// Faculty / Student Affairs queue for late-entry requests across all hostels.
/// Approving one alerts the hostel main office and the concerned warden. Fits one screen.
class ApprovalsTab extends StatefulWidget {
  const ApprovalsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<ApprovalsTab> createState() => _ApprovalsTabState();
}

class _ApprovalsTabState extends State<ApprovalsTab> {
  RequestStatus _filter = RequestStatus.pending;

  /// Height of one card: a pending card has buttons, a decided one has a line saying who
  /// decided. Each card also has the room and monthly usage line, and a reason if given.
  static double _rowHeight(LeaveRequest request) {
    var height = request.status == RequestStatus.pending ? 196.0 : 166.0;
    if (request.reason.isNotEmpty) height += 46;
    return height;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final items = appStore.requests
            .where(
              (r) => r.type == RequestType.lateEntry && r.status == _filter,
            )
            .toList();
        final limit = appStore.settings.lateEntryMonthlyLimit;

        return FitPage(
          children: [
            const Text(
              'Late entries',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Approve or reject late-entry requests. An approval alerts the hostel main '
              'office and the warden.',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 12),
            FilterRow<RequestStatus>(
              options: RequestStatus.values,
              selected: _filter,
              labelOf: (v) => v.label,
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<LeaveRequest>(
                items: items,
                heightOf: _rowHeight,
                emptyIcon: Icons.task_alt,
                emptyMessage:
                    'No ${_filter.label.toLowerCase()} late-entry requests.',
                itemBuilder: (context, request) {
                  final used = appStore.lateEntriesUsedThisMonth(
                    request.student,
                    on: request.from,
                  );
                  return DecisionCard(
                    request: request,
                    actor: widget.user,
                    detail: Text(
                      'Room ${request.student.room} · expected back ${request.arrivalTime} · '
                      '$used of $limit late entries used this month',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
