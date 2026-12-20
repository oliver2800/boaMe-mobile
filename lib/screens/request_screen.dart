import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'status_screen.dart';

class RequestScreen extends StatefulWidget {
  const RequestScreen({super.key, required this.category});
  final String category;

  @override
  State<RequestScreen> createState() => _RequestScreenState();
}

class _RequestScreenState extends State<RequestScreen> {
  final _description = TextEditingController();
  final _extra = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _attachments = [];
  final Map<String, Uint8List> _previews = {};
  final Set<String> _uploading = {};
  bool _sending = false;
  bool _shareLiveLocation = true;
  String? _reason;
  String? _error;

  static const _reasons = {
    'police': ['Theft', 'Assault', 'Suspicious activity', 'Other'],
    'ambulance': ['Medical emergency', 'Accident', 'Childbirth', 'Other'],
    'fire': ['Fire', 'Smoke', 'Explosion', 'Other'],
  };

  List<String> get _categoryReasons =>
      _reasons[widget.category] ?? _reasons['police']!;

  String get _headline {
    switch (widget.category) {
      case 'police':
        return 'Request police';
      case 'ambulance':
        return 'Request ambulance';
      case 'fire':
        return 'Request fire service';
      default:
        return 'Request help';
    }
  }

  String get _tagline {
    switch (widget.category) {
      case 'police':
        return 'Officers will come to your location';
      case 'ambulance':
        return 'Medical team dispatched to you';
      case 'fire':
        return 'Fire crew dispatched to you';
      default:
        return 'Responders will come to your location';
    }
  }

  String get _appBarTitle {
    switch (widget.category) {
      case 'police':
        return 'Police request';
      case 'ambulance':
        return 'Ambulance request';
      case 'fire':
        return 'Fire request';
      default:
        return 'Emergency request';
    }
  }

  String get _sendLabel {
    switch (widget.category) {
      case 'police':
        return 'Send police request';
      case 'ambulance':
        return 'Send ambulance request';
      case 'fire':
        return 'Send fire request';
      default:
        return 'Send emergency request';
    }
  }

  String get _extraLabel {
    switch (widget.category) {
      case 'police':
        return 'Suspect description';
      case 'ambulance':
        return 'Number of patients';
      case 'fire':
        return 'Hazard details';
      default:
        return 'Additional details';
    }
  }

  String get _extraHint {
    switch (widget.category) {
      case 'police':
        return 'Optional';
      case 'ambulance':
        return '1';
      case 'fire':
        return 'Optional';
      default:
        return 'Optional';
    }
  }

  String get _extraKey {
    switch (widget.category) {
      case 'police':
        return 'Suspect';
      case 'ambulance':
        return 'Patients';
      case 'fire':
        return 'Hazard';
      default:
        return 'Details';
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _extra.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1800,
      imageQuality: 85,
    );
    if (file == null) return;
    if (_attachments.length >= 4) {
      if (mounted) {
        showToast(context, 'You can attach up to 4 photos.', error: true);
      }
      return;
    }
    final length = await file.length();
    if (length > 8 * 1024 * 1024) {
      if (mounted) {
        showToast(context, 'Choose a file smaller than 8MB.', error: true);
      }
      return;
    }
    try {
      _previews[file.name] = await file.readAsBytes();
    } catch (_) {}
    if (mounted) setState(() => _attachments.add(file));
  }

  String _composeDescription() {
    final parts = <String>[];
    if (_reason != null && _reason != 'Other') parts.add(_reason!);
    final text = _description.text.trim();
    if (text.isNotEmpty) parts.add(text);
    final extra = _extra.text.trim();
    if (extra.isNotEmpty) parts.add('$_extraKey: $extra');
    if (parts.isEmpty) return defaultSosDescription(widget.category);
    return parts.join(' — ');
  }

  Future<void> _send() async {
    if (_sending) return;
    final state = AppScope.read(context);
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (_shareLiveLocation && state.locationApprox) {
        await state.refreshLocation(force: true);
      }
      final description = _composeDescription();
      final locationNote = _shareLiveLocation
          ? (state.locationApprox ? 'Approximate location' : 'Current GPS location')
          : 'Live location sharing turned off';
      final incident = await state.api.createIncident(
        category: widget.category,
        description: description,
        lat: state.latitude,
        lng: state.longitude,
        accuracy: state.accuracy,
        locationNote: locationNote,
        // The description and coordinates travel sealed end to end.
        envelope: await state.sealContent(
          description: description,
          locationNote: locationNote,
          lat: state.latitude,
          lng: state.longitude,
          accuracy: state.accuracy,
        ),
        clientToken: ApiClient.newClientToken(),
      );
      state.activeIncident = incident;
      for (final file in _attachments) {
        setState(() => _uploading.add(file.name));
        try {
          await state.api.uploadAttachment(incident.id, file);
        } catch (_) {
          if (mounted) {
            showToast(
              context,
              '${file.name} could not be attached.',
              error: true,
            );
          }
        }
        if (mounted) setState(() => _uploading.remove(file.name));
      }
      final fresh = await state.api.incident(incident.id);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => StatusScreen(incidentId: fresh.id, initial: fresh),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'active_incident' && e.incident != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) =>
                StatusScreen(incidentId: e.incident!.id, initial: e.incident),
          ),
        );
        return;
      }
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BoameColors.bg,
      appBar: BoameTopBar(
        title: _appBarTitle,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: pageWidth(
        context,
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
          children: [
            Row(
              children: [
                CategoryAvatar(category: widget.category, size: 54),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _headline,
                        style: BoameText.h1.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 3),
                      Text(_tagline, style: BoameText.small),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _LocationBlock(),
            const SizedBox(height: 18),
            const SectionLabel('What is happening?'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final reason in _categoryReasons)
                  GestureDetector(
                    onTap: () => setState(
                      () => _reason = _reason == reason ? null : reason,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _reason == reason
                            ? BoameColors.red
                            : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _reason == reason
                              ? BoameColors.red
                              : BoameColors.lineStrong,
                        ),
                      ),
                      child: Text(
                        reason,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _reason == reason
                              ? Colors.white
                              : BoameColors.inkSoft,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            const SectionLabel('Description'),
            const SizedBox(height: 9),
            TextField(
              controller: _description,
              minLines: 4,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Describe the situation (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 18),
            SectionLabel(_extraLabel),
            const SizedBox(height: 9),
            TextField(
              controller: _extra,
              keyboardType: widget.category == 'ambulance'
                  ? TextInputType.number
                  : TextInputType.text,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _extraHint,
                suffixIcon: _attachments.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _pick,
                        icon: const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 20,
                          color: BoameColors.red,
                        ),
                        tooltip: 'Add a photo',
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final file in _attachments)
                  Container(
                    padding: const EdgeInsets.fromLTRB(7, 4, 4, 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: BoameColors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_previews[file.name] != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: Image.memory(
                              _previews[file.name]!,
                              width: 26,
                              height: 26,
                              fit: BoxFit.cover,
                            ),
                          )
                        else
                          const Icon(
                            Icons.image_outlined,
                            size: 20,
                            color: BoameColors.muted,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          _uploading.contains(file.name)
                              ? 'Uploading…'
                              : 'Photo',
                          style: BoameText.small.copyWith(fontSize: 10.5),
                        ),
                        InkWell(
                          onTap: _sending
                              ? null
                              : () => setState(() {
                                  _attachments.remove(file);
                                  _previews.remove(file.name);
                                }),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: BoameColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                GestureDetector(
                  onTap: _sending ? null : _pick,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: BoameColors.line),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_a_photo_outlined,
                          size: 15,
                          color: BoameColors.red,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Add photo',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: BoameColors.red,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: BoameColors.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: BoameColors.blueSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.my_location_rounded,
                      size: 19,
                      color: BoameColors.blue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Share live location', style: BoameText.h3),
                        SizedBox(height: 2),
                        Text(
                          'Responders can track you in real time',
                          style: BoameText.small,
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _shareLiveLocation,
                    activeThumbColor: BoameColors.red,
                    onChanged: (value) =>
                        setState(() => _shareLiveLocation = value),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: BoameColors.redSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: BoameColors.redDeep,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            BoameButton(label: _sendLabel, loading: _sending, onPressed: _send),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Your GPS location and profile are shared with the responding agency.',
                style: BoameText.small.copyWith(fontSize: 10.5),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationBlock extends StatelessWidget {
  const _LocationBlock();

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: BoameColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: BoameColors.redSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  size: 19,
                  color: BoameColors.red,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'YOUR LOCATION',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: BoameColors.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appState.locating
                          ? 'Finding your location…'
                          : appState.locationLabel.split(' · ').first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BoameText.h3.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      appState.locationApprox
                          ? 'Approximate location'
                          : 'GPS accurate to ${appState.accuracy.round()} m',
                      style: BoameText.small.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: appState.locating
                    ? null
                    : () async {
                        await appState.refreshLocation();
                        if (context.mounted) {
                          showToast(
                            context,
                            appState.locationApprox
                                ? 'Using an approximate location.'
                                : 'Location refined.',
                          );
                        }
                      },
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                child: const Text(
                  'Refine',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: BoameColors.red,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        MapPreview(
          height: 150,
          lat: appState.latitude,
          lng: appState.longitude,
          accuracy: appState.accuracy,
          showCoordinates: false,
        ),
      ],
    );
  }
}
