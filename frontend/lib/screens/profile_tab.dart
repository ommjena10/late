import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';
import '../widgets/gate_pass_sheet.dart';

/// Profile for every role: details from the registration, gate pass for students,
/// password change, notification preference and sign out.
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key, required this.user});

  final AppUser user;

  String? _checkPassword(String next, String confirm) {
    if (next.length < 6) return 'New password must be at least 6 characters';
    if (next != confirm) return 'The new passwords do not match';
    return null;
  }

  void _changePassword(BuildContext context) {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Change password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm new password'),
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
              final problem = _checkPassword(next.text, confirm.text);
              if (problem != null) {
                Navigator.of(dialogContext).pop();
                showAppMessage(context, problem);
                return;
              }
              final curr = current.text;
              final nextPwd = next.text;
              Navigator.of(dialogContext).pop();
              final result = await appStore.changePasswordAsync(
                currentPassword: curr,
                newPassword: nextPwd,
              );
              if (context.mounted) {
                showAppMessage(context, result.message);
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    ).then((_) {
      current.dispose();
      next.dispose();
      confirm.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final me = appStore.users.firstWhere((u) => u.id == user.id, orElse: () => user);
        final isStudent = me.role == UserRole.student;
        final isCoordinator = me.role == UserRole.coordinator;
        final warden = appStore.wardenOf(me.hostel);
        final canChangeSettings = appStore.hasPermission(me, AppPermission.manageSettings);

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Profile',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 22),
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 46,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        me.initials,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      me.name,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      me.role.label,
                      style: const TextStyle(fontSize: 14, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KeyValueRow(label: isStudent ? 'Registration no.' : 'Staff ID', value: me.code),
                    const SizedBox(height: 8),
                    KeyValueRow(label: 'Hostel', value: me.hostel),
                    if (me.block.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      KeyValueRow(label: 'Block', value: me.block),
                    ],
                    if (isStudent) ...[
                      const SizedBox(height: 8),
                      KeyValueRow(label: 'Room', value: me.room),
                      const SizedBox(height: 8),
                      KeyValueRow(label: 'Branch', value: me.branch),
                      const SizedBox(height: 8),
                      KeyValueRow(label: 'Year / semester', value: me.yearSem),
                    ],
                    if (isCoordinator) ...[
                      const SizedBox(height: 8),
                      KeyValueRow(label: 'Club / organization', value: me.clubName),
                    ],
                    const SizedBox(height: 8),
                    KeyValueRow(label: 'Email or phone', value: me.contact),
                    const SizedBox(height: 8),
                    KeyValueRow(label: 'Hostel warden', value: warden?.name ?? appStore.hostelNamed(me.hostel).warden),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isStudent) ...[
                PrimaryButton(
                  label: 'Show gate pass',
                  icon: Icons.qr_code_2,
                  onPressed: () => showGatePass(context, me),
                ),
                const SizedBox(height: 12),
              ],
              SecondaryButton(
                label: 'Change password',
                icon: Icons.lock_outline,
                onPressed: () => _changePassword(context),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: AppSwitchTile(
                  title: 'Push notifications',
                  subtitle: canChangeSettings
                      ? 'Also send alerts to this phone'
                      : 'Set by the Super Admin',
                  value: appStore.settings.pushNotifications,
                  onChanged: canChangeSettings
                      ? (v) async {
                          final result = await appStore.updateSettingsAsync(
                            actor: me,
                            pushNotifications: v,
                          );
                          if (context.mounted && !result.ok) {
                            showAppMessage(context, result.message);
                          }
                        }
                      : (_) {},
                ),
              ),
              const SizedBox(height: 16),
              SecondaryButton(
                label: 'Log out',
                icon: Icons.logout,
                onPressed: appStore.signOutAsync,
              ),
            ],
          ),
        );
      },
    );
  }
}
