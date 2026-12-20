import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/session.dart';
import '../core/sos_pattern.dart';
import '../core/theme.dart';
import '../core/volume_keys.dart';
import '../widgets/location_off_sheet.dart';
import '../widgets/ui.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'reports_screen.dart';
import 'safety_screen.dart';
import 'settings_screen.dart';
import 'status_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _index = 0;
  StreamSubscription<String>? _volumeSub;
  StreamSubscription<String>? _backgroundSub;
  late final SosPatternMatcher _volumeMatcher;
  bool _volumeSheetOpen = false;

  bool _accessibilityPromptShowing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _volumeMatcher = SosPatternMatcher(
      patterns: const {},
      onMatch: (category) {
        if (mounted) _openVolumeSOS(category);
      },
    );
    _startVolumeKeys();
    _startBackgroundSos();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureAccessibilityEnabled();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _volumeSub?.cancel();
    _backgroundSub?.cancel();
    _volumeMatcher.dispose();
    VolumeKeyService.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ensureAccessibilityEnabled();
      // If the last alert went out with an approximate fix, attach the real
      // position now that the citizen may have switched location on.
      final appState = AppScope.read(context);
      if (appState.locationUpgradePending) {
        unawaited(appState.upgradePendingLocation());
      }
    }
  }

  Future<void> _ensureAccessibilityEnabled() async {
    if (!mounted || _accessibilityPromptShowing) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final enabled = await VolumeKeyService.isAccessibilityServiceEnabled();
    if (!mounted || enabled) return;
    _accessibilityPromptShowing = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Enable background volume SOS'),
        content: const Text(
          'Background volume-key SOS needs the BoaMe accessibility service. '
          'Please enable BoaMe in Android Accessibility settings. '
          'This stays on until you turn it off.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await VolumeKeyService.openAccessibilitySettings();
            },
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
    _accessibilityPromptShowing = false;
  }

  Future<void> _startVolumeKeys() async {
    final available = await VolumeKeyService.start();
    if (!mounted) return;
    final state = AppScope.read(context);
    unawaited(VolumeKeyService.setPatterns(state.patterns));
    if (!available) return;
    _volumeSub = VolumeKeyService.events.listen(_onVolumeKey);
    // Pick up a SOS request that was triggered while the app was closed.
    final pending = await VolumeKeyService.getPendingSosCategory();
    if (pending != null && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (mounted) _openVolumeSOS(pending);
    }
  }

  void _startBackgroundSos() {
    _backgroundSub = VolumeKeyService.backgroundSosEvents.listen((category) {
      if (!mounted) return;
      _openVolumeSOS(category);
    });
  }

  void _onVolumeKey(String direction) {
    if (!mounted || _volumeSheetOpen) return;
    final state = AppScope.read(context);
    if (state.user == null) return;
    // Keep the matcher in sync with any pattern edits made this session.
    _volumeMatcher.patterns = state.patterns;
    _volumeMatcher.press(direction);
  }

  Future<void> _openVolumeSOS(String category) async {
    if (_volumeSheetOpen || !mounted) return;
    _volumeSheetOpen = true;
    _volumeMatcher.reset();
    final appState = AppScope.read(context);
    // Never let a missing fix block the countdown: this sheet only offers the
    // one tap to the system location switch, then the alert proceeds.
    if (appState.locationServiceDisabled) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) => const LocationOffSheet(),
      );
      if (!mounted) {
        _volumeSheetOpen = false;
        return;
      }
    }
    final incident = await showModalBottomSheet<Incident>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) =>
          SosCountdownSheet(initialCategory: category, initialSeconds: 3),
    );
    _volumeSheetOpen = false;
    _volumeMatcher.reset();
    if (incident != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              StatusScreen(incidentId: incident.id, initial: incident),
        ),
      );
    }
  }

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      backgroundColor: BoameColors.bg,
      drawer: _AppDrawer(
        currentIndex: _index,
        onNavigate: (index) {
          Navigator.of(context).pop();
          _select(index);
        },
        onReports: () {
          Navigator.of(context).pop();
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ReportsScreen()));
        },
        onProfile: () {
          Navigator.of(context).pop();
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ProfileScreen()));
        },
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onOpenTab: _select),
          const HistoryScreen(),
          const SafetyScreen(),
          SettingsScreen(onOpenTab: _select, onBack: () => _select(0)),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        index: _index,
        onSelect: _select,
        activeIncident: state.activeIncident != null,
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.index,
    required this.onSelect,
    required this.activeIncident,
  });
  final int index;
  final ValueChanged<int> onSelect;
  final bool activeIncident;

  static const items = [
    (Icons.home_rounded, Icons.home_outlined, 'Home'),
    (Icons.schedule_rounded, Icons.schedule_outlined, 'History'),
    (Icons.shield_rounded, Icons.shield_outlined, 'Safety'),
    (Icons.tune_rounded, Icons.tune_outlined, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: BoameColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(
                              index == i ? items[i].$1 : items[i].$2,
                              size: 23,
                              color: index == i
                                  ? BoameColors.red
                                  : BoameColors.muted,
                            ),
                            if (i == 2 && activeIncident)
                              Positioned(
                                right: -4,
                                top: -2,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: BoameColors.red,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          items[i].$3,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: index == i
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: index == i
                                ? BoameColors.red
                                : BoameColors.muted,
                          ),
                        ),
                      ],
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

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.currentIndex,
    required this.onNavigate,
    required this.onReports,
    required this.onProfile,
  });
  final int currentIndex;
  final ValueChanged<int> onNavigate;
  final VoidCallback onReports;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    return Drawer(
      width: 310,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF2585C),
                    BoameColors.red,
                    Color(0xFFCC3438),
                  ],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        user?.initials ?? 'B',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user?.fullName ?? 'BoaMe user',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    user?.email.isNotEmpty == true
                        ? user!.email
                        : (user?.phone ?? ''),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _DrawerItem(
              icon: Icons.home_outlined,
              label: 'Home',
              selected: currentIndex == 0,
              onTap: () => onNavigate(0),
            ),
            _DrawerItem(
              icon: Icons.schedule_outlined,
              label: 'History',
              selected: currentIndex == 1,
              onTap: () => onNavigate(1),
            ),
            _DrawerItem(
              icon: Icons.shield_outlined,
              label: 'Safety & SOS',
              selected: currentIndex == 2,
              onTap: () => onNavigate(2),
            ),
            _DrawerItem(
              icon: Icons.description_outlined,
              label: 'Reports',
              onTap: onReports,
            ),
            _DrawerItem(
              icon: Icons.person_outline_rounded,
              label: 'Profile',
              onTap: onProfile,
            ),
            _DrawerItem(
              icon: Icons.tune_rounded,
              label: 'Settings',
              selected: currentIndex == 3,
              onTap: () => onNavigate(3),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22),
              child: Divider(color: BoameColors.line),
            ),
            _DrawerItem(
              icon: Icons.logout_rounded,
              label: 'Log out',
              destructive: true,
              onTap: () => _logout(context, state),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: BoameColors.lineStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Close menu',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: BoameColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context, AppState state) async {
    Navigator.of(context).pop();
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

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.destructive = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive
        ? BoameColors.red
        : selected
        ? BoameColors.red
        : BoameColors.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Material(
        color: selected ? BoameColors.redFaint : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 14),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
