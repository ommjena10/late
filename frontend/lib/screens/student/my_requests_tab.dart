import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';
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
        final me = appStore.users.firstWhere(
          (u) => u.id == widget.user.id,
          orElse: () => widget.user,
        );
        final all = appStore.requestsFor(me);
        final items = _filter == null
            ? all
            : all.where((r) => r.status == _filter).toList();

        return FitPage(
          children: [
            const Text(
              'My Requests',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              '${all.length} submitted',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'New request',
              icon: Icons.add,
              onPressed: () => openPage(context, NewRequestScreen(user: me)),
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
                rowHeight: 76,
                heightOf: _rowHeight,
                emptyMessage: 'No requests in this list.',
                itemBuilder: (context, request) =>
                    _RequestTile(request: request),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Notes shown under a request: when a late entry should be back, cancellation, and the
/// note from whoever decided on it.
List<String> _notesFor(LeaveRequest request) {
  final notes = <String>[];
  if (request.type == RequestType.lateEntry && request.arrivalTime.isNotEmpty) {
    notes.add('Expected back at ${request.arrivalTime}');
  }
  if (request.backendStatus == 'CANCELLED') {
    notes.add('Cancelled');
  }
  if (request.decisionNote.isNotEmpty) {
    notes.add('Note from ${request.decidedBy}: ${request.decisionNote}');
  }
  return notes;
}

/// Height of one row: the card, then the reason and the footer where they are shown.
/// Footer parts are sized to match [_RequestTile]: notes take up to two lines, and the
/// cancel button is 36 pixels tall.
double _rowHeight(LeaveRequest request) {
  final hasNotes = _notesFor(request).isNotEmpty;
  final isPending = request.status == RequestStatus.pending;
  var height = 78.0;
  if (request.reason.isNotEmpty) height += 50;
  if (hasNotes || isPending) {
    height +=
        10 +
        (hasNotes ? 34 : 0) +
        (hasNotes && isPending ? 8 : 0) +
        (isPending ? 36 : 0) +
        2;
  }
  return height;
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.request});

  final LeaveRequest request;

  Future<void> _cancel(BuildContext context) async {
    final result = await appStore.cancelRequestAsync(request);
    if (context.mounted) {
      showAppMessage(context, result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = _notesFor(request);
    final isPending = request.status == RequestStatus.pending;

    return RequestCard(
      request: request,
      footer: (notes.isEmpty && !isPending)
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (notes.isNotEmpty)
                  Text(
                    notes.join('\n'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.inkMuted,
                    ),
                  ),
                if (isPending) ...[
                  if (notes.isNotEmpty) const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _cancel(context),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text(
                        'Cancel request',
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
