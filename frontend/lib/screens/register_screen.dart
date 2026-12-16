import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';

/// Sign-up for students and Student Coordinators, in two short steps so each fits one
/// screen: 1) who you are, 2) your hostel and password. Every account waits for approval
/// by a Super Admin or Faculty before it can sign in.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _code = TextEditingController();
  final _contact = TextEditingController();
  final _room = TextEditingController();
  final _branch = TextEditingController();
  final _yearSem = TextEditingController();
  final _club = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  UserRole _role = UserRole.student;
  String _hostel = kHostel.name;
  int _step = 0;
  bool _submitted = false;
  bool _submitting = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    appStore.loadPublicHostels();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _code,
      _contact,
      _room,
      _branch,
      _yearSem,
      _club,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isStudent => _role == UserRole.student;

  void _next() {
    if (_name.text.trim().isEmpty ||
        _code.text.trim().isEmpty ||
        _contact.text.trim().isEmpty) {
      showAppMessage(context, 'Please fill in your name, ID and contact');
      return;
    }
    setState(() => _step = 1);
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_password.text.length < 6) {
      showAppMessage(context, 'Password must be at least 6 characters');
      return;
    }
    if (_password.text != _confirm.text) {
      showAppMessage(context, 'The passwords do not match');
      return;
    }
    setState(() => _submitting = true);
    final result = await appStore.submitRegistrationAsync(
      role: _role,
      name: _name.text,
      code: _code.text,
      hostel: _hostel,
      room: _room.text,
      branch: _branch.text,
      yearSem: _yearSem.text,
      contact: _contact.text,
      clubName: _club.text,
      password: _password.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      showAppMessage(context, result.message);
      return;
    }
    setState(() {
      _submitted = true;
      _message = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        return AppPage(
          title: 'Create account',
          children: _submitted ? _successView(context) : _stepView(),
        );
      },
    );
  }

  List<Widget> _successView(BuildContext context) => [
    AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.hourglass_top, size: 36, color: AppColors.accent),
          const SizedBox(height: 14),
          const Text(
            'Waiting for approval',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            _message,
            style: const TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.inkMuted,
            ),
          ),
          const SizedBox(height: 16),
          SecondaryButton(
            label: 'Back to log in',
            icon: Icons.arrow_back,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _stepView() => [
    Text(
      _step == 0
          ? 'Step 1 of 2 · About you'
          : 'Step 2 of 2 · Hostel and password',
      style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
    ),
    const SizedBox(height: 12),
    if (_step == 0) ..._aboutYou() else ..._hostelAndPassword(),
  ];

  /// Step 1: the role, name, ID and contact.
  List<Widget> _aboutYou() => [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        AppChoiceChip(
          label: 'Student',
          selected: _role == UserRole.student,
          onTap: () => setState(() => _role = UserRole.student),
        ),
        AppChoiceChip(
          label: 'Student Coordinator',
          selected: _role == UserRole.coordinator,
          onTap: () => setState(() => _role = UserRole.coordinator),
        ),
      ],
    ),
    const SizedBox(height: 16),
    LabeledField(
      label: 'Full name',
      controller: _name,
      hint: 'As in your ID card',
      icon: Icons.person_outline,
    ),
    const SizedBox(height: 12),
    LabeledField(
      label: _isStudent ? 'Registration number' : 'Staff ID',
      controller: _code,
      hint: _isStudent ? 'e.g. 24CS101' : 'e.g. SC-2026-04',
      icon: Icons.badge_outlined,
    ),
    const SizedBox(height: 12),
    LabeledField(
      label: 'Email or phone number',
      controller: _contact,
      hint: 'name@college.edu or 9876543210',
      icon: Icons.alternate_email,
      keyboardType: TextInputType.emailAddress,
    ),
    const SizedBox(height: 18),
    PrimaryButton(label: 'Next', icon: Icons.arrow_forward, onPressed: _next),
  ];

  /// Step 2: the hostel, the room or club, and the password.
  List<Widget> _hostelAndPassword() => [
    const Text(
      'Hostel',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.inkMuted,
      ),
    ),
    const SizedBox(height: 8),
    FilterRow<String>(
      options: [for (final h in appStore.hostels) h.name],
      selected: _hostel,
      labelOf: (v) => v,
      onChanged: (v) => setState(() => _hostel = v),
    ),
    const SizedBox(height: 12),
    if (_isStudent) ...[
      Row(
        children: [
          Expanded(
            child: LabeledField(
              label: 'Room number',
              controller: _room,
              hint: 'e.g. 204',
              icon: Icons.meeting_room_outlined,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LabeledField(
              label: 'Year / sem',
              controller: _yearSem,
              hint: 'e.g. 2 / 4',
              icon: Icons.timeline,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      LabeledField(
        label: 'Branch / department',
        controller: _branch,
        hint: 'e.g. CSE',
        icon: Icons.school_outlined,
      ),
    ] else
      LabeledField(
        label: 'Club or organization name',
        controller: _club,
        hint: 'e.g. Robotics Club',
        icon: Icons.groups_outlined,
      ),
    const SizedBox(height: 12),
    Row(
      children: [
        Expanded(
          child: LabeledField(
            label: 'Password',
            controller: _password,
            hint: 'At least 6',
            icon: Icons.lock_outline,
            obscure: true,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: LabeledField(
            label: 'Confirm',
            controller: _confirm,
            hint: 'Type it again',
            icon: Icons.lock_outline,
            obscure: true,
          ),
        ),
      ],
    ),
    const SizedBox(height: 18),
    Row(
      children: [
        Expanded(
          child: SecondaryButton(
            label: 'Back',
            icon: Icons.arrow_back,
            onPressed: () => setState(() => _step = 0),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: PrimaryButton(
            label: _submitting ? 'Submitting...' : 'Submit',
            icon: Icons.check,
            onPressed: _submitting ? null : _submit,
          ),
        ),
      ],
    ),
    const SizedBox(height: 10),
    const Text(
      'A Super Admin or Faculty member approves every new account before it can sign in.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, height: 1.4, color: AppColors.inkMuted),
    ),
  ];
}
