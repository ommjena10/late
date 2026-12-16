import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/entrance.dart';
import '../widgets/layout.dart';
import 'admin/bulk_upload_screen.dart';
import 'admin/registrations_tab.dart';
import 'admin/reports_tab.dart';
import 'admin/super_admin_tabs.dart';
import 'common/student_search_tab.dart';
import 'coordinator/coordinator_tabs.dart';
import 'guard/expected_list_tab.dart';
import 'guard/guard_logs_tab.dart';
import 'guard/guard_scanner_tab.dart';
import 'profile_tab.dart';
import 'staff/approvals_tab.dart';
import 'staff/attendance_tab.dart';
import 'staff/warden_home_tab.dart';
import 'staff/warden_network_tab.dart';
import 'student/my_requests_tab.dart';
import 'student/student_history_tab.dart';
import 'student/student_home_tab.dart';

/// Signed-in home. Phones in portrait get a bottom bar. Phones in landscape and
/// tablets get a side rail, so every tab fits the screen in either orientation.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.user});

  final AppUser user;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int _index = 0;
  late final List<_TabSpec> _tabs = _tabsFor(widget.user);

  /// Same key in both layouts, so the open tab keeps its state when the phone is turned.
  final GlobalKey _bodyKey = GlobalKey();

  void _select(int index) {
    setState(() => _index = index);
    appStore.refreshSessionData();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height || size.width >= 700;

    final body = Container(
      key: _bodyKey,
      decoration: const BoxDecoration(gradient: AppGradients.backdrop),
      child: IndexedStack(
        index: _index,
        children: [
          for (final tab in _tabs) ContentWidth(maxWidth: 760, child: tab.page),
        ],
      ),
    );

    if (wide) {
      return FadeSlideIn(
        child: Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.selected,
                  backgroundColor: AppColors.surface,
                  destinations: [
                    for (final tab in _tabs)
                      NavigationRailDestination(
                        icon: Icon(tab.icon),
                        label: Text(tab.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      );
    }

    return FadeSlideIn(
      child: Scaffold(
        body: SafeArea(bottom: false, child: body),
        bottomNavigationBar: AppBottomNav(
          items: [
            for (final tab in _tabs) NavItem(icon: tab.icon, label: tab.label),
          ],
          index: _index,
          onSelected: _select,
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({required this.icon, required this.label, required this.page});

  final IconData icon;
  final String label;
  final Widget page;
}

List<_TabSpec> _tabsFor(AppUser user) {
  return switch (user.role) {
    UserRole.student => [
      _TabSpec(
        icon: Icons.home_outlined,
        label: 'Home',
        page: StudentHomeTab(user: user),
      ),
      _TabSpec(
        icon: Icons.assignment_outlined,
        label: 'Requests',
        page: MyRequestsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.history,
        label: 'History',
        page: StudentHistoryTab(user: user),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
    UserRole.coordinator => [
      _TabSpec(
        icon: Icons.home_outlined,
        label: 'Home',
        page: CoordinatorHomeTab(user: user),
      ),
      _TabSpec(
        icon: Icons.assignment_outlined,
        label: 'Requests',
        page: CoordinatorRequestsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
    UserRole.admin => [
      _TabSpec(
        icon: Icons.fact_check_outlined,
        label: 'Late entry',
        page: ApprovalsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.how_to_reg_outlined,
        label: 'Register',
        page: RegistrationsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.insights_outlined,
        label: 'Reports',
        page: AdminReportsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.upload_file,
        label: 'Upload',
        page: BulkUploadTab(user: user),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
    UserRole.warden => [
      _TabSpec(
        icon: Icons.home_outlined,
        label: 'Home',
        page: WardenHomeTab(user: user),
      ),
      _TabSpec(
        icon: Icons.fact_check_outlined,
        label: 'Attendance',
        page: AttendanceTab(user: user),
      ),
      _TabSpec(
        icon: Icons.apartment,
        label: 'Hostels',
        page: WardenNetworkTab(user: user),
      ),
      _TabSpec(
        icon: Icons.people_outline,
        label: 'Students',
        page: StudentSearchTab(user: user),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
    UserRole.guard => [
      _TabSpec(
        icon: Icons.qr_code_scanner,
        label: 'Scan',
        page: GuardScannerTab(user: user),
      ),
      _TabSpec(
        icon: Icons.event_available_outlined,
        label: 'Expected',
        page: ExpectedListTab(user: user),
      ),
      _TabSpec(
        icon: Icons.search,
        label: 'Search',
        page: StudentSearchTab(user: user, guardMode: true),
      ),
      _TabSpec(
        icon: Icons.history,
        label: 'Logs',
        page: GateLogsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
    UserRole.superAdmin => [
      _TabSpec(
        icon: Icons.home_outlined,
        label: 'Home',
        page: SuperAdminHomeTab(user: user),
      ),
      _TabSpec(
        icon: Icons.group_outlined,
        label: 'Users',
        page: SuperAdminUsersTab(user: user),
      ),
      _TabSpec(
        icon: Icons.how_to_reg_outlined,
        label: 'Approvals',
        page: RegistrationsTab(user: user),
      ),
      _TabSpec(
        icon: Icons.receipt_long_outlined,
        label: 'Logs',
        page: const SuperAdminLogsTab(),
      ),
      _TabSpec(
        icon: Icons.person_outline,
        label: 'Profile',
        page: ProfileTab(user: user),
      ),
    ],
  };
}
