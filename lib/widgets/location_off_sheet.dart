import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../core/theme.dart';
import 'ui.dart';

/// Shown the moment a panic pattern fires while the device location switch is
/// off. Android does not allow an app to switch location on by itself, so this
/// puts the system switch one tap away — but the alert still goes out on its
/// own if the citizen cannot reach it in time.
class LocationOffSheet extends StatefulWidget {
  const LocationOffSheet({super.key, this.seconds = 8});

  /// How long the citizen gets before the alert proceeds without a fix.
  final int seconds;

  @override
  State<LocationOffSheet> createState() => _LocationOffSheetState();
}

class _LocationOffSheetState extends State<LocationOffSheet>
    with WidgetsBindingObserver {
  Timer? _timer;
  late int _seconds = widget.seconds;
  bool _openingSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_seconds <= 1) {
        _pop();
        return;
      }
      setState(() => _seconds--);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _dismissIfEnabled();
  }

  void _pop() {
    _timer?.cancel();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _dismissIfEnabled() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (enabled && mounted) _pop();
    } catch (_) {
      // Keep waiting for the citizen.
    }
  }

  Future<void> _openSettings() async {
    if (_openingSettings) return;
    _openingSettings = true;
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {
      // Some devices refuse the intent; the alert still proceeds.
    } finally {
      _openingSettings = false;
    }
    // Plenty of phones never pause the app, so re-check on return too.
    await _dismissIfEnabled();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            const SizedBox(height: 10),
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: BoameColors.redSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_off_rounded,
                color: BoameColors.red,
                size: 30,
              ),
            ),
            const SizedBox(height: 14),
            const Text('Location is off', style: BoameText.h1),
            const SizedBox(height: 8),
            const Text(
              'Your alert is still sent, but responders would only get an '
              'approximate area. Turn on location for two taps to share your '
              'exact position.',
              textAlign: TextAlign.center,
              style: BoameText.bodyMuted,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: BoameColors.redFaint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BoameColors.redSoft),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(BoameColors.red),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'Alert goes out in $_seconds s',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: BoameColors.redDeep,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: BoameColors.red,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                onPressed: _openSettings,
                icon: const Icon(Icons.location_on_rounded, size: 19),
                label: const Text(
                  'Turn on location',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _pop,
              child: const Text(
                'Send alert now without location',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: BoameColors.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
