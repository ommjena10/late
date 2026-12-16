import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/fit_page.dart';
import 'student_search_view.dart';

/// Student search as a bottom-bar tab. Wardens search their hostel; guards also record entry and exit by hand.
class StudentSearchTab extends StatelessWidget {
  const StudentSearchTab({
    super.key,
    required this.user,
    this.hostel,
    this.guardMode = false,
  });

  final AppUser user;
  final String? hostel;
  final bool guardMode;

  @override
  Widget build(BuildContext context) {
    return FitPage(
      children: [
        const Text(
          'Students',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          hostel ?? user.hostel,
          style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: StudentSearchView(
            user: user,
            hostel: hostel ?? user.hostel,
            guardMode: guardMode,
          ),
        ),
      ],
    );
  }
}
