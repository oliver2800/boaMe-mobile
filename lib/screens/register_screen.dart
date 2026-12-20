import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/id_verification.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'main_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _nationalId = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _loading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _error;
  Map<String, String> _fieldErrors = {};

  XFile? _idDocument;
  IdVerificationResult? _verification;
  bool _verifying = false;

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _email,
      _phone,
      _password,
      _confirm,
      _nationalId,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickId() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 90,
    );
    if (file == null) return;
    setState(() {
      _idDocument = file;
      _verification = null;
      _verifying = true;
    });
    final result = await verifyIdDocument(
      file,
      firstName: _first.text.trim(),
      lastName: _last.text.trim(),
      nationalId: _nationalId.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _verification = result;
      _verifying = false;
    });
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _error = null;
      _fieldErrors = {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }
    setState(() => _loading = true);
    try {
      await AppScope.read(context).register(
        firstName: _first.text.trim(),
        lastName: _last.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        password: _password.text,
        nationalId: _nationalId.text.trim(),
        idDocument: _idDocument,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const MainShell(),
          transitionsBuilder: (_, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _fieldErrors = e.fields;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: BoameTopBar(
        title: 'Create Account',
        onBack: () => Navigator.of(context).maybePop(),
        bottomBorder: true,
      ),
      body: pageWidth(
        context,
        Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: BoameColors.redSoft,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFF5C6C7)),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: BoameColors.redDeep,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormFieldLabel('First Name'),
                        TextFormField(
                          controller: _first,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'First name',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormFieldLabel('Last Name'),
                        TextFormField(
                          controller: _last,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Last name',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Email Address'),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: 'name@example.com',
                  errorText: _fieldErrors['email'],
                ),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Phone Number'),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: '+233 24 000 0000',
                  errorText: _fieldErrors['phone'],
                ),
                validator: (v) => (v == null || v.trim().length < 7)
                    ? 'Enter a valid phone number.'
                    : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Password'),
              TextFormField(
                controller: _password,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  hintText: 'At least 8 characters',
                  errorText: _fieldErrors['password'],
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: BoameColors.muted,
                    ),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.length < 8) {
                    return 'Use at least 8 characters.';
                  }
                  if (!RegExp(r'[A-Za-z]').hasMatch(v) ||
                      !RegExp(r'[0-9]').hasMatch(v)) {
                    return 'Use at least one letter and one number.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Confirm Password'),
              TextFormField(
                controller: _confirm,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  hintText: 'Repeat your password',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: BoameColors.muted,
                    ),
                  ),
                ),
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match.' : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('National ID (Ghana Card)'),
              TextFormField(
                controller: _nationalId,
                decoration: const InputDecoration(hintText: 'GHA-000000000-0'),
              ),
              const SizedBox(height: 22),
              _IdDocumentCard(
                file: _idDocument,
                verification: _verification,
                verifying: _verifying,
                onPick: _pickId,
                onClear: () => setState(() {
                  _idDocument = null;
                  _verification = null;
                }),
              ),
              const SizedBox(height: 28),
              BoameButton(
                label: 'Create Account',
                loading: _loading,
                icon: Icons.person_add_rounded,
                onPressed: _submit,
              ),
              const SizedBox(height: 18),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text(
                    'Already have an account? Log in',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: BoameColors.red,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IdDocumentCard extends StatelessWidget {
  const _IdDocumentCard({
    required this.file,
    required this.verification,
    required this.verifying,
    required this.onPick,
    required this.onClear,
  });

  final XFile? file;
  final IdVerificationResult? verification;
  final bool verifying;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormFieldLabel('ID document'),
        GestureDetector(
          onTap: onPick,
          child: DashedBorder(
            fill: BoameColors.redFaint,
            color: const Color(0xFFF0A7A8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
              child: Column(
                children: [
                  const Icon(
                    Icons.file_upload_outlined,
                    size: 28,
                    color: BoameColors.red,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    file == null ? 'Upload ID document' : file!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: BoameColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text('PNG or JPG, up to 5 MB', style: BoameText.small),
                  if (file != null) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: onClear,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 28),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      child: const Text(
                        'Remove',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: BoameColors.red,
                        ),
                      ),
                    ),
                  ],
                  if (verifying) ...[
                    const SizedBox(height: 6),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 7),
                        Text('Checking document…', style: BoameText.small),
                      ],
                    ),
                  ] else if (verification != null) ...[
                    const SizedBox(height: 8),
                    _VerificationBadge(result: verification!),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VerificationBadge extends StatelessWidget {
  const _VerificationBadge({required this.result});

  final IdVerificationResult result;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final IconData icon;
    if (result.hasError) {
      bg = BoameColors.amberSoft;
      fg = BoameColors.amberInk;
      icon = Icons.info_outline_rounded;
    } else if (result.idMatched && result.nameFullyMatched) {
      bg = BoameColors.greenSoft;
      fg = BoameColors.greenInk;
      icon = Icons.verified_rounded;
    } else {
      bg = BoameColors.amberSoft;
      fg = BoameColors.amberInk;
      icon = Icons.warning_amber_rounded;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              result.summary,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                height: 1.4,
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
