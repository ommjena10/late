import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

/// Entry and exit history as a tab.
class StudentHistoryTab extends StatelessWidget {
  const StudentHistoryTab({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return FitPage(
      children: [
        const Text(
          'Entry & exit history',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),
        Expanded(child: StudentHistoryBody(user: user)),
      ],
    );
  }
}

enum _HistoryFilter { all, entries, exits, blocked }

/// Summary and filtered list of one student's gate scans. Used in the tab and on its own
/// page. Wrap it in Expanded: its list takes the height that is left.
class StudentHistoryBody extends StatefulWidget {
  const StudentHistoryBody({super.key, required this.user});

  final AppUser user;

  @override
  State<StudentHistoryBody> createState() => _StudentHistoryBodyState();
}

class _StudentHistoryBodyState extends State<StudentHistoryBody> {
  _HistoryFilter _filter = _HistoryFilter.all;

  bool _matches(GateScan s) => switch (_filter) {
    _HistoryFilter.all => true,
    _HistoryFilter.entries => s.entering && s.allowed,
    _HistoryFilter.exits => !s.entering && s.allowed,
    _HistoryFilter.blocked => !s.allowed,
  };

  String _label(_HistoryFilter f) => switch (f) {
    _HistoryFilter.all => 'All',
    _HistoryFilter.entries => 'Entries',
    _HistoryFilter.exits => 'Exits',
    _HistoryFilter.blocked => 'Blocked',
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final all = appStore.scans
            .where(
              (s) =>
                  s.student.id == widget.user.id ||
                  s.student.code == widget.user.code,
            )
            .toList();
        final cutoff = DateTime.now().subtract(const Duration(days: 30));
        final recent = all.where((s) => s.at.isAfter(cutoff)).toList();
        final entries = recent.where((s) => s.entering && s.allowed).length;
        final exits = recent.where((s) => !s.entering && s.allowed).length;
        final blocked = recent.where((s) => !s.allowed).length;
        final items = all.where(_matches).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '$entries',
                    label: 'Entries (30 days)',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(value: '$exits', label: 'Exits (30 days)'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '$blocked',
                    label: 'Blocked',
                    background: AppColors.dangerSoft,
                    foreground: AppColors.danger,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilterRow<_HistoryFilter>(
              options: _HistoryFilter.values,
              selected: _filter,
              labelOf: _label,
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<GateScan>(
                items: items,
                rowHeight: 76,
                heightOf: (scan) =>
                    (!scan.allowed && scan.reason != null) ? 96 : 76,
                emptyIcon: Icons.history,
                emptyMessage: 'No entries or exits here yet.',
                itemBuilder: (context, scan) => _HistoryTile(scan: scan),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.scan});

  final GateScan scan;

  @override
  Widget build(BuildContext context) {
    final blocked = !scan.allowed;
    final background = blocked
        ? AppColors.dangerSoft
        : (scan.entering ? AppColors.successSoft : AppColors.accentSoft);
    final foreground = blocked
        ? AppColors.danger
        : (scan.entering ? AppColors.success : AppColors.accent);
    final title = blocked
        ? 'Blocked ${scan.entering ? 'entry' : 'exit'}'
        : (scan.entering ? 'Entered hostel' : 'Left hostel');
    final icon = blocked
        ? Icons.block
        : (scan.entering ? Icons.login : Icons.logout);

    return AppCard(
      child: Row(
        children: [
          IconThumb(
            icon: icon,
            background: background,
            iconColor: foreground,
            size: 44,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatDate(scan.at)} · ${formatTime(scan.at)} · ${scan.guard}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.inkMuted,
                  ),
                ),
                if (blocked && scan.reason != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    scan.reason!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
