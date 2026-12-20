import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../widgets/ui.dart';
import 'change_password_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'reports_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onOpenTab,
    required this.onBack,
  });

  final ValueChanged<int> onOpenTab;
  final VoidCallback onBack;

  Future<void> _logout(BuildContext context) async {
    final state = AppScope.read(context);
    final ok = await showConfirm(
      context,
      title: 'Log out?',
      message: 'You will need your password to sign back in.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await state.logout();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: BoameColors.bg,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 58,
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: IconButton(
                          onPressed: onBack,
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                          ),
                          color: BoameColors.ink,
                          tooltip: 'Back',
                        ),
                      ),
                    ),
                    const Center(
                      child: Text(
                        'Settings',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: BoameColors.ink,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Divider(height: 1, color: BoameColors.line),
          Expanded(
            child: pageWidth(
              context,
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 30),
                children: [
                  const Text('Your preferences', style: BoameText.h1),
                  const SizedBox(height: 6),
                  const Text(
                    'Manage your account and safety preferences.',
                    style: BoameText.bodyMuted,
                  ),
                  const SizedBox(height: 18),
                  _SettingsRow(
                    label: 'Profile',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    ),
                  ),
                  _SettingsRow(
                    label: 'Safety & notifications',
                    onTap: () => onOpenTab(2),
                  ),
                  _SettingsRow(
                    label: 'Request history',
                    onTap: () => onOpenTab(1),
                  ),
                  _SettingsRow(
                    label: 'Non-emergency reports',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ReportsScreen()),
                    ),
                  ),
                  _SettingsRow(
                    label: 'Change password',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ChangePasswordScreen(),
                      ),
                    ),
                  ),
                  _SettingsRow(label: 'Log out', onTap: () => _logout(context)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: BoameColors.line),
            ),
            child: Text(label, style: BoameText.h3.copyWith(fontSize: 14)),
          ),
        ),
      ),
    );
  }
}
