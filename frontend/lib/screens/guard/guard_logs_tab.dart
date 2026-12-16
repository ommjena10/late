import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';

enum _LogFilter { all, entries, exits, blocked }

/// Every gate scan for the guard's hostel, with guard name, date and time,
/// searchable by student name, registration number or room. Fits one screen.
class GateLogsTab extends StatefulWidget {
  const GateLogsTab({super.key, required this.user});

  final AppUser user;

  @override
  State<GateLogsTab> createState() => _GateLogsTabState();
}

class _GateLogsTabState extends State<GateLogsTab> {
  final _search = TextEditingController();
  String _query = '';
  _LogFilter _filter = _LogFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _label(_LogFilter f) => switch (f) {
    _LogFilter.all => 'All',
    _LogFilter.entries => 'Entries',
    _LogFilter.exits => 'Exits',
    _LogFilter.blocked => 'Blocked',
  };

  bool _matchesFilter(GateScan s) => switch (_filter) {
    _LogFilter.all => true,
    _LogFilter.entries => s.entering && s.allowed,
    _LogFilter.exits => !s.entering && s.allowed,
    _LogFilter.blocked => !s.allowed,
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final q = _query.trim().toLowerCase();
        final items = appStore.scansFor(widget.user.hostel).where((s) {
          if (!_matchesFilter(s)) return false;
          if (q.isEmpty) return true;
          final st = s.student;
          return st.name.toLowerCase().contains(q) ||
              st.code.toLowerCase().contains(q) ||
              st.room.toLowerCase().contains(q);
        }).toList();

        return FitPage(
          children: [
            const Text(
              'Gate logs',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              '${items.length} scan${items.length == 1 ? '' : 's'} shown',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 12),
            AppTextField(
              controller: _search,
              hint: 'Name, registration number or room',
              icon: Icons.search,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 10),
            FilterRow<_LogFilter>(
              options: _LogFilter.values,
              selected: _filter,
              labelOf: _label,
              onChanged: (v) => setState(() => _filter = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: PagedList<GateScan>(
                items: items,
                rowHeight: 102,
                heightOf: (scan) =>
                    (!scan.allowed && scan.reason != null) ? 130 : 102,
                gap: 8,
                emptyIcon: Icons.history,
                emptyMessage: 'No gate scans match.',
                itemBuilder: (context, scan) => _LogTile(scan: scan),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.scan});

  final GateScan scan;

  @override
  Widget build(BuildContext context) {
    final st = scan.student;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  st.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              StatusPill(
                label: scan.allowed
                    ? (scan.entering ? 'Entry' : 'Exit')
                    : 'Blocked',
                background: scan.allowed
                    ? (scan.entering
                          ? AppColors.successSoft
                          : AppColors.accentSoft)
                    : AppColors.dangerSoft,
                foreground: scan.allowed
                    ? (scan.entering ? AppColors.success : AppColors.accent)
                    : AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${st.code} · Room ${st.room.isEmpty ? '-' : st.room}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 4),
          Text(
            '${formatDate(scan.at)} · ${formatTime(scan.at)} · guard ${scan.guard}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          if (!scan.allowed && scan.reason != null) ...[
            const SizedBox(height: 4),
            Text(
              scan.reason!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ],
        ],
      ),
    );
  }
}
