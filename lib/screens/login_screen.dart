import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'main_shell.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;
  bool _loading = false;
  String? _error;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    setState(() {
      _error = null;
      _fieldErrors = {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await AppScope.read(context).login(_email.text, _password.text);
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

  void _biometrics() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            const SizedBox(height: 12),
            const AsteriskMark(size: 56),
            const SizedBox(height: 16),
            const Text('Biometric sign-in', style: BoameText.h2),
            const SizedBox(height: 8),
            const Text(
              'Face ID and Touch ID are enabled in the signed Android and iOS builds. '
              'Your biometric data never leaves your device.',
              textAlign: TextAlign.center,
              style: BoameText.bodyMuted,
            ),
            const SizedBox(height: 22),
            BoameButton(
              label: 'Use password instead',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: pageWidth(
          context,
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(26, 8, 26, 30),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  const Center(child: AsteriskMark(size: 76)),
                  const SizedBox(height: 22),
                  const Center(
                    child: Text(
                      'BoaMe',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1.2,
                        color: BoameColors.navy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Center(
                    child: Text(
                      'Sign in to request rapid help',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        height: 1.5,
                        color: BoameColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  if (_error != null) ...[
                    _ErrorBanner(message: _error!),
                    const SizedBox(height: 18),
                  ],
                  const FormFieldLabel('Email address'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: 'name@example.com',
                      prefixIcon: const Icon(
                        Icons.mail_outline_rounded,
                        size: 19,
                        color: BoameColors.mutedLight,
                      ),
                      errorText: _fieldErrors['email'],
                    ),
                    validator: (value) {
                      if (value == null ||
                          !value.contains('@') ||
                          value.length < 5) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 19),
                  const FormFieldLabel('Password'),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        size: 19,
                        color: BoameColors.mutedLight,
                      ),
                      errorText: _fieldErrors['password'],
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 20,
                          color: BoameColors.muted,
                        ),
                      ),
                    ),
                    validator: (value) => (value == null || value.isEmpty)
                        ? 'Enter your password.'
                        : null,
                  ),
                  const SizedBox(height: 9),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => showToast(
                        context,
                        'Password reset links are sent by email in production.',
                      ),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(10, 32),
                      ),
                      child: const Text(
                        'Forgot Password?',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: BoameColors.red,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  BoameButton(
                    label: 'Log In',
                    loading: _loading,
                    icon: Icons.login_rounded,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 26),
                  const Row(
                    children: [
                      Expanded(child: Divider(color: BoameColors.line)),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 13),
                        child: Text('OR', style: BoameText.caption),
                      ),
                      Expanded(child: Divider(color: BoameColors.line)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _BioButton(
                          label: 'Face ID',
                          icon: Icons.face_retouching_natural_rounded,
                          onTap: _biometrics,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _BioButton(
                          label: 'Touch ID',
                          icon: Icons.fingerprint_rounded,
                          onTap: _biometrics,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "Don't have an account?",
                        style: BoameText.bodyMuted,
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.only(left: 5),
                          minimumSize: const Size(0, 34),
                        ),
                        child: const Text(
                          'Create Account',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: BoameColors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    decoration: BoxDecoration(
                      color: BoameColors.redFaint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF6D6D7)),
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'DEMO CREDENTIALS',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: BoameColors.redDeep,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'ama@example.com  ·  Boame#2026',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 11.5,
                                  color: BoameColors.inkSoft,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _email.text = 'ama@example.com';
                            _password.text = 'Boame#2026';
                          },
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 30),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          child: const Text(
                            'Fill',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: BoameColors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: BoameColors.redSoft,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFF5C6C7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: BoameColors.redDeep,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                height: 1.5,
                color: BoameColors.redDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BioButton extends StatelessWidget {
  const _BioButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: BoameColors.inkSoft),
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: BoameColors.inkSoft,
          ),
        ),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: BoameColors.lineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: Colors.white,
        ),
      ),
    );
  }
}
