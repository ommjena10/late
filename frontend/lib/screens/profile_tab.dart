import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';
import '../widgets/fit_page.dart';
import '../widgets/gate_pass_sheet.dart';
import 'about_screen.dart';

/// Profile for every role: details from the registration, gate pass for students,
/// password change, notification preference and sign out. Fits one screen.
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
              decoration: const InputDecoration(
                labelText: 'Confirm new password',
              ),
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
        final me = appStore.users.firstWhere(
          (u) => u.id == user.id,
          orElse: () => user,
        );
        final isStudent = me.role == UserRole.student;
        final isCoordinator = me.role == UserRole.coordinator;
        final warden = appStore.wardenOf(me.hostel);
        final canChangeSettings = appStore.hasPermission(
          me,
          AppPermission.manageSettings,
        );

        return FitScrollPage(
          leftCount: 6,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Profile',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ),
                Tooltip(
                  message: 'About',
                  child: CircleIconButton(
                    icon: Icons.help_outline,
                    onTap: () => openPage(context, const AboutScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    me.initials,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        me.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        me.role.label,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeyValueRow(
                    label: isStudent ? 'Registration no.' : 'Staff ID',
                    value: me.code,
                  ),
                  const SizedBox(height: 4),
                  KeyValueRow(
                    label: 'Hostel',
                    value: me.block.isEmpty
                        ? me.hostel
                        : '${me.hostel} · ${me.block}',
                  ),
                  if (isStudent) ...[
                    const SizedBox(height: 4),
                    KeyValueRow(label: 'Room', value: me.room),
                    const SizedBox(height: 4),
                    KeyValueRow(label: 'Branch', value: me.branch),
                    const SizedBox(height: 4),
                    KeyValueRow(label: 'Year / semester', value: me.yearSem),
                  ],
                  if (isCoordinator) ...[
                    const SizedBox(height: 4),
                    KeyValueRow(
                      label: 'Club / organization',
                      value: me.clubName,
                    ),
                  ],
                  const SizedBox(height: 4),
                  KeyValueRow(label: 'Email or phone', value: me.contact),
                  const SizedBox(height: 4),
                  KeyValueRow(
                    label: 'Hostel warden',
                    value:
                        warden?.name ?? appStore.hostelNamed(me.hostel).warden,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (isStudent) ...[
              PrimaryButton(
                label: 'Show gate pass',
                icon: Icons.qr_code_2,
                onPressed: () => showGatePass(context, me),
              ),
              const SizedBox(height: 8),
            ],
            SecondaryButton(
              label: 'Change password',
              icon: Icons.lock_outline,
              onPressed: () => _changePassword(context),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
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
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: 'Log out',
              icon: Icons.logout,
              onPressed: appStore.signOutAsync,
            ),
          ],
        );
      },
    );
  }
}
