import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';
import 'hostel_data_screen.dart';

/// Hostels tab: see the other hostels, ask their warden for data, and open
/// whatever they have approved, for the days they approved.
class WardenNetworkTab extends StatelessWidget {
  const WardenNetworkTab({super.key, required this.user});

  final AppUser user;

  void _openRequestSheet(BuildContext context, Hostel hostel) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _DataRequestSheet(user: user, hostel: hostel),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final others = appStore.hostels.where((h) => h.name != user.hostel).toList();
        final mine = appStore.dataRequests.where((r) => r.requester.id == user.id).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Hostels',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              const Text(
                "Ask another hostel's warden for data. Access ends after the days you asked for.",
                style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 22),
              const SectionTitle('Other hostels'),
              const SizedBox(height: 12),
              for (final hostel in others) ...[
                _OtherHostelCard(
                  hostel: hostel,
                  onRequest: () => _openRequestSheet(context, hostel),
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 10),
              const SectionTitle('My data requests'),
              const SizedBox(height: 12),
              if (mine.isEmpty)
                const EmptyState(
                  icon: Icons.inbox_outlined,
                  message: 'You have not asked for any data yet.',
                )
              else
                ...mine.expand(
                  (r) => [_MyRequestCard(request: r, user: user), const SizedBox(height: 12)],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OtherHostelCard extends StatelessWidget {
  const _OtherHostelCard({required this.hostel, required this.onRequest});

  final Hostel hostel;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final pending = appStore.pendingRequestsFor(hostel.name);
    return AppCard(
      child: Row(
        children: [
          IconThumb(icon: Icons.apartment, background: AppColors.lavender),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hostel.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${hostel.block} · ${hostel.warden}',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  '$pending pending request${pending == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: onRequest,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Request',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MyRequestCard extends StatelessWidget {
  const _MyRequestCard({required this.request, required this.user});

  final DataRequest request;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final expires = request.expiresAt;
    final statusLabel = switch (request.status) {
      RequestStatus.pending => 'Pending',
      RequestStatus.rejected => 'Rejected',
      RequestStatus.approved => request.isActive ? 'Active' : 'Expired',
    };
    final statusColor = switch (request.status) {
      RequestStatus.pending => AppColors.primary,
      RequestStatus.rejected => AppColors.danger,
      RequestStatus.approved => request.isActive ? AppColors.success : AppColors.inkMuted,
    };
    final statusBackground = switch (request.status) {
      RequestStatus.pending => AppColors.surfaceMuted,
      RequestStatus.rejected => AppColors.dangerSoft,
      RequestStatus.approved => request.isActive ? AppColors.successSoft : AppColors.surfaceMuted,
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconThumb(icon: request.scope.icon, background: AppColors.lavender),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.scope.label,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${request.targetHostel} · ${request.days} day${request.days == 1 ? '' : 's'}',
                      style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ),
            ],
          ),
          if (request.isActive && expires != null) ...[
            const SizedBox(height: 10),
            Text(
              'Access until ${formatDate(expires)}, ${formatTime(expires)}',
              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Open data',
              icon: Icons.visibility_outlined,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => HostelDataScreen(request: request)),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// Bottom sheet to ask a warden for one kind of data for a set number of days.
class _DataRequestSheet extends StatefulWidget {
  const _DataRequestSheet({required this.user, required this.hostel});

  final AppUser user;
  final Hostel hostel;

  @override
  State<_DataRequestSheet> createState() => _DataRequestSheetState();
}

class _DataRequestSheetState extends State<_DataRequestSheet> {
  final _reason = TextEditingController();
  DataScope _scope = DataScope.roster;
  int _days = 1;
  bool _sending = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please give a reason')),
      );
      return;
    }
    setState(() => _sending = true);
    final result = await appStore.submitDataRequestAsync(
      requester: widget.user,
      targetHostel: widget.hostel.name,
      scope: _scope,
      days: _days,
      reason: reason,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!result.ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(content: Text(result.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Request data',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'From ${widget.hostel.name} · ${widget.hostel.warden}',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 20),
              const Text(
                'What do you need?',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final scope in DataScope.values)
                    AppChoiceChip(
                      label: scope.label,
                      selected: scope == _scope,
                      onTap: () => setState(() => _scope = scope),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'For how many days?',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final days in [1, 3, 7])
                    AppChoiceChip(
                      label: '$days day${days == 1 ? '' : 's'}',
                      selected: days == _days,
                      onTap: () => setState(() => _days = days),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _reason,
                hint: 'Why do you need it?',
                maxLines: 3,
                fill: AppColors.field,
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: _sending ? 'Sending...' : 'Send request',
                icon: Icons.send,
                onPressed: _sending ? null : _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
