import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';
import '../widgets/paged_list.dart';

/// In-app notifications for the signed-in user: approvals, alerts and updates.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final items = appStore.noticesFor(user);
        return AppPage(
          title: 'Notifications',
          fill: true,
          actions: [
            TextButton(
              onPressed: () => appStore.markAllReadAsync(user),
              child: const Text('Mark all read'),
            ),
          ],
          children: [
            Text(
              '${appStore.unreadCountFor(user)} unread',
              style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: PagedList<AppNotice>(
                items: items,
                rowHeight: 116,
                emptyIcon: Icons.notifications_none,
                emptyMessage: 'No notifications yet.',
                itemBuilder: (context, notice) => _NoticeTile(notice: notice),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice});

  final AppNotice notice;

  @override
  Widget build(BuildContext context) {
    final label = switch (notice.kind) {
      NoticeKind.approval => 'Approved',
      NoticeKind.rejection => 'Rejected',
      NoticeKind.alert => 'Alert',
      NoticeKind.info => 'Info',
    };
    final background = switch (notice.kind) {
      NoticeKind.approval => AppColors.successSoft,
      NoticeKind.rejection => AppColors.dangerSoft,
      NoticeKind.alert => AppColors.accentSoft,
      NoticeKind.info => AppColors.surfaceMuted,
    };
    final foreground = switch (notice.kind) {
      NoticeKind.approval => AppColors.success,
      NoticeKind.rejection => AppColors.danger,
      NoticeKind.alert => AppColors.accent,
      NoticeKind.info => AppColors.primary,
    };

    return GestureDetector(
      onTap: () => appStore.markReadAsync(notice),
      child: AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                color: notice.read ? Colors.transparent : AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notice.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      StatusPill(
                        label: label,
                        background: background,
                        foreground: foreground,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notice.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${formatDate(notice.at)} · ${formatTime(notice.at)}',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.inkMuted,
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
