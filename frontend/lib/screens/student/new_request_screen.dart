import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';

/// Request form for permission, late entry, leave or outing.
/// Rules shown here are enforced again by the store: a written note of at least
/// 8 characters, a future start date, an arrival time for late entries, and the
/// monthly late-entry limit.
class NewRequestScreen extends StatefulWidget {
  const NewRequestScreen({
    super.key,
    required this.user,
    this.initialType = RequestType.permission,
  });

  final AppUser user;
  final RequestType initialType;

  @override
  State<NewRequestScreen> createState() => _NewRequestScreenState();
}

class _NewRequestScreenState extends State<NewRequestScreen> {
  final _reason = TextEditingController();
  late RequestType _type = widget.initialType;
  late DateTime _from = _dayOf(DateTime.now());
  late DateTime _to = _from;
  TimeOfDay? _arrival;
  bool _submitting = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _isLate => _type == RequestType.lateEntry;

  DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: _dayOf(DateTime.now()),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = _dayOf(picked);
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = _dayOf(picked);
      }
    });
  }

  Future<void> _pickArrival() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrival ?? const TimeOfDay(hour: 22, minute: 0),
    );
    if (picked == null || !mounted) return;
    setState(() => _arrival = picked);
  }

  String _formatArrival(TimeOfDay t) {
    final hour12 = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    return '$hour12:$minute ${t.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final arrival = _arrival;
    setState(() => _submitting = true);
    final result = await appStore.submitRequestAsync(
      student: widget.user,
      type: _type,
      from: _from,
      to: _isLate ? _from : _to,
      reason: _reason.text,
      arrivalTime: _isLate && arrival != null ? _formatArrival(arrival) : '',
      arrivalHour: _isLate ? arrival?.hour : null,
      arrivalMinute: _isLate ? arrival?.minute : null,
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

  String get _routing {
    if (_isLate) {
      return 'Goes to Faculty / Student Affairs. On approval, the hostel main office and your warden are alerted.';
    }
    final coordinator = appStore.coordinatorOf(widget.user.hostel);
    if (coordinator == null) return 'Goes to your hostel coordinator.';
    final club = coordinator.clubName.isEmpty
        ? 'Student Coordinator'
        : coordinator.clubName;
    return 'Goes to ${coordinator.name} ($club).';
  }

  @override
  Widget build(BuildContext context) {
    final me = appStore.users.firstWhere(
      (u) => u.id == widget.user.id,
      orElse: () => widget.user,
    );
    final limit = appStore.settings.lateEntryMonthlyLimit;
    final used = appStore.lateEntriesUsedThisMonth(me);
    final arrival = _arrival;

    return AppPage(
      title: 'New request',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final type in RequestType.values)
              AppChoiceChip(
                label: type.label,
                selected: type == _type,
                onTap: () => setState(() => _type = type),
              ),
          ],
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Text(
            _routing,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: AppColors.inkMuted,
            ),
          ),
        ),
        if (_isLate) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Late entries used this month',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '$used of $limit',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        _PickerTile(
          icon: Icons.calendar_today_outlined,
          label: _isLate ? 'Date' : 'From',
          value: formatDate(_from),
          onTap: () => _pickDate(isFrom: true),
        ),
        if (!_isLate) ...[
          const SizedBox(height: 12),
          _PickerTile(
            icon: Icons.event_outlined,
            label: 'To',
            value: formatDate(_to),
            onTap: () => _pickDate(isFrom: false),
          ),
        ],
        if (_isLate) ...[
          const SizedBox(height: 12),
          _PickerTile(
            icon: Icons.schedule,
            label: 'Expected arrival time',
            value: arrival == null ? 'Choose time' : _formatArrival(arrival),
            onTap: _pickArrival,
          ),
        ],
        const SizedBox(height: 18),
        LabeledField(
          label: 'Reason or purpose (required)',
          controller: _reason,
          hint: 'Explain why you need this, e.g. family function at home',
          maxLines: 4,
        ),
        const SizedBox(height: 8),
        const Text(
          'Write at least 8 characters. Your approver reads this note.',
          style: TextStyle(fontSize: 12, color: AppColors.inkMuted),
        ),
        const SizedBox(height: 22),
        PrimaryButton(
          label: _submitting ? 'Submitting...' : 'Submit request',
          icon: Icons.check,
          onPressed: _submitting ? null : _submit,
        ),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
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
                    value,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}
