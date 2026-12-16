import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Global application settings: late-entry limit, curfew, grace period and switches.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late int _limit = appStore.settings.lateEntryMonthlyLimit;
  late int _curfewHour = appStore.settings.curfewHour;
  late int _grace = appStore.settings.graceMinutes;
  late bool _push = appStore.settings.pushNotifications;
  late bool _maintenance = appStore.settings.maintenanceMode;
  bool _saving = false;

  static const _curfewChoices = [21, 22, 23];
  static const _graceChoices = [0, 5, 10, 15, 30];

  String _hourLabel(int hour) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$h12:00 ${hour < 12 ? 'AM' : 'PM'}';
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final result = await appStore.updateSettingsAsync(
      actor: widget.user,
      lateLimit: _limit,
      curfewHour: _curfewHour,
      curfewMinute: 0,
      graceMinutes: _grace,
      pushNotifications: _push,
      maintenanceMode: _maintenance,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    showAppMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final canSave = appStore.hasPermission(
      widget.user,
      AppPermission.manageSettings,
    );

    return AppPage(
      title: 'Global settings',
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Late entries per month',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'How many late entries each student can use in a calendar month.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: _limit > 1
                        ? () => setState(() => _limit--)
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      '$_limit',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: _limit < 10
                        ? () => setState(() => _limit++)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Curfew',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'After curfew, entry needs an approved late entry for that day.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hour in _curfewChoices)
                    AppChoiceChip(
                      label: _hourLabel(hour),
                      selected: hour == _curfewHour,
                      onTap: () => setState(() => _curfewHour = hour),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Grace period',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final minutes in _graceChoices)
                    AppChoiceChip(
                      label: minutes == 0 ? 'None' : '$minutes min',
                      selected: minutes == _grace,
                      onTap: () => setState(() => _grace = minutes),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            children: [
              AppSwitchTile(
                title: 'Push notifications',
                subtitle: 'Send alerts to phones as well as in the app',
                value: _push,
                onChanged: (v) => setState(() => _push = v),
              ),
              const Divider(height: 24),
              AppSwitchTile(
                title: 'Maintenance mode',
                subtitle: 'Only Super Admin can sign in while this is on',
                value: _maintenance,
                onChanged: (v) => setState(() => _maintenance = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton(
          label: _saving ? 'Saving...' : 'Save settings',
          icon: Icons.save_outlined,
          onPressed: (canSave && !_saving) ? _save : null,
        ),
        if (!canSave) ...[
          const SizedBox(height: 10),
          const Text(
            'You need the Manage settings permission to change these.',
            style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
        ],
      ],
    );
  }
}
