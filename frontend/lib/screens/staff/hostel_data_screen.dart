import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';
import '../../widgets/request_card.dart';

/// Read-only view of one hostel's data, for an approved request that is still active.
class HostelDataScreen extends StatefulWidget {
  const HostelDataScreen({super.key, required this.request});

  final DataRequest request;

  @override
  State<HostelDataScreen> createState() => _HostelDataScreenState();
}

class _HostelDataScreenState extends State<HostelDataScreen> {
  CrossHostelDataBundle? _bundle;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await appStore.fetchCrossHostelDataAsync(widget.request);
    if (!mounted) return;
    setState(() {
      _bundle = data;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final hostelName = request.targetHostel;
        final allowed =
            appStore.hasDataAccess(request.requester, hostelName) ||
            _bundle != null;
        final expires = request.expiresAt;

        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back_ios_new,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        hostelName,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Row(
                    children: [
                      IconThumb(
                        icon: request.scope.icon,
                        background: AppColors.lavender,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              request.scope.label,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              expires == null
                                  ? 'Read only'
                                  : 'Read only · access until ${formatDate(expires)}, ${formatTime(expires)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (!allowed)
                  const EmptyState(
                    icon: Icons.lock_outline,
                    message: 'Access has ended. Ask the warden again if you still need it.',
                  )
                else
                  ..._content(hostelName),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _content(String hostelName) {
    final request = widget.request;
    final bundle = _bundle;
    return switch (request.scope) {
      DataScope.roster => [
        for (final student
            in (bundle?.roster ?? appStore.studentsOf(hostelName))) ...[
          _RosterTile(student: student),
          const SizedBox(height: 10),
        ],
      ],
      DataScope.gateLogs => [
        for (final scan
            in (bundle?.gateLogs ?? appStore.scansFor(hostelName)).take(
              30,
            )) ...[ScanTile(scan: scan), const SizedBox(height: 10)],
      ],
      DataScope.leaves => [
        for (final r
            in (bundle?.leaves ??
                appStore.requests.where(
                  (r) => r.student.hostel == hostelName,
                ))) ...[
          RequestCard(request: r, showStudent: true),
          const SizedBox(height: 10),
        ],
      ],
    };
  }
}

class _RosterTile extends StatelessWidget {
  const _RosterTile({required this.student});

  final AppUser student;

  @override
  Widget build(BuildContext context) {
    final inside = !appStore.isOutside(student);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.surfaceMuted,
            child: Text(
              student.initials,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  student.code,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: inside ? AppColors.successSoft : AppColors.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              inside ? 'Inside' : 'Outside',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: inside ? AppColors.success : AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
