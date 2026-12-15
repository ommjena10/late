import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/decision_card.dart';

/// Faculty / Student Affairs queue for late-entry requests across all hostels.
/// Approving one alerts the hostel main office and the concerned warden.
class ApprovalsTab extends StatefulWidget {
  const ApprovalsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<ApprovalsTab> createState() => _ApprovalsTabState();
}

class _ApprovalsTabState extends State<ApprovalsTab> {
  RequestStatus _filter = RequestStatus.pending;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final items = appStore.requests
            .where((r) => r.type == RequestType.lateEntry && r.status == _filter)
            .toList();
        final limit = appStore.settings.lateEntryMonthlyLimit;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Late entries',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Approve or reject late-entry requests. An approval alerts the hostel main office and the warden.',
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              FilterRow<RequestStatus>(
                options: RequestStatus.values,
                selected: _filter,
                labelOf: (v) => v.label,
                onChanged: (v) => setState(() => _filter = v),
              ),
              const SizedBox(height: 16),
              LoadMoreList<LeaveRequest>(
                items: items,
                emptyIcon: Icons.task_alt,
                emptyMessage: 'No ${_filter.label.toLowerCase()} late-entry requests.',
                itemBuilder: (context, request) {
                  final used = appStore.lateEntriesUsedThisMonth(request.student, on: request.from);
                  return DecisionCard(
                    request: request,
                    actor: widget.user,
                    detail: Text(
                      'Room ${request.student.room} · expected back ${request.arrivalTime} · '
                      '$used of $limit late entries used this month',
                      style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.inkMuted),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
