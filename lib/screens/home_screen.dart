import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/location_off_sheet.dart';
import '../widgets/ui.dart';
import 'profile_screen.dart';
import 'request_screen.dart';
import 'status_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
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
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    RoundIconButton(
                      icon: Icons.menu_rounded,
                      soft: true,
                      onTap: () => Scaffold.of(context).openDrawer(),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'BoaMe',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: BoameColors.ink,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ProfileScreen(),
                        ),
                      ),
                      child: Container(
                        width: 38,
                        height: 38,
                        margin: const EdgeInsets.only(right: 14),
                        decoration: BoxDecoration(
                          color: BoameColors.red,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Center(
                          child: Text(
                            user?.initials ?? 'B',
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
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
              RefreshIndicator(
                color: BoameColors.red,
                onRefresh: () async {
                  await Future.wait([
                    state.refreshLocation(),
                    state.refreshActive(),
                  ]);
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  children: [
                    _LocationCard(state: state),
                    if (state.activeIncident != null &&
                        state.activeIncident!.isActive) ...[
                      const SizedBox(height: 12),
                      _ActiveBanner(
                        incident: state.activeIncident!,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => StatusScreen(
                              incidentId: state.activeIncident!.id,
                              initial: state.activeIncident,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Text('What do you need?', style: BoameText.h1),
                    const SizedBox(height: 5),
                    const Text(
                      'Choose a service or press SOS in an emergency.',
                      style: BoameText.bodyMuted,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _ServiceCard(
                            category: 'police',
                            subtitle: 'Report crime',
                            onTap: () => _openRequest(context, 'police'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ServiceCard(
                            category: 'ambulance',
                            subtitle: 'Medical help',
                            onTap: () => _openRequest(context, 'ambulance'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _ServiceCard(
                            category: 'fire',
                            subtitle: 'Fire & rescue',
                            onTap: () => _openRequest(context, 'fire'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 34),
                    _SosSection(state: state),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openRequest(BuildContext context, String category) {
    final state = AppScope.read(context);
    if (state.activeIncident != null) {
      showConfirm(
        context,
        title: 'Emergency already active',
        message:
            'You already have an open request (${state.activeIncident!.ref}). We will take you to its live status.',
        confirmLabel: 'View status',
      ).then((value) {
        if (value && context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StatusScreen(
                incidentId: state.activeIncident!.id,
                initial: state.activeIncident,
              ),
            ),
          );
        }
      });
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RequestScreen(category: category)),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _showMap(context),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: BoameColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: BoameColors.redSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: BoameColors.red,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR LOCATION',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: BoameColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      state.locating
                          ? 'Finding your location…'
                          : state.locationLabel.split(' · ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BoameText.h3.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      state.locationApprox
                          ? 'Approximate location'
                          : 'GPS accurate to ${state.accuracy.round()} m',
                      style: BoameText.small.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _LivePill(approximate: state.locationApprox),
            ],
          ),
        ),
      ),
    );
  }

  void _showMap(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('Your location', style: BoameText.h2),
                const Spacer(),
                StatusChip(status: state.locationApprox ? 'pending' : 'closed'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              state.locationApprox
                  ? 'Approximate location. Turn on device location for a precise GPS fix.'
                  : 'Live GPS position shared only when you raise an alert.',
              style: BoameText.bodyMuted,
            ),
            const SizedBox(height: 14),
            MapPreview(
              height: 250,
              lat: state.latitude,
              lng: state.longitude,
              accuracy: state.accuracy,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: BoameButton(
                    label: 'Refresh GPS',
                    variant: BoameButtonVariant.secondary,
                    small: true,
                    loading: state.locating,
                    onPressed: () async {
                      await state.refreshLocation();
                      if (context.mounted) {
                        showToast(
                          context,
                          state.locationApprox
                              ? 'Using approximate location.'
                              : 'Location updated.',
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BoameButton(
                    label: 'Open in Maps',
                    small: true,
                    icon: Icons.open_in_new_rounded,
                    onPressed: () async {
                      final uri = Uri.parse(
                        'https://www.openstreetmap.org/?mlat=${state.latitude}&mlon=${state.longitude}#map=17/${state.latitude}/${state.longitude}',
                      );
                      if (!await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          ) &&
                          context.mounted) {
                        showToast(
                          context,
                          'Could not open a map app.',
                          error: true,
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LivePill extends StatelessWidget {
  const _LivePill({required this.approximate});
  final bool approximate;

  @override
  Widget build(BuildContext context) {
    final color = approximate ? BoameColors.amberInk : BoameColors.greenInk;
    final background = approximate
        ? BoameColors.amberSoft
        : BoameColors.greenSoft;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            approximate ? 'Approx.' : 'Live',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveBanner extends StatelessWidget {
  const _ActiveBanner({required this.incident, required this.onTap});
  final Incident incident;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(incident.status);
    return Material(
      color: BoameColors.navy,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.podcasts_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'ACTIVE REQUEST',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 9.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w800,
                            color: Colors.white.withValues(alpha: 0.65),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            statusLabel(incident.status),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${categoryTitle(incident.category)} · ${incident.ref}',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white70,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatefulWidget {
  const _ServiceCard({
    required this.category,
    required this.subtitle,
    required this.onTap,
  });
  final String category;
  final String subtitle;
  final VoidCallback onTap;

  @override
  State<_ServiceCard> createState() => _ServiceCardState();
}

class _ServiceCardState extends State<_ServiceCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = categoryColors(widget.category);
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          padding: const EdgeInsets.fromLTRB(11, 13, 11, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: BoameColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(categoryIcon(widget.category), color: fg, size: 22),
              ),
              const SizedBox(height: 12),
              Text(
                categoryLabel(widget.category),
                style: BoameText.h3.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 3),
              Text(
                widget.subtitle,
                style: BoameText.small.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SosSection extends StatelessWidget {
  const _SosSection({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (state.trainingMode) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5D9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFF2DFA0)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.science_outlined,
                  size: 13,
                  color: Color(0xFF8A6100),
                ),
                SizedBox(width: 5),
                Text(
                  'TRAINING MODE — alerts are labelled as tests',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8A6100),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SosButton(
          onTriggered: () async {
            HapticFeedback.mediumImpact();
            if (state.locationServiceDisabled) {
              await showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                isDismissible: false,
                enableDrag: false,
                builder: (_) => const LocationOffSheet(),
              );
              if (!context.mounted) return;
            }
            final incident = await showModalBottomSheet<Incident>(
              context: context,
              isScrollControlled: true,
              isDismissible: false,
              enableDrag: false,
              builder: (_) => const SosCountdownSheet(),
            );
            if (incident != null && context.mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      StatusScreen(incidentId: incident.id, initial: incident),
                ),
              );
            }
          },
        ),
        const SizedBox(height: 12),
        const Text(
          'Press and hold for 2 seconds',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: BoameColors.muted,
          ),
        ),
      ],
    );
  }
}

class SosButton extends StatefulWidget {
  const SosButton({super.key, required this.onTriggered});
  final VoidCallback onTriggered;

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2000),
  );
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _hold.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_fired) {
        _fired = true;
        widget.onTriggered();
        Future.delayed(const Duration(milliseconds: 400), () {
          if (mounted) {
            _hold.reset();
            _fired = false;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  void _start() {
    if (_fired) return;
    HapticFeedback.selectionClick();
    _hold.forward();
  }

  void _cancel() {
    if (!_fired) _hold.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _start(),
      onTapUp: (_) => _cancel(),
      onTapCancel: _cancel,
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _cancel(),
      child: SizedBox(
        width: 214,
        height: 214,
        child: AnimatedBuilder(
          animation: _hold,
          builder: (context, _) {
            final value = _hold.value;
            return CustomPaint(
              painter: _SosRingPainter(progress: value),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 150 + value * 4,
                  height: 150 + value * 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFFF45D61),
                        BoameColors.red,
                        Color(0xFFD9363B),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: BoameColors.red.withValues(alpha: 0.35),
                        blurRadius: 26,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'SOS',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'PRESS FOR HELP',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SosRingPainter extends CustomPainter {
  _SosRingPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 3;
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = BoameColors.red.withValues(alpha: 0.11),
    );
    canvas.drawCircle(
      center,
      radius - 16,
      Paint()..color = BoameColors.red.withValues(alpha: 0.13),
    );
    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        Paint()
          ..color = BoameColors.red
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_SosRingPainter old) => old.progress != progress;
}

class SosCountdownSheet extends StatefulWidget {
  const SosCountdownSheet({
    super.key,
    this.initialCategory = 'other',
    this.initialSeconds = 5,
  });
  final String initialCategory;
  final int initialSeconds;

  @override
  State<SosCountdownSheet> createState() => _SosCountdownSheetState();
}

class _SosCountdownSheetState extends State<SosCountdownSheet> {
  Timer? _timer;
  late int _seconds = widget.initialSeconds;
  late String _category = widget.initialCategory;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _sending) return;
      if (_seconds <= 1) {
        timer.cancel();
        _send();
      } else {
        setState(() => _seconds--);
        HapticFeedback.lightImpact();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    _timer?.cancel();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final state = AppScope.read(context);
      final incident = await state.raiseSOS(
        category: _category,
        description: defaultSosDescription(_category),
        locationNote: state.locationApprox
            ? 'Approximate location — Accra'
            : '',
      );
      if (!mounted) return;
      Navigator.pop(context, incident);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'active_incident' && e.incident != null) {
        Navigator.pop(context, e.incident);
        return;
      }
      setState(() {
        _sending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['police', 'ambulance', 'fire', 'other'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          const SizedBox(height: 14),
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _sending ? null : _seconds / widget.initialSeconds,
                  strokeWidth: 7,
                  backgroundColor: BoameColors.redSoft,
                  valueColor: const AlwaysStoppedAnimation(BoameColors.red),
                  strokeCap: StrokeCap.round,
                ),
                Center(
                  child: _sending
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: BoameColors.red,
                          ),
                        )
                      : Text(
                          '$_seconds',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 42,
                            fontWeight: FontWeight.w700,
                            color: BoameColors.navy,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Sending SOS alert', style: BoameText.h2),
          const SizedBox(height: 7),
          Text(
            _sending
                ? 'Sending your alert and location to the ${categoryLabel(_category)} queue…'
                : 'Your location will be shared with nearby responders.\nChoose the type of help you need.',
            textAlign: TextAlign.center,
            style: BoameText.bodyMuted,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final category in categories)
                GestureDetector(
                  onTap: _sending
                      ? null
                      : () => setState(() => _category = category),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _category == category
                          ? BoameColors.red
                          : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _category == category
                            ? BoameColors.red
                            : BoameColors.lineStrong,
                      ),
                    ),
                    child: Text(
                      category == 'other' ? 'General' : categoryLabel(category),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _category == category
                            ? Colors.white
                            : BoameColors.inkSoft,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: BoameColors.redDeep,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: BoameButton(
                  label: 'Cancel',
                  variant: BoameButtonVariant.secondary,
                  onPressed: _sending ? null : () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: BoameButton(
                  label: _sending ? 'Sending…' : 'Send now',
                  loading: _sending,
                  onPressed: _sending ? null : _send,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
