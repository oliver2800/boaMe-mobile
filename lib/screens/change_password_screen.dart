import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_next.text != _confirm.text) {
      setState(() => _error = 'New passwords do not match.');
      return;
    }
    setState(() => _loading = true);
    try {
      await AppScope.read(
        context,
      ).changePassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      showToast(context, 'Password updated.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: BoameTopBar(
        title: 'Change Password',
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
              const Text(
                "Choose a strong password you don't use anywhere else.",
                style: BoameText.bodyMuted,
              ),
              const SizedBox(height: 20),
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
              const FormFieldLabel('Current password'),
              TextFormField(
                controller: _current,
                obscureText: _obscureCurrent,
                decoration: InputDecoration(
                  hintText: 'Current password',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureCurrent = !_obscureCurrent),
                    icon: Icon(
                      _obscureCurrent
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: BoameColors.muted,
                    ),
                  ),
                ),
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('New password'),
              TextFormField(
                controller: _next,
                obscureText: _obscureNext,
                decoration: InputDecoration(
                  hintText: 'At least 8 characters',
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNext = !_obscureNext),
                    icon: Icon(
                      _obscureNext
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
              const FormFieldLabel('Confirm new password'),
              TextFormField(
                controller: _confirm,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  hintText: 'Repeat new password',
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
                    v != _next.text ? 'Passwords do not match.' : null,
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BoameColors.line),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PASSWORD MUST HAVE',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: BoameColors.muted,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text('•  At least 8 characters', style: BoameText.small),
                    Text('•  One number or symbol', style: BoameText.small),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              BoameButton(
                label: 'Update password',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
