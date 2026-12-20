import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/models.dart';
import '../core/session.dart';
import '../core/theme.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope missing');
    return scope!.notifier!;
  }

  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }
}

/// Centers content and caps its width on tablets and the web.
Widget pageWidth(BuildContext context, Widget child, {double max = 560}) {
  return Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: max),
      child: child,
    ),
  );
}

// ---------------------------------------------------------------- brand marks

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.radius});
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF25B5E), BoameColors.red, Color(0xFFD93A3E)],
        ),
        borderRadius: BorderRadius.circular(radius ?? size * 0.24),
        boxShadow: [
          BoxShadow(
            color: BoameColors.red.withValues(alpha: 0.3),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.11),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: size * 0.19,
            child: Icon(
              Icons.wifi_rounded,
              color: Colors.white,
              size: size * 0.43,
            ),
          ),
          Positioned(
            top: size * 0.37,
            child: Icon(
              Icons.location_on_rounded,
              color: Colors.white,
              size: size * 0.42,
            ),
          ),
        ],
      ),
    );
  }
}

class AsteriskMark extends StatelessWidget {
  const AsteriskMark({
    super.key,
    this.size = 72,
    this.background = BoameColors.redSoft,
  });
  final double size;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: background),
      child: Center(
        child: SizedBox(
          width: size * 0.47,
          height: size * 0.47,
          child: CustomPaint(painter: _AsteriskPainter()),
        ),
      ),
    );
  }
}

class _AsteriskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = BoameColors.red
      ..strokeWidth = size.width * 0.19
      ..strokeCap = StrokeCap.round;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    for (var i = 0; i < 3; i++) {
      final angle = (math.pi / 3) * i;
      final dx = math.cos(angle) * radius;
      final dy = math.sin(angle) * radius;
      canvas.drawLine(center - Offset(dx, dy), center + Offset(dx, dy), paint);
    }
  }

  @override
  bool shouldRepaint(_AsteriskPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- buttons

class BoameButton extends StatelessWidget {
  const BoameButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.icon,
    this.variant = BoameButtonVariant.primary,
    this.height,
    this.small = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final BoameButtonVariant variant;
  final double? height;
  final bool small;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final isPrimary = variant == BoameButtonVariant.primary;
    final isSecondary = variant == BoameButtonVariant.secondary;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(
            width: 17,
            height: 17,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation(
                isPrimary ? Colors.white : BoameColors.red,
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: small ? 13 : 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
            color: isPrimary
                ? Colors.white
                : (isSecondary ? BoameColors.ink : BoameColors.redDeep),
          ),
        ),
        if (icon != null && !loading) ...[
          const SizedBox(width: 9),
          Icon(
            icon,
            size: small ? 16 : 19,
            color: isPrimary ? Colors.white : BoameColors.red,
          ),
        ],
      ],
    );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: height ?? (small ? 40 : 53),
      child: Material(
        color: isPrimary
            ? BoameColors.red
            : isSecondary
            ? Colors.white
            : Colors.transparent,
        borderRadius: BorderRadius.circular(small ? 10 : 13),
        child: InkWell(
          borderRadius: BorderRadius.circular(small ? 10 : 13),
          onTap: loading ? null : onPressed,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(small ? 10 : 13),
              border: isSecondary
                  ? Border.all(color: BoameColors.lineStrong)
                  : null,
              boxShadow: isPrimary
                  ? [
                      BoxShadow(
                        color: BoameColors.red.withValues(
                          alpha: onPressed == null ? 0 : 0.26,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 9),
                      ),
                    ]
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: small ? 13 : 20),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

enum BoameButtonVariant { primary, secondary, ghost }

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.soft = false,
    this.size = 40,
  });
  final IconData icon;
  final VoidCallback? onTap;
  final bool soft;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: soft ? BoameColors.redSoft : BoameColors.bgDeep,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: size * 0.48,
            color: soft ? BoameColors.red : BoameColors.inkSoft,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- top bar

class BoameTopBar extends StatelessWidget implements PreferredSizeWidget {
  const BoameTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.leading,
    this.trailing,
    this.bottomBorder = true,
  });

  final String title;
  final VoidCallback? onBack;
  final Widget? leading;
  final Widget? trailing;
  final bool bottomBorder;

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 58,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      leadingWidth: leading != null || onBack != null ? 62 : 16,
      leading:
          leading ??
          (onBack != null
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed:
                          onBack ?? () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 19,
                      ),
                      color: BoameColors.ink,
                      tooltip: 'Back',
                    ),
                  ),
                )
              : null),
      title: Text(title),
      centerTitle: true,
      actions: [
        if (trailing != null)
          Padding(padding: const EdgeInsets.only(right: 14), child: trailing),
      ],
      bottom: bottomBorder
          ? const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, thickness: 1, color: BoameColors.line),
            )
          : null,
    );
  }
}

// ---------------------------------------------------------------- chips

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.falseAlarm = false});
  final String status;
  final bool falseAlarm;

  @override
  Widget build(BuildContext context) {
    if (falseAlarm) {
      return const _Pill(
        text: 'False alarm',
        bg: Color(0xFFEEF1F5),
        fg: BoameColors.muted,
      );
    }
    final (bg, fg) = statusColors(status);
    return _Pill(
      text: statusLabel(status),
      bg: bg,
      fg: fg,
      dot: status == 'pending' || status == 'on_the_way',
    );
  }
}

class CategoryChip extends StatelessWidget {
  const CategoryChip({super.key, required this.category});
  final String category;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = categoryColors(category);
    return _Pill(text: categoryLabel(category), bg: bg, fg: fg);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.bg,
    required this.fg,
    this.dot = false,
  });
  final String text;
  final Color bg;
  final Color fg;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

(Color, Color) statusColors(String status) {
  switch (status) {
    case 'pending':
      return (BoameColors.redSoft, BoameColors.redDeep);
    case 'accepted':
      return (BoameColors.blueSoft, const Color(0xFF1D4ED8));
    case 'on_the_way':
      return (BoameColors.amberSoft, BoameColors.amberInk);
    case 'arrived':
      return (BoameColors.violetSoft, BoameColors.violet);
    case 'closed':
    case 'resolved':
      return (BoameColors.greenSoft, BoameColors.greenInk);
    case 'in_progress':
      return (BoameColors.amberSoft, BoameColors.amberInk);
    case 'cancelled':
      return (const Color(0xFFEEF1F5), BoameColors.muted);
    default:
      return (BoameColors.greenSoft, BoameColors.greenInk);
  }
}

(Color, Color) categoryColors(String category) {
  switch (category) {
    case 'police':
      return (BoameColors.blueSoft, const Color(0xFF1D4ED8));
    case 'ambulance':
      return (BoameColors.redSoft, BoameColors.redDeep);
    case 'fire':
      return (BoameColors.amberSoft, BoameColors.amberInk);
    default:
      return (const Color(0xFFEEF1F5), BoameColors.inkSoft);
  }
}

IconData categoryIcon(String category) {
  switch (category) {
    case 'police':
      return Icons.shield_rounded;
    case 'ambulance':
      return Icons.medical_services_rounded;
    case 'fire':
      return Icons.local_fire_department_rounded;
    default:
      return Icons.warning_amber_rounded;
  }
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({super.key, required this.category, this.size = 46});
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = categoryColors(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(categoryIcon(category), color: fg, size: size * 0.48),
    );
  }
}

// ---------------------------------------------------------------- map preview

class MapPreview extends StatelessWidget {
  const MapPreview({
    super.key,
    this.height = 200,
    this.lat,
    this.lng,
    this.accuracy,
    this.overlay,
    this.showCoordinates = true,
    this.borderRadius = 16,
  });

  final double height;
  final double? lat;
  final double? lng;
  final double? accuracy;
  final Widget? overlay;
  final bool showCoordinates;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final latitude = lat ?? 5.6037;
    final longitude = lng ?? -0.1870;
    final center = LatLng(latitude, longitude);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: center,
                initialZoom: 16,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'gh.boame.boame',
                ),
                if (accuracy != null && accuracy! > 0)
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: center,
                        radius: accuracy!,
                        useRadiusInMeter: true,
                        color: BoameColors.red.withValues(alpha: 0.12),
                        borderColor: BoameColors.red.withValues(alpha: 0.35),
                        borderStrokeWidth: 1.5,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 38,
                      height: 38,
                      child: Container(
                        decoration: BoxDecoration(
                          color: BoameColors.red,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: BoameColors.red.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (showCoordinates)
              Positioned(
                left: 12,
                bottom: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
                    '${accuracy != null && accuracy! > 0 ? '  ·  ±${accuracy!.round()}m' : ''}',
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10.5,
                      color: BoameColors.inkSoft,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            if (overlay != null) Positioned.fill(child: overlay!),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- misc

class DashedBorder extends StatelessWidget {
  const DashedBorder({
    super.key,
    required this.child,
    this.color = const Color(0xFFF0A7A8),
    this.radius = 16,
    this.dashed = true,
    this.fill,
  });

  final Widget child;
  final Color color;
  final double radius;
  final bool dashed;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedBorderPainter(
        color: color,
        radius: radius,
        dashed: dashed,
        fill: fill,
      ),
      child: child,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.color,
    required this.radius,
    required this.dashed,
    this.fill,
  });
  final Color color;
  final double radius;
  final bool dashed;
  final Color? fill;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    if (fill != null) canvas.drawRRect(rrect, Paint()..color = fill!);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if (!dashed) {
      canvas.drawRRect(rrect, paint);
      return;
    }
    final path = ui.Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + 7, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + 5;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.dashed != dashed ||
      old.fill != fill;
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.65,
        color: BoameColors.inkSoft,
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
  });
  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: BoameColors.mutedLight),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: BoameText.caption),
              const SizedBox(height: 2),
              Text(value, style: BoameText.h3.copyWith(fontSize: 14)),
            ],
          ),
        ),
      ],
    );
  }
}

void showToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            color: error ? const Color(0xFFFFB4B4) : const Color(0xFF8FE3B0),
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(message)),
        ],
      ),
      backgroundColor: error ? const Color(0xFF571515) : BoameColors.navy,
    ),
  );
}

Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(
            cancelLabel,
            style: const TextStyle(
              color: BoameColors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: destructive ? BoameColors.red : BoameColors.navy,
            minimumSize: const Size(104, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
            ),
          ),
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return result == true;
}

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        margin: const EdgeInsets.only(top: 10, bottom: 6),
        decoration: BoxDecoration(
          color: BoameColors.lineStrong,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class FormFieldLabel extends StatelessWidget {
  const FormFieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.65,
        color: BoameColors.inkSoft,
      ),
    ),
  );
}

String timeAgo(DateTime? time) {
  if (time == null) return '';
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year}';
}

String clock(DateTime? time) {
  if (time == null) return '';
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${time.hour >= 12 ? 'PM' : 'AM'}';
}

String fullDate(DateTime? time) {
  if (time == null) return '';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[time.month - 1]} ${time.day}, ${time.year}';
}
