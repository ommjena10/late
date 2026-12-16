import 'package:material_ui/material_ui.dart';

import 'data/mock_store.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const HostelApp());
}

class HostelApp extends StatelessWidget {
  const HostelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hostel',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const _Launcher(),
    );
  }
}

/// Shows the login screen until someone signs in, then that role's home.
/// The opening plays on the first start only; after signing out, the login appears at once.
class _Launcher extends StatefulWidget {
  const _Launcher();

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  bool _introSeen = false;

  @override
  void initState() {
    super.initState();
    appStore.loadPublicHostels();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final user = appStore.currentUser;
        // Cross-fades between the login screen and the signed-in home.
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: user == null
              ? LoginScreen(
                  key: const ValueKey('login'),
                  playIntro: !_introSeen,
                  onIntroFinished: () => _introSeen = true,
                )
              : RoleShell(key: ValueKey(user.id), user: user),
        );
      },
    );
  }
}
