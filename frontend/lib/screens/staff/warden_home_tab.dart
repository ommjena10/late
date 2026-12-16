import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../../widgets/paged_list.dart';
import '../../widgets/request_card.dart';
import '../common/student_search_view.dart';
import '../notifications_screen.dart';

enum _WardenList { data, permissions, activity }

/// Warden dashboard for the hostels this warden manages today: their own, plus any
/// hostel they are covering while its warden is absent. One screen: the numbers and
/// buttons on top, and one list at a time underneath.
class WardenHomeTab extends StatefulWidget {
  const WardenHomeTab({super.key, required this.user});

  final AppUser user;

  @override
  State<WardenHomeTab> createState() => _WardenHomeTabState();
}

class _WardenHomeTabState extends State<WardenHomeTab> {
  int _selected = 0;
  _WardenList _list = _WardenList.data;

  void _openAbsenceSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AbsenceSheet(user: widget.user),
    );
  }

  Future<void> _decide(DataRequest request, RequestStatus status) async {
    final result = await appStore.decideDataRequestAsync(
      request,
      status,
      widget.user,
    );
    if (!mounted) return;
    showAppMessage(context, result.message);
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final managed = appStore.managedHostels(user);
        final index = managed.isEmpty
            ? 0
            : (_selected >= managed.length ? managed.length - 1 : _selected);
        final hostelName = managed.isEmpty ? user.hostel : managed[index];
        final canAct = managed.contains(hostelName);
        final absence = appStore.activeAbsenceOf(user);
        final incoming = appStore.dataRequests
            .where(
              (r) =>
                  r.targetHostel == hostelName &&
                  r.status == RequestStatus.pending,
            )
            .toList();
        final pendingRequests = appStore.pendingForHostel(hostelName);
        final scans = appStore.scansFor(hostelName);

        final Widget list = switch (_list) {
          _WardenList.data => PagedList<DataRequest>(
            items: incoming,
            heightOf: (_) => canAct ? 196 : 146,
            emptyIcon: Icons.mark_email_read_outlined,
            emptyMessage: 'No pending data requests for this hostel.',
            itemBuilder: (context, r) => _IncomingRequestCard(
              request: r,
              canAct: canAct,
              onApprove: () => _decide(r, RequestStatus.approved),
              onReject: () => _decide(r, RequestStatus.rejected),
            ),
          ),
          _WardenList.permissions => PagedList<LeaveRequest>(
            items: pendingRequests,
            rowHeight: 76,
            emptyIcon: Icons.task_alt,
            emptyMessage:
                'No requests are waiting. Coordinators decide permissions; '
                'Faculty decides late entries.',
            itemBuilder: (context, request) =>
                RequestCard(request: request, showStudent: true, compact: true),
          ),
          _WardenList.activity => PagedList<GateScan>(
            items: scans,
            rowHeight: 78,
            emptyIcon: Icons.history,
            emptyMessage: 'No gate activity yet for this hostel.',
            itemBuilder: (context, scan) => ScanTile(scan: scan),
          ),
        };

        return FitPage(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    user.initials,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        greeting(),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.inkMuted,
                        ),
                      ),
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        hostelName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                NotificationBell(
                  count: appStore.unreadCountFor(user),
                  onTap: () =>
                      openPage(context, NotificationsScreen(user: user)),
                ),
              ],
            ),
            if (absence != null) ...[
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.accentSoft,
                padding: const EdgeInsets.all(12),
                child: Text(
                  'You are absent until ${formatDate(absence.to)}. '
                  '${absence.cover.name} is covering ${absence.hostel}.',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ],
            if (managed.length > 1) ...[
              const SizedBox(height: 12),
              FilterRow<String>(
                options: managed,
                selected: hostelName,
                labelOf: (v) => v,
                onChanged: (v) =>
                    setState(() => _selected = managed.indexOf(v)),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    value: '${appStore.insideCountFor(hostelName)}',
                    label: 'Inside',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${appStore.outsideCountFor(hostelName)}',
                    label: 'Outside',
                    background: AppColors.primary,
                    foreground: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatCard(
                    value: '${pendingRequests.length}',
                    label: 'Pending',
                    background: AppColors.accentSoft,
                    foreground: AppColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Students',
                    icon: Icons.people_outline,
                    onPressed: () => openPage(
                      context,
                      AppPage(
                        title: 'Students',
                        fill: true,
                        children: [
                          Expanded(
                            child: StudentSearchView(
                              user: user,
                              hostel: hostelName,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (absence == null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: SecondaryButton(
                      label: 'Mark absent',
                      icon: Icons.event_outlined,
                      onPressed: _openAbsenceSheet,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            SegmentPicker<_WardenList>(
              options: [
                SegmentOption(_WardenList.data, 'Data'),
                SegmentOption(_WardenList.permissions, 'Permissions'),
                const SegmentOption(_WardenList.activity, 'Activity'),
              ],
              selected: _list,
              onChanged: (v) => setState(() => _list = v),
            ),
            const SizedBox(height: 12),
            Expanded(child: list),
          ],
        );
      },
    );
  }
}

/// A data request for this hostel, with approve and reject when the warden can decide it.
class _IncomingRequestCard extends StatelessWidget {
  const _IncomingRequestCard({
    required this.request,
    required this.canAct,
    required this.onApprove,
    required this.onReject,
  });

  final DataRequest request;
  final bool canAct;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconThumb(
                icon: request.scope.icon,
                background: AppColors.lavender,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.scope.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${request.requester.name} · ${request.requester.hostel} · '
                      '${request.days} day${request.days == 1 ? '' : 's'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
          const SizedBox(height: 10),
          Text(
            request.reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.inkMuted,
            ),
          ),
          if (canAct) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Reject',
                    onPressed: onReject,
                    danger: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Approve',
                    icon: Icons.check,
                    onPressed: onApprove,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Lets a warden pick the dates and a cover warden. Covers are ranked by the
/// store's rules: nearest block first, then the least busy hostel.
class _AbsenceSheet extends StatefulWidget {
  const _AbsenceSheet({required this.user});

  final AppUser user;

  @override
  State<_AbsenceSheet> createState() => _AbsenceSheetState();
}

class _AbsenceSheetState extends State<_AbsenceSheet> {
  late DateTime _from = _dayOf(DateTime.now());
  late DateTime _to = _from.add(const Duration(days: 2));
  String? _coverId;
  List<AppUser>? _remoteCovers;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadCovers();
  }

  Future<void> _loadCovers() async {
    final list = await appStore.fetchCoverSuggestionsAsync(
      widget.user,
      _from,
      _to,
    );
    if (mounted) {
      setState(() => _remoteCovers = list);
    }
  }

  DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Number of blocks between the absent warden's hostel and [hostelName].
  /// Block letters are read from "Block A", "Block B", ...
  int _blockDistance(int homeLetter, String hostelName) {
    final block = appStore.hostelNamed(hostelName).block;
    final letter = block.isNotEmpty ? block.codeUnitAt(block.length - 1) : 65;
    return (letter - homeLetter).abs();
  }

  Future<void> _pick({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: _dayOf(DateTime.now()),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = _dayOf(picked);
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = _dayOf(picked);
      }
      _coverId = null;
    });
    await _loadCovers();
  }

  Future<void> _confirm(AppUser cover) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final result = await appStore.markAbsentAsync(
      warden: widget.user,
      from: _from,
      to: _to,
      cover: cover,
      actor: widget.user,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      showAppMessage(context, result.message);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(result.message)));
  }

  @override
  Widget build(BuildContext context) {
    final covers =
        _remoteCovers ?? appStore.suggestCovers(widget.user, _from, _to);
    final selected = covers.isEmpty
        ? null
        : covers.firstWhere(
            (c) => c.id == _coverId,
            orElse: () => covers.first,
          );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          16,
          24,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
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
              const Text(
                'Mark yourself absent',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _DateBox(
                      label: 'From',
                      date: _from,
                      onTap: () => _pick(isFrom: true),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _DateBox(
                      label: 'To',
                      date: _to,
                      onTap: () => _pick(isFrom: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              const Text(
                'Choose a cover warden',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'Nearest block first, then the least busy hostel.',
                style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 12),
              if (covers.isEmpty)
                const EmptyState(
                  icon: Icons.event_busy_outlined,
                  message: 'No warden is free for these dates.',
                )
              else
                for (final cover in covers) ...[
                  _CoverTile(
                    cover: cover,
                    distance: _blockDistance(_homeLetter(), cover.hostel),
                    pending: appStore.pendingRequestsFor(cover.hostel),
                    selected: selected?.id == cover.id,
                    onTap: () => setState(() => _coverId = cover.id),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'Confirm absence',
                icon: Icons.check,
                onPressed: selected == null ? null : () => _confirm(selected),
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _homeLetter() {
    final homeBlock = appStore.hostelNamed(widget.user.hostel).block;
    return homeBlock.isNotEmpty
        ? homeBlock.codeUnitAt(homeBlock.length - 1)
        : 65;
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDate(date),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverTile extends StatelessWidget {
  const _CoverTile({
    required this.cover,
    required this.distance,
    required this.pending,
    required this.selected,
    required this.onTap,
  });

  final AppUser cover;
  final int distance;
  final int pending;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final where = distance == 0
        ? 'Same block'
        : '$distance block${distance == 1 ? '' : 's'} away';
    return PressScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.surfaceMuted,
              child: Text(
                cover.initials,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cover.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cover.hostel} · $where · $pending pending',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.accent : AppColors.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}
