import 'package:material_ui/material_ui.dart';

import 'data/mock_store.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';
import 'screens/splash_screen.dart';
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

/// Plays the opening animation on every fresh start, then shows the login or the
/// signed-in home. "Replay intro" on the login screen plays it again.
class _Launcher extends StatefulWidget {
  const _Launcher();

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    appStore.loadPublicHostels();
  }

  void _replayIntro() => setState(() => _splashDone = false);

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) {
      return SplashScreen(onFinished: () => setState(() => _splashDone = true));
    }
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final user = appStore.currentUser;
        if (user == null) return LoginScreen(onReplayIntro: _replayIntro);
        return RoleShell(key: ValueKey(user.id), user: user);
      },
    );
  }
}
