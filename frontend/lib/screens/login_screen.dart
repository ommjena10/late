import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';
import '../widgets/entrance.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.onReplayIntro});

  /// Plays the opening animation again, so it can be seen without restarting the app.
  final VoidCallback? onReplayIntro;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  UserRole _role = UserRole.student;

  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signIn() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final result = await appStore.signInAsync(
      identifier: _idController.text,
      password: _passwordController.text,
      fallbackRole: _role,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      _showMessage(result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.backdrop),
        child: SafeArea(
          child: FadeSlideIn(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              children: [
                Row(
                  children: [
                    const SizedBox(width: 44),
                    const Expanded(
                      child: Text(
                        'Log in',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                    CircleIconButton(
                      icon: Icons.help_outline,
                      onTap: () => _showMessage('Ask the hostel office for access'),
                    ),
                  ],
                ),
                const SizedBox(height: 36),
                const Text(
                  'Welcome back',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w500, height: 1.1),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Log in to manage your hostel stay',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 36),
                AppTextField(
                  controller: _idController,
                  hint: 'Roll no / staff ID',
                  icon: Icons.person_outline,
                  fill: AppColors.surface,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _passwordController,
                  hint: 'Password',
                  icon: Icons.lock_outline,
                  obscure: _obscure,
                  fill: AppColors.surface,
                  suffix: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                      color: AppColors.inkMuted,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: GestureDetector(
                    onTap: () => _showMessage('The hostel office resets passwords'),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Forgot password?',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Sign in as',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.inkMuted),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final role in UserRole.values)
                      AppChoiceChip(
                        label: role.shortLabel,
                        selected: role == _role,
                        onTap: () => setState(() => _role = role),
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                PrimaryButton(
                  label: _submitting ? 'Signing in...' : 'Log In',
                  icon: Icons.arrow_forward,
                  onPressed: _submitting ? null : _signIn,
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Create account',
                  icon: Icons.person_add_outlined,
                  onPressed: () => openPage(context, const RegisterScreen()),
                ),
                const SizedBox(height: 14),
                if (widget.onReplayIntro != null)
                  Center(
                    child: TextButton.icon(
                      onPressed: widget.onReplayIntro,
                      icon: const Icon(Icons.play_circle_outline, color: AppColors.primary),
                      label: const Text(
                        'Replay intro',
                        style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Enter credentials or pick a role to sign in via the Spring Boot API.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.inkMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
