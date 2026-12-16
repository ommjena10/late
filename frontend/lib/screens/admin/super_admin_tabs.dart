import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../notifications_screen.dart';
import 'bulk_upload_screen.dart';
import 'hostels_screen.dart';
import 'registrations_tab.dart';
import 'reports_tab.dart';
import 'settings_screen.dart';

/// Super Admin home: overview numbers, quick actions and the latest audit events.
class SuperAdminHomeTab extends StatelessWidget {
  const SuperAdminHomeTab({super.key, required this.user});

  final AppUser user;

  Future<void> _confirmRotate(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rotate JWT key?'),
        content: const Text(
          'New logins will use the new key. Existing sessions stay valid until their tokens expire.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Rotate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final result = await appStore.rotateJwtKeyAsync(user);
    if (context.mounted) {
      showAppMessage(context, result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final now = DateTime.now();
        final pendingRegistrations =
            appStore.registrations.where((r) => r.status == RequestStatus.pending).length;
        final scansToday = appStore.scans
            .where((s) => s.at.year == now.year && s.at.month == now.month && s.at.day == now.day)
            .length;
        final half = (MediaQuery.sizeOf(context).width - 50) / 2;

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Super Admin',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'System overview',
                          style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                        ),
                      ],
                    ),
                  ),
                  NotificationBell(
                    count: appStore.unreadCountFor(user),
                    onTap: () => openPage(context, NotificationsScreen(user: user)),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: StatCard(value: '${appStore.users.length}', label: 'Accounts')),
                  const SizedBox(width: 10),
                  Expanded(child: StatCard(value: '${appStore.hostels.length}', label: 'Hostels')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      value: '$pendingRegistrations',
                      label: 'Waiting approval',
                      background: AppColors.accentSoft,
                      foreground: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: StatCard(value: '$scansToday', label: 'Gate scans today')),
                ],
              ),
              const SizedBox(height: 22),
              const SectionTitle('Quick actions'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.vpn_key_outlined,
                      label: 'Rotate JWT key',
                      onTap: () => _confirmRotate(context),
                    ),
                  ),
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.upload_file,
                      label: 'Bulk upload',
                      onTap: () => openPage(context, BulkUploadScreen(user: user)),
                    ),
                  ),
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.apartment,
                      label: 'Hostels',
                      onTap: () => openPage(context, HostelsScreen(user: user)),
                    ),
                  ),
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.tune,
                      label: 'Settings',
                      onTap: () => openPage(context, SettingsScreen(user: user)),
                    ),
                  ),
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.insights_outlined,
                      label: 'Reports',
                      onTap: () => openPage(
                        context,
                        AppPage(title: 'Reports', children: [AdminReportsBody(user: user)]),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: half,
                    child: _ActionTile(
                      icon: Icons.how_to_reg_outlined,
                      label: 'Approvals',
                      onTap: () => openPage(
                        context,
                        AppPage(title: 'Registrations', children: [RegistrationsTab(user: user)]),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const SectionTitle('Latest audit events'),
              const SizedBox(height: 12),
              for (final log in appStore.logs.take(5)) ...[
                _LogTile(log: log),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: AppColors.surfaceMuted,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Searchable list of every account, with role filters. Tap one to edit it.
class SuperAdminUsersTab extends StatefulWidget {
  const SuperAdminUsersTab({super.key, required this.user});

  final AppUser user;

  @override
  State<SuperAdminUsersTab> createState() => _SuperAdminUsersTabState();
}

class _SuperAdminUsersTabState extends State<SuperAdminUsersTab> {
  final _search = TextEditingController();
  String _query = '';
  UserRole? _role;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openEditor(AppUser target) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _UserEditor(target: target, actor: widget.user),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final q = _query.trim().toLowerCase();
        final items = appStore.users.where((u) {
          if (_role != null && u.role != _role) return false;
          if (q.isEmpty) return true;
          return u.name.toLowerCase().contains(q) ||
              u.code.toLowerCase().contains(q) ||
              u.hostel.toLowerCase().contains(q);
        }).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Users & roles',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${appStore.users.length} accounts. Tap a user to change role, permissions or status.',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _search,
                hint: 'Search name, code or hostel',
                icon: Icons.search,
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 14),
              FilterRow<UserRole?>(
                options: [null, ...UserRole.values],
                selected: _role,
                labelOf: (v) => v?.shortLabel ?? 'All',
                onChanged: (v) => setState(() => _role = v),
              ),
              const SizedBox(height: 14),
              LoadMoreList<AppUser>(
                items: items,
                pageSize: 25,
                emptyIcon: Icons.group_outlined,
                emptyMessage: 'No accounts match.',
                itemBuilder: (context, u) => GestureDetector(
                  onTap: () => _openEditor(u),
                  child: AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.surfaceMuted,
                          child: Text(
                            u.initials,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text(
                                '${u.code} · ${u.hostel}',
                                style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        StatusPill(
                          label: u.role.shortLabel,
                          background: AppColors.surfaceMuted,
                          foreground: AppColors.primary,
                        ),
                        if (!u.active) ...[
                          const SizedBox(width: 6),
                          StatusPill(
                            label: 'Inactive',
                            background: AppColors.dangerSoft,
                            foreground: AppColors.danger,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Bottom sheet for one account: role, permissions and active status.
class _UserEditor extends StatelessWidget {
  const _UserEditor({required this.target, required this.actor});

  final AppUser target;
  final AppUser actor;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final current = appStore.users.firstWhere((u) => u.id == target.id, orElse: () => target);
        final isSuperAdmin = appStore.hasPermission(actor, AppPermission.manageSettings) &&
            appStore.users.firstWhere((u) => u.id == actor.id, orElse: () => actor).role ==
                UserRole.superAdmin;

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(current.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    '${current.code} · ${current.hostel}',
                    style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                  ),
                  if (!isSuperAdmin) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Only a Super Admin can change roles, permissions or status.',
                      style: TextStyle(fontSize: 12, color: AppColors.danger),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text('Role', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final role in UserRole.values)
                        AppChoiceChip(
                          label: role.shortLabel,
                          selected: role == current.role,
                          onTap: isSuperAdmin
                              ? () async {
                                  final r = await appStore.assignRoleAsync(current, role, actor);
                                  if (context.mounted && !r.ok) showAppMessage(context, r.message);
                                }
                              : null,
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text('Permissions', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  for (final perm in AppPermission.values)
                    AppSwitchTile(
                      title: perm.label,
                      subtitle: appStore.hasPermission(current, perm)
                          ? 'Granted'
                          : 'Not granted',
                      value: appStore.hasPermission(current, perm),
                      onChanged: isSuperAdmin
                          ? (v) async {
                              final r = await appStore.setPermissionAsync(current, perm, v, actor);
                              if (context.mounted && !r.ok) showAppMessage(context, r.message);
                            }
                          : (_) {},
                    ),
                  const SizedBox(height: 8),
                  AppSwitchTile(
                    title: 'Active account',
                    subtitle: current.active
                        ? 'Can sign in'
                        : 'Sign-in is blocked',
                    value: current.active,
                    onChanged: isSuperAdmin
                        ? (v) async {
                            final r = await appStore.setActiveAsync(current, v, actor);
                            if (context.mounted && !r.ok) showAppMessage(context, r.message);
                          }
                        : (_) {},
                  ),
                  const SizedBox(height: 18),
                  SecondaryButton(
                    label: 'Done',
                    icon: Icons.check,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Audit trail with category filters and search.
class SuperAdminLogsTab extends StatefulWidget {
  const SuperAdminLogsTab({super.key});

  @override
  State<SuperAdminLogsTab> createState() => _SuperAdminLogsTabState();
}

enum _LogCategory { all, gate, requests, approvals, attendance, users, settings }

class _SuperAdminLogsTabState extends State<SuperAdminLogsTab> {
  final _search = TextEditingController();
  String _query = '';
  _LogCategory _category = _LogCategory.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _label(_LogCategory c) => switch (c) {
        _LogCategory.all => 'All',
        _LogCategory.gate => 'Gate',
        _LogCategory.requests => 'Requests',
        _LogCategory.approvals => 'Approvals',
        _LogCategory.attendance => 'Attendance',
        _LogCategory.users => 'Users',
        _LogCategory.settings => 'Settings',
      };

  bool _inCategory(AuditLog log) {
    final a = log.action.toLowerCase();
    return switch (_category) {
      _LogCategory.all => true,
      _LogCategory.gate => a.contains('entry') || a.contains('exit') || a.contains('scan'),
      _LogCategory.requests => a.contains('submitted') || a.contains('requested'),
      _LogCategory.approvals => a.contains('approved') || a.contains('rejected'),
      _LogCategory.attendance => a.contains('attendance'),
      _LogCategory.users => a.contains('role') ||
          a.contains('activated') ||
          a.contains('deactivated') ||
          a.contains('granted') ||
          a.contains('removed'),
      _LogCategory.settings => a.contains('settings') || a.contains('jwt') || a.contains('hostel'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final q = _query.trim().toLowerCase();
        final items = appStore.logs.where((log) {
          if (!_inCategory(log)) return false;
          if (q.isEmpty) return true;
          return log.action.toLowerCase().contains(q) || log.actor.toLowerCase().contains(q);
        }).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Audit logs',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final csv = await appStore.exportAuditLogsCsvAsync(query: _query.trim());
                      if (!context.mounted) return;
                      if (csv == null) {
                        showAppMessage(context, 'Exported ${items.length} log lines');
                        return;
                      }
                      final lines = csv.trim().split('\n').length;
                      showAppMessage(context, 'Exported $lines audit log line(s) from CSV');
                    },
                    child: const Text('Export'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _search,
                hint: 'Search action or person',
                icon: Icons.search,
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 14),
              FilterRow<_LogCategory>(
                options: _LogCategory.values,
                selected: _category,
                labelOf: _label,
                onChanged: (v) => setState(() => _category = v),
              ),
              const SizedBox(height: 14),
              LoadMoreList<AuditLog>(
                items: items,
                pageSize: 30,
                gap: 8,
                emptyIcon: Icons.receipt_long_outlined,
                emptyMessage: 'No log entries match.',
                itemBuilder: (context, log) => _LogTile(log: log),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log});

  final AuditLog log;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(log.action, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            '${log.actor} · ${formatDate(log.at)} ${formatTime(log.at)}',
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
