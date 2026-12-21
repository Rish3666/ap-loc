import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

const List<BwSegmentOption<String>> _kTitleOptions = <BwSegmentOption<String>>[
  BwSegmentOption<String>(value: '', label: 'None'),
  BwSegmentOption<String>(value: 'Dr.', label: 'Dr.'),
  BwSegmentOption<String>(value: 'Prof.', label: 'Prof.'),
];

/// Standalone Edit Profile screen pushed from Settings.
class ProfileEditScreen extends StatelessWidget {
  const ProfileEditScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BwSpace.m),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: BwSpace.maxContentWidth,
              ),
              child: ProfileSetupForm(
                heading: 'Your profile',
                subtitle: 'Saved only on this phone.',
                submitLabel: 'Save profile',
                onSaved: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable profile setup form (Onboarding Step 1 and Settings Edit Profile).
///
/// Automatically reads and persists the authenticated email from Supabase Auth
/// so the professor never types their email twice.
class ProfileSetupForm extends ConsumerStatefulWidget {
  const ProfileSetupForm({
    super.key,
    required this.onSaved,
    this.heading = 'Set up your profile',
    this.subtitle = 'Students only see your details when you turn sharing on.',
    this.submitLabel = 'Continue',
  });

  final VoidCallback onSaved;
  final String heading;
  final String subtitle;
  final String submitLabel;

  @override
  ConsumerState<ProfileSetupForm> createState() => _ProfileSetupFormState();
}

class _ProfileSetupFormState extends ConsumerState<ProfileSetupForm> {
  late final TextEditingController _nameController;
  late final TextEditingController _departmentController;
  String _title = '';
  String? _nameError;
  String? _departmentError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(appPrefsProvider);
    _title = prefs.profileTitle;
    _nameController = TextEditingController(text: prefs.profileName);
    _departmentController =
        TextEditingController(text: prefs.profileDepartment);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  String _resolvedEmail() {
    final authEmail =
        ref.read(supabaseClientProvider)?.auth.currentUser?.email?.trim();
    if (authEmail != null && authEmail.isNotEmpty) {
      return authEmail.toLowerCase();
    }
    final prefsEmail = ref.read(appPrefsProvider).profileEmail.trim();
    if (prefsEmail.isNotEmpty) {
      return prefsEmail.toLowerCase();
    }
    return ref.read(preferencesStoreProvider).profileEmail.trim().toLowerCase();
  }

  bool _validate() {
    final name = _nameController.text.trim();
    final dept = _departmentController.text.trim();

    String? nameErr;
    String? deptErr;

    if (name.isEmpty) {
      nameErr = 'Enter your full name.';
    }
    if (dept.isEmpty) {
      deptErr = 'Enter your department.';
    }

    setState(() {
      _nameError = nameErr;
      _departmentError = deptErr;
    });

    return nameErr == null && deptErr == null;
  }

  Future<void> _submit() async {
    if (_saving || !_validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(appPrefsProvider.notifier).saveProfile(
        title: _title,
        fullName: _nameController.text.trim(),
        department: _departmentController.text.trim(),
        email: _resolvedEmail(),
      );
      if (!mounted) return;
      widget.onSaved();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final signedInEmail = _resolvedEmail();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const DoorMark(size: 36, progress: 0),
            const SizedBox(width: BwSpace.s),
            Text(
              KnockBrand.appName,
              style: BwType.wordmark(p.fg, size: 28, spacing: 1.5),
            ),
          ],
        ),
        const SizedBox(height: BwSpace.m),
        Semantics(
          header: true,
          child: Text(widget.heading, style: BwType.greeting(p.fg)),
        ),
        const SizedBox(height: BwSpace.s),
        Text(widget.subtitle, style: BwType.lead(p.fgMuted)),
        const SizedBox(height: BwSpace.l),
        Container(
          padding: const EdgeInsets.all(BwSpace.cardPad),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BwRadius.cardBorder,
            border: Border.all(color: p.border, width: BwBorder.width),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Title (optional)', style: BwType.captionStrong(p.fgMuted)),
              const SizedBox(height: BwSpace.s),
              BwSegmented<String>(
                options: _kTitleOptions,
                selected: _title,
                semanticsLabel: 'Title',
                onChanged: (value) => setState(() => _title = value),
              ),
              const SizedBox(height: BwSpace.m),
              Text('Full name', style: BwType.captionStrong(p.fgMuted)),
              const SizedBox(height: BwSpace.s),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                style: BwType.body(p.fg),
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: InputDecoration(
                  hintText: 'Your full name',
                  errorText: _nameError,
                ),
              ),
              const SizedBox(height: BwSpace.m),
              Text('Department', style: BwType.captionStrong(p.fgMuted)),
              const SizedBox(height: BwSpace.s),
              TextField(
                controller: _departmentController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                style: BwType.body(p.fg),
                onChanged: (_) {
                  if (_departmentError != null) {
                    setState(() => _departmentError = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Your department',
                  errorText: _departmentError,
                ),
              ),
              if (signedInEmail.isNotEmpty) ...[
                const SizedBox(height: BwSpace.m),
                Text('Signed in as', style: BwType.captionStrong(p.fgMuted)),
                const SizedBox(height: BwSpace.xxs),
                Text(signedInEmail, style: BwType.monoMeta(p.fgSecondary)),
              ],
            ],
          ),
        ),
        const SizedBox(height: BwSpace.l),
        BwButton(
          label: _saving ? 'Saving...' : widget.submitLabel,
          onPressed: _saving ? null : _submit,
        ),
      ],
    );
  }
}
