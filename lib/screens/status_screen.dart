import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key, required this.incidentId, this.initial});
  final String incidentId;
  final Incident? initial;

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  Incident? _incident;
  Timer? _poller;
  Timer? _reconnect;
  WebSocketChannel? _live;
  StreamSubscription<dynamic>? _liveSub;
  int _liveAttempts = 0;
  bool _refreshing = false;
  bool _offline = false;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    _incident = widget.initial;
    _load();
    _connectLive();
  }

  @override
  void dispose() {
    _poller?.cancel();
    _reconnect?.cancel();
    _liveSub?.cancel();
    _live?.sink.close();
    super.dispose();
  }

  /// Prefer WebSocket push. Polling starts only after two failed connection
  /// attempts and stops again as soon as the socket opens.
  void _connectLive() {
    if (!mounted) return;
    final state = AppScope.read(context);
    final token = state.token;
    if (token == null) {
      _startPolling();
      return;
    }
    try {
      final channel = WebSocketChannel.connect(
        state.api.liveEventsUri(),
        protocols: ['boame', 'boame.jwt.$token'],
      );
      _live = channel;
      _liveSub = channel.stream.listen(
        (raw) {
          try {
            final event = Map<String, dynamic>.from(
              jsonDecode(raw as String) as Map,
            );
            if (event['type'] == 'poll' ||
                event['incident_id'] == widget.incidentId) {
              _load(silent: true);
            }
          } catch (_) {
            // Ignore malformed frames; the next event or refresh recovers.
          }
        },
        onDone: _lostLive,
        onError: (_) => _lostLive(),
        cancelOnError: true,
      );
      channel.ready
          .then<void>((_) {
            if (!mounted) return;
            _liveAttempts = 0;
            _poller?.cancel();
            _poller = null;
            setState(() => _offline = false);
          })
          .catchError((Object _) {
            _lostLive();
          });
    } catch (_) {
      _lostLive();
    }
  }

  void _lostLive() {
    if (!mounted) return;
    _liveSub?.cancel();
    _liveSub = null;
    _live?.sink.close();
    _live = null;
    _liveAttempts++;
    if (_liveAttempts >= 2) {
      if (mounted) setState(() => _offline = true);
      _startPolling();
    }
    final seconds = (1 << _liveAttempts).clamp(1, 30).toInt();
    _reconnect?.cancel();
    _reconnect = Timer(Duration(seconds: seconds), _connectLive);
  }

  void _startPolling() {
    if (_poller != null) return;
    _poller = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _load(silent: true),
    );
  }

  Future<void> _load({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final incident = await AppScope.read(
        context,
      ).refreshIncident(widget.incidentId);
      if (!mounted) return;
      setState(() {
        _incident = incident;
        _offline = false;
      });
      if (!incident.isActive) {
        _poller?.cancel();
        _poller = null;
      }
    } catch (_) {
      if (mounted && !silent) setState(() => _offline = true);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _cancel() async {
    final incident = _incident;
    if (incident == null) return;
    final ok = await showConfirm(
      context,
      title: 'Cancel this request?',
      message:
          'Only cancel if the emergency is over or this alert was accidental. Responders will be notified.',
      confirmLabel: 'Cancel request',
      cancelLabel: 'Keep active',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _cancelling = true);
    try {
      final updated = await AppScope.read(context).cancelIncident(incident.id);
      if (!mounted) return;
      setState(() {
        _incident = updated;
        _poller?.cancel();
      });
      showToast(context, 'Your request has been cancelled.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _contactDispatch() async {
    final uri = Uri.parse('tel:+233300000000');
    if (!await launchUrl(uri) && mounted) {
      showToast(
        context,
        'Call +233 30 000 0000 to reach dispatch.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final incident = _incident;
    if (incident == null) {
      return Scaffold(
        appBar: BoameTopBar(
          title: 'Request status',
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: const Center(
          child: CircularProgressIndicator(color: BoameColors.red),
        ),
      );
    }
    final timeline = _timelineSteps(incident);
    final currentIndex = timeline.indexWhere((step) => step.current);
    final (bg, fg) = statusColors(incident.status);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: BoameTopBar(
        title: 'Request status',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: RefreshIndicator(
        color: BoameColors.red,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            MapPreview(
              height: 240,
              lat: incident.lat,
              lng: incident.lng,
              accuracy: incident.accuracy,
              borderRadius: 0,
              showCoordinates: false,
            ),
            Transform.translate(
              offset: const Offset(0, -16),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
                  child: Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.start,
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: BoameColors.redSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: BoameColors.red,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  '${categoryLabel(incident.category).toUpperCase()} DISPATCH',
                                  style: const TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: BoameColors.redDeep,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (incident.isTest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF5D9),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFFF2DFA0),
                                ),
                              ),
                              child: const Text(
                                'TEST ALERT',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF8A6100),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _title(incident),
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 27,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.9,
                            color: BoameColors.navy,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _subtitle(incident),
                          textAlign: TextAlign.left,
                          maxLines: 3,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            height: 1.5,
                            color: BoameColors.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          CategoryChip(category: incident.category),
                          const SizedBox(width: 7),
                          StatusChip(
                            status: incident.status,
                            falseAlarm: incident.falseAlarm,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              '${incident.ref} · Sent ${clock(incident.createdAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: BoameText.small.copyWith(fontSize: 10.5),
                            ),
                          ),
                        ],
                      ),
                      if (_offline) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: BoameColors.amberSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Reconnecting to live updates…',
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 10.5,
                              color: BoameColors.amberInk,
                            ),
                          ),
                        ),
                      ],
                      if (incident.isActive &&
                          AppScope.of(context).locationUpgradePending) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: BoameColors.redFaint,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: BoameColors.redSoft),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_off_rounded,
                                    size: 17,
                                    color: BoameColors.red,
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Location was off when you sent this alert',
                                      style: TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 13,
                                        height: 1.35,
                                        fontWeight: FontWeight.w700,
                                        color: BoameColors.redDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Turn on device location and your exact position '
                                'is sent to responders on this same alert.',
                                style: BoameText.small,
                              ),
                              const SizedBox(height: 10),
                              BoameButton(
                                label: 'Send exact location',
                                icon: Icons.my_location_rounded,
                                small: true,
                                onPressed: () async {
                                  final state = AppScope.read(context);
                                  await state.openDeviceLocationSettings();
                                  await state.upgradePendingLocation();
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 26),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          children: [
                            for (var i = 0; i < timeline.length; i++)
                              _TimelineTile(
                                step: timeline[i],
                                isLast: i == timeline.length - 1,
                                completed:
                                    i < currentIndex || currentIndex == -1,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      BoameButton(
                        label: 'Contact dispatch',
                        icon: Icons.add_rounded,
                        onPressed: _contactDispatch,
                      ),
                      if (incident.canCancel) ...[
                        const SizedBox(height: 10),
                        BoameButton(
                          label: 'Cancel request',
                          variant: BoameButtonVariant.secondary,
                          loading: _cancelling,
                          onPressed: _cancelling ? null : _cancel,
                        ),
                      ],
                      if (!incident.isActive) ...[
                        const SizedBox(height: 10),
                        BoameButton(
                          label: 'Back to Home',
                          variant: BoameButtonVariant.secondary,
                          onPressed: () => Navigator.of(
                            context,
                          ).popUntil((route) => route.isFirst),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: BoameColors.bg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: BoameColors.line),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: bg == BoameColors.redSoft
                                  ? BoameColors.redDeep
                                  : BoameColors.muted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Status updates come directly from the responding agency. If you are in immediate danger, call 112 or the emergency line as well.',
                                style: BoameText.small.copyWith(
                                  fontSize: 10.5,
                                  height: 1.5,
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
          ],
        ),
      ),
    );
  }

  String _title(Incident incident) {
    switch (incident.status) {
      case 'pending':
        return 'Request sent';
      case 'accepted':
      case 'on_the_way':
        return 'Help is on the way';
      case 'arrived':
        return 'Unit has arrived';
      case 'cancelled':
        return 'Request cancelled';
      case 'closed':
        return incident.falseAlarm ? 'Request closed' : 'Request resolved';
      default:
        return 'Request updated';
    }
  }

  String _subtitle(Incident incident) {
    final unit = incident.responder?.unit.isNotEmpty == true
        ? incident.responder!.unit
        : incident.assignedUnit;
    switch (incident.status) {
      case 'pending':
        return 'Waiting for a responder to accept your request.';
      case 'accepted':
        return unit.isEmpty
            ? 'A responder has accepted your request.'
            : '$unit accepted your request.';
      case 'on_the_way':
        final eta = incident.etaMinutes > 0
            ? ' · about ${incident.etaMinutes} min away'
            : '';
        return unit.isEmpty
            ? 'A responder is on the way$eta.'
            : '$unit is on the way$eta.';
      case 'arrived':
        return 'The responding team is at your location.';
      case 'cancelled':
        return 'You cancelled this request. No unit is en route.';
      case 'closed':
        return incident.falseAlarm
            ? 'Responders reviewed the alert and marked it as a false alarm.'
            : 'This emergency has been closed. Stay safe.';
      default:
        return '';
    }
  }

  List<_Step> _timelineSteps(Incident incident) {
    final updates = incident.updates;
    String noteFor(String status, String fallback) {
      for (final update in updates.reversed) {
        if (update.status == status && update.note.isNotEmpty) {
          return update.note;
        }
      }
      return fallback;
    }

    if (incident.status == 'cancelled') {
      return [
        _Step(
          'Pending',
          'Submitted',
          incident.createdAt,
          noteFor('pending', 'Alert routed to dispatch.'),
          current: false,
          done: true,
        ),
        _Step(
          'Cancelled',
          'Cancelled',
          incident.cancelledAt,
          noteFor('cancelled', 'Request cancelled by you.'),
          current: true,
          done: false,
        ),
      ];
    }
    final order = ['pending', 'accepted', 'on_the_way', 'arrived', 'closed'];
    final currentIndex = order.indexOf(incident.status);
    final steps = [
      _Step(
        'Pending',
        'Submitted',
        incident.createdAt,
        noteFor('pending', 'Alert received and routed.'),
        current: currentIndex == 0,
        done: currentIndex > 0,
      ),
      _Step(
        'Accepted',
        'Accepted',
        incident.acceptedAt,
        noteFor('accepted', 'Awaiting responder acceptance.'),
        current: currentIndex == 1,
        done: currentIndex > 1,
      ),
      _Step(
        'On the way',
        'On the way',
        incident.onTheWayAt,
        noteFor('on_the_way', 'Responder will be dispatched.'),
        current: currentIndex == 2,
        done: currentIndex > 2,
      ),
      _Step(
        'Arrived',
        'Arrived',
        incident.arrivedAt,
        noteFor('arrived', 'Responder arrival on scene.'),
        current: currentIndex == 3,
        done: currentIndex > 3,
      ),
      _Step(
        incident.falseAlarm ? 'Closed as false alarm' : 'Closed',
        incident.falseAlarm ? 'Closed' : 'Closed',
        incident.closedAt,
        noteFor(
          'closed',
          incident.falseAlarm
              ? 'Marked as a false alarm.'
              : 'Incident resolved.',
        ),
        current: currentIndex == 4,
        done: false,
      ),
    ];
    return steps;
  }
}

class _Step {
  const _Step(
    this.title,
    this.short,
    this.time,
    this.note, {
    required this.current,
    required this.done,
  });
  final String title;
  final String short;
  final DateTime? time;
  final String note;
  final bool current;
  final bool done;
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.step,
    required this.isLast,
    required this.completed,
  });
  final _Step step;
  final bool isLast;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final done = step.done || completed;
    final active = step.current;
    final color = done
        ? BoameColors.green
        : active
        ? BoameColors.red
        : Colors.white;
    final border = done
        ? BoameColors.green
        : active
        ? BoameColors.red
        : BoameColors.lineStrong;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active && !done ? Colors.white : color,
                    border: Border.all(color: border, width: active ? 3 : 1.7),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: BoameColors.red.withValues(alpha: 0.28),
                              blurRadius: 0,
                              spreadRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                  child: done
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : active
                      ? Center(
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: BoameColors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: done ? BoameColors.green : BoameColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        step.title,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? BoameColors.ink
                              : (done
                                    ? BoameColors.ink
                                    : BoameColors.mutedLight),
                        ),
                      ),
                      const Spacer(),
                      if (step.time != null)
                        Text(
                          clock(step.time),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: active
                                ? BoameColors.red
                                : BoameColors.mutedLight,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    step.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11,
                      height: 1.45,
                      color: active
                          ? BoameColors.muted
                          : BoameColors.mutedLight,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
