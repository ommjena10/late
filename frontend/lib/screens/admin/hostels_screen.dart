import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Every hostel with its warden, coordinator and live numbers. Super Admin can add one.
class HostelsScreen extends StatelessWidget {
  const HostelsScreen({super.key, required this.user});

  final AppUser user;

  void _addHostel(BuildContext context) {
    final name = TextEditingController();
    final block = TextEditingController();
    final warden = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add hostel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Hostel name'),
            ),
            TextField(
              controller: block,
              decoration: const InputDecoration(
                labelText: 'Block (e.g. Block D)',
              ),
            ),
            TextField(
              controller: warden,
              decoration: const InputDecoration(labelText: 'Warden name'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final n = name.text;
              final b = block.text;
              final w = warden.text;
              Navigator.of(dialogContext).pop();
              final result = await appStore.addHostelAsync(
                name: n,
                block: b,
                warden: w,
                actor: user,
              );
              if (context.mounted) {
                showAppMessage(context, result.message);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ).then((_) {
      name.dispose();
      block.dispose();
      warden.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final canManage = appStore.hasPermission(
          user,
          AppPermission.manageHostels,
        );
        return AppPage(
          title: 'Hostels',
          children: [
            Text(
              '${appStore.hostels.length} hostels',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 14),
            for (final hostel in appStore.hostels) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            hostel.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          hostel.block,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    KeyValueRow(label: 'Warden', value: hostel.warden),
                    const SizedBox(height: 6),
                    KeyValueRow(
                      label: 'Coordinator',
                      value:
                          appStore.coordinatorOf(hostel.name)?.name ??
                          'Not assigned',
                    ),
                    const SizedBox(height: 6),
                    KeyValueRow(
                      label: 'Students',
                      value: '${appStore.studentCountFor(hostel.name)}',
                    ),
                    const SizedBox(height: 6),
                    KeyValueRow(
                      label: 'Inside now',
                      value: '${appStore.insideCountFor(hostel.name)}',
                    ),
                    const SizedBox(height: 6),
                    KeyValueRow(
                      label: 'Pending requests',
                      value: '${appStore.pendingRequestsFor(hostel.name)}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 6),
            PrimaryButton(
              label: 'Add hostel',
              icon: Icons.add,
              onPressed: canManage ? () => _addHostel(context) : null,
            ),
            if (!canManage) ...[
              const SizedBox(height: 10),
              const Text(
                'Only accounts with the Manage hostels permission can add a hostel.',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
            ],
          ],
        );
      },
    );
  }
}
