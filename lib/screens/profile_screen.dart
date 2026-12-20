import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    return Scaffold(
      backgroundColor: BoameColors.bg,
      appBar: BoameTopBar(
        title: 'Profile',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: pageWidth(
        context,
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 30),
          children: [
            Center(
              child: GestureDetector(
                onTap: () => _uploadPhoto(context, state),
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFF25B5E),
                        BoameColors.red,
                        Color(0xFFD93A3E),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: BoameColors.red.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _profileImage(context, state),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                user?.fullName ?? 'BoaMe user',
                textAlign: TextAlign.center,
                style: BoameText.h1.copyWith(fontSize: 24),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                user?.phone.isNotEmpty == true
                    ? user!.phone
                    : (user?.email ?? ''),
                style: BoameText.bodyMuted,
              ),
            ),
            const SizedBox(height: 26),
            _MenuCard(
              children: [
                _MenuItem(
                  icon: Icons.edit_outlined,
                  color: BoameColors.blue,
                  background: BoameColors.blueSoft,
                  label: 'Edit Profile',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  ),
                ),
                _MenuItem(
                  icon: Icons.lock_outline_rounded,
                  color: BoameColors.violet,
                  background: BoameColors.violetSoft,
                  label: 'Change Password',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ChangePasswordScreen(),
                    ),
                  ),
                ),
                _MenuItem(
                  icon: Icons.tune_rounded,
                  color: BoameColors.inkSoft,
                  background: BoameColors.bgDeep,
                  label: 'Settings',
                  onTap: () => showToast(
                    context,
                    'Open the Settings tab to manage notifications and preferences.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.logout_rounded,
                  color: BoameColors.red,
                  background: BoameColors.redSoft,
                  label: 'Logout',
                  destructive: true,
                  onTap: () => _logout(context, state),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                'BoaMe · Rapid Response Services\nVersion 1.0 · Accra, Ghana',
                textAlign: TextAlign.center,
                style: BoameText.small.copyWith(fontSize: 10.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileImage(BuildContext context, AppState state) {
    final token = state.api.token;
    final path = state.user?.profilePhotoPath ?? '';
    if (path.isNotEmpty && token != null) {
      return Image.network(
        '${state.api.baseUrl}/api/auth/profile-photo',
        headers: {'Authorization': 'Bearer $token'},
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _initials(state),
      );
    }
    return _initials(state);
  }

  Widget _initials(AppState state) {
    return Center(
      child: Text(
        state.user?.initials ?? 'B',
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: Colors.white,
        ),
      ),
    );
  }

  Future<void> _uploadPhoto(BuildContext context, AppState state) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 88,
    );
    if (file == null) return;
    try {
      await state.uploadProfilePhoto(file);
      if (context.mounted) showToast(context, 'Profile photo updated.');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, error: true);
    }
  }

  Future<void> _logout(BuildContext context, AppState state) async {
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
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BoameColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i != children.length - 1)
              const Divider(height: 1, color: BoameColors.line, indent: 62),
          ],
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.color,
    required this.background,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });
  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: BoameText.h3.copyWith(
                  fontSize: 13.5,
                  color: destructive ? BoameColors.red : BoameColors.ink,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: BoameColors.mutedLight,
            ),
          ],
        ),
      ),
    );
  }
}
