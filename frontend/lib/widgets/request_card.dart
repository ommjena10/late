import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'common.dart';

/// List row for a request: thumbnail, type and dates, status badge, and (unless
/// [compact]) the reason and an optional footer with actions.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.request,
    this.showStudent = false,
    this.footer,
    this.compact = false,
  });

  final LeaveRequest request;
  final bool showStudent;
  final Widget? footer;

  /// Dashboards use compact rows: type, dates and status only, so every row is the same height.
  final bool compact;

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
      padding: EdgeInsets.all(compact ? 14 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconThumb(icon: request.type.icon, background: _tint, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.type.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      showStudent ? '${request.student.name} · $dates' : dates,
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
              StatusBadge(status: request.status),
            ],
          ),
          if (!compact && request.reason.isNotEmpty) ...[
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
          ],
          if (!compact && footer != null) ...[
            const SizedBox(height: 10),
            footer!,
          ],
        ],
      ),
    );
  }
}
