import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// List row for a request: thumbnail, type and dates, status badge, optional reason and actions.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    this.showStudent = false,
    this.footer,
  });

  final LeaveRequest request;
  final bool showStudent;
  final Widget? footer;

  Color get _tint => switch (request.type) {
        RequestType.permission => AppColors.surfaceMuted,
        RequestType.lateEntry => AppColors.accentSoft,
        RequestType.leave => AppColors.successSoft,
        RequestType.outing => const Color(0xFFFFF4E0),
      };

  @override
  Widget build(BuildContext context) {
    final dates = formatRange(request.from, request.to);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconThumb(icon: request.type.icon, background: _tint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.type.label,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      showStudent ? '${request.student.name} · $dates' : dates,
                      style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                    ),
                  ],
                ),
              ),
              StatusBadge(status: request.status),
            ],
          ),
          if (request.reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              request.reason,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
            ),
          ],
          if (footer != null) ...[
            const SizedBox(height: 14),
            footer!,
          ],
        ],
      ),
    );
  }
}
