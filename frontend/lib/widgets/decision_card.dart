import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'app_widgets.dart';
import 'common.dart';
import 'request_card.dart';

/// A request with Approve and Reject buttons. Rejecting asks for an optional note.
/// [detail] is extra information shown above the buttons, e.g. monthly late-entry usage.
class DecisionCard extends StatelessWidget {
  const DecisionCard({
    super.key,
    required this.request,
    required this.actor,
    this.detail,
  });

  final LeaveRequest request;
  final AppUser actor;
  final Widget? detail;

  Future<void> _apply(
    BuildContext context,
    RequestStatus status,
    String note, {
    bool emergencyOverride = false,
    String overrideReason = '',
  }) async {
    final result = await appStore.decideRequestAsync(
      request,
      status,
      actor,
      note: note,
      emergencyOverride: emergencyOverride,
      overrideReason: overrideReason,
    );
    if (!context.mounted) return;
    if (!result.ok &&
        status == RequestStatus.approved &&
        request.type == RequestType.lateEntry &&
        !emergencyOverride &&
        result.message.toLowerCase().contains('override')) {
      final ctrl = TextEditingController();
      final reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Monthly quota reached'),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Emergency override reason (at least 5 characters)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(ctrl.text),
              child: const Text('Override & Approve'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (reason != null && reason.trim().isNotEmpty && context.mounted) {
        await _apply(
          context,
          RequestStatus.approved,
          note,
          emergencyOverride: true,
          overrideReason: reason.trim(),
        );
      }
      return;
    }
    showAppMessage(context, result.message);
  }

  Future<void> _reject(BuildContext context) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject request'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Reason for rejection (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !context.mounted) return;
    _apply(context, RequestStatus.rejected, note);
  }

  @override
  Widget build(BuildContext context) {
    final pending = request.status == RequestStatus.pending;
    return RequestCard(
      request: request,
      showStudent: true,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (detail != null) ...[
            detail!,
            const SizedBox(height: 12),
          ],
          if (pending)
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Reject',
                    icon: Icons.close,
                    danger: true,
                    onPressed: () => _reject(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Approve',
                    icon: Icons.check,
                    onPressed: () => _apply(context, RequestStatus.approved, ''),
                  ),
                ),
              ],
            )
          else
            Text(
              request.decisionNote.isEmpty
                  ? 'Decided by ${request.decidedBy}'
                  : 'Decided by ${request.decidedBy}. Note: ${request.decisionNote}',
              style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.inkMuted),
            ),
        ],
      ),
    );
  }
}
