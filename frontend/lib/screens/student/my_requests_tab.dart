import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/request_card.dart';
import 'new_request_screen.dart';

/// All requests the student has sent, filterable by status, with a button to add one.
class MyRequestsTab extends StatefulWidget {
  const MyRequestsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<MyRequestsTab> createState() => _MyRequestsTabState();
}

class _MyRequestsTabState extends State<MyRequestsTab> {
  RequestStatus? _filter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final me = appStore.users.firstWhere((u) => u.id == widget.user.id, orElse: () => widget.user);
        final all = appStore.requestsFor(me);
        final items = _filter == null ? all : all.where((r) => r.status == _filter).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'My Requests',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${all.length} submitted',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'New request',
                icon: Icons.add,
                onPressed: () => openPage(context, NewRequestScreen(user: me)),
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
                itemBuilder: (context, request) => _RequestTile(request: request),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final notes = <String>[];
    if (request.type == RequestType.lateEntry && request.arrivalTime.isNotEmpty) {
      notes.add('Expected back at ${request.arrivalTime}');
    }
    if (request.decisionNote.isNotEmpty) {
      notes.add('Note from ${request.decidedBy}: ${request.decisionNote}');
    }
    return RequestCard(
      request: request,
      footer: notes.isEmpty
          ? null
          : Text(
              notes.join('\n'),
              style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.inkMuted),
            ),
    );
  }
}
