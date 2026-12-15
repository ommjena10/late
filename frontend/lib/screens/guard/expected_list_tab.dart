import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Today's approved late entries for the guard's hostel, searchable by name, registration number or room.
class ExpectedListTab extends StatefulWidget {
  const ExpectedListTab({super.key, required this.user});

  final AppUser user;

  @override
  State<ExpectedListTab> createState() => _ExpectedListTabState();
}

class _ExpectedListTabState extends State<ExpectedListTab> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final expected = appStore.expectedLateEntriesToday(widget.user.hostel);
        final arrived = expected.where((r) => appStore.hasArrivedToday(r.student)).length;
        final q = _query.trim().toLowerCase();
        final items = expected.where((r) {
          if (q.isEmpty) return true;
          final s = r.student;
          return s.name.toLowerCase().contains(q) ||
              s.code.toLowerCase().contains(q) ||
              s.room.toLowerCase().contains(q);
        }).toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Expected today',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '${expected.length} approved late entr${expected.length == 1 ? 'y' : 'ies'} · $arrived arrived',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 16),
              AppTextField(
                controller: _search,
                hint: 'Name, registration number or room',
                icon: Icons.search,
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 14),
              LoadMoreList<LeaveRequest>(
                items: items,
                pageSize: 25,
                emptyIcon: Icons.event_available_outlined,
                emptyMessage: 'No approved late entries for today match.',
                itemBuilder: (context, request) => _ExpectedTile(request: request),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ExpectedTile extends StatelessWidget {
  const _ExpectedTile({required this.request});

  final LeaveRequest request;

  @override
  Widget build(BuildContext context) {
    final student = request.student;
    final arrived = appStore.hasArrivedToday(student);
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
                Text(student.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  '${student.code} · Room ${student.room.isEmpty ? '-' : student.room}',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  'Expected back at ${request.arrivalTime}',
                  style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                ),
              ],
            ),
          ),
          StatusPill(
            label: arrived ? 'Arrived' : 'Expected',
            background: arrived ? AppColors.successSoft : AppColors.accentSoft,
            foreground: arrived ? AppColors.success : AppColors.accent,
          ),
        ],
      ),
    );
  }
}
