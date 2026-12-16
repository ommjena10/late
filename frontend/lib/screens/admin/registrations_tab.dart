import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

/// Student and coordinator sign-ups waiting for approval. Super Admin and Faculty
/// with the Approve registrations permission can approve or reject them.
class RegistrationsTab extends StatefulWidget {
  const RegistrationsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<RegistrationsTab> createState() => _RegistrationsTabState();
}

class _RegistrationsTabState extends State<RegistrationsTab> {
  RequestStatus _filter = RequestStatus.pending;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final canApprove = appStore.hasPermission(
          widget.user,
          AppPermission.approveRegistrations,
        );
        final items = appStore.registrations
            .where((r) => r.status == _filter)
            .toList();

        return FitPage(
          children: [
            const Text(
              'Registrations',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              canApprove
                  ? 'Approve or reject new student and coordinator sign-ups.'
                  : 'You can view sign-ups. Approving needs the Approve registrations permission.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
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
              child: PagedList<Registration>(
                items: items,
                heightOf: (reg) =>
                    (reg.status == RequestStatus.pending && canApprove)
                    ? 226
                    : 150,
                emptyIcon: Icons.how_to_reg_outlined,
                emptyMessage:
                    'No ${_filter.label.toLowerCase()} registrations.',
                itemBuilder: (context, reg) => _RegistrationCard(
                  reg: reg,
                  actor: widget.user,
                  canApprove: canApprove,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard({
    required this.reg,
    required this.actor,
    required this.canApprove,
  });

  final Registration reg;
  final AppUser actor;
  final bool canApprove;

  Future<void> _decide(BuildContext context, bool approve) async {
    final result = await appStore.decideRegistrationAsync(reg, approve, actor);
    if (context.mounted) {
      showAppMessage(context, result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isCoordinator = reg.role == UserRole.coordinator;
    final pending = reg.status == RequestStatus.pending;
    final statusBackground = switch (reg.status) {
      RequestStatus.pending => AppColors.surfaceMuted,
      RequestStatus.approved => AppColors.successSoft,
      RequestStatus.rejected => AppColors.dangerSoft,
    };
    final statusForeground = switch (reg.status) {
      RequestStatus.pending => AppColors.primary,
      RequestStatus.approved => AppColors.success,
      RequestStatus.rejected => AppColors.danger,
    };

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconThumb(
                icon: Icons.person_outline,
                background: AppColors.lavender,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reg.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${isCoordinator ? 'Student Coordinator' : 'Student'} · ${reg.code}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: reg.status.label,
                background: statusBackground,
                foreground: statusForeground,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DetailLine('${reg.hostel} · Room ${reg.room} · ${reg.branch}'),
          const SizedBox(height: 3),
          _DetailLine(
            isCoordinator
                ? 'Club: ${reg.clubName} · ${reg.contact}'
                : '${reg.yearSem} · ${reg.contact}',
          ),
          const SizedBox(height: 3),
          _DetailLine(
            'Submitted ${formatDate(reg.submittedAt)} · ${formatTime(reg.submittedAt)}',
          ),
          if (pending && canApprove) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Reject',
                    icon: Icons.close,
                    onPressed: () => _decide(context, false),
                    danger: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Approve',
                    icon: Icons.check,
                    onPressed: () => _decide(context, true),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
    );
  }
}
