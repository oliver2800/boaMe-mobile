import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/models.dart';
import '../core/sos_pattern.dart';
import '../core/theme.dart';
import '../core/volume_keys.dart';
import '../widgets/ui.dart';

class SafetyScreen extends StatefulWidget {
  const SafetyScreen({super.key});

  @override
  State<SafetyScreen> createState() => _SafetyScreenState();
}

class _SafetyScreenState extends State<SafetyScreen> {
  static const _contactsKey = 'boame_emergency_contacts';
  static const _categories = ['police', 'ambulance', 'fire', 'other'];

  final List<_EmergencyContact> _contacts = [];
  final List<String> _testSequence = [];
  String? _testMatched;
  bool _testCancelled = false;
  late final SosPatternMatcher _testMatcher;
  bool _contactsLoaded = false;

  @override
  void initState() {
    super.initState();
    _testMatcher = SosPatternMatcher(
      patterns: const {},
      onMatch: (category) {
        if (!mounted) return;
        setState(() {
          _testMatched = category;
          _testCancelled = false;
          _testSequence
            ..clear()
            ..addAll(_testMatcher.sequence);
        });
      },
      onCancel: () {
        if (!mounted) return;
        setState(() {
          _testCancelled = true;
          _testMatched = null;
          _testSequence.clear();
        });
      },
      onProgress: (sequence, _) {
        if (!mounted) return;
        setState(() {
          _testSequence
            ..clear()
            ..addAll(sequence);
          _testCancelled = false;
          _testMatched = null;
        });
      },
    );
    _loadContacts();
  }

  @override
  void dispose() {
    _testMatcher.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_contactsKey);
    final contacts = <_EmergencyContact>[];
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        for (final item in list) {
          final map = Map<String, dynamic>.from(item as Map);
          contacts.add(
            _EmergencyContact(
              name: map['name']?.toString() ?? '',
              phone: map['phone']?.toString() ?? '',
            ),
          );
        }
      } catch (_) {}
    }
    if (contacts.isEmpty) {
      contacts.addAll(const [
        _EmergencyContact(name: 'Ama Asante', phone: '+233 24 123 4567'),
        _EmergencyContact(name: 'Kofi Mensah', phone: '+233 50 765 4321'),
      ]);
    }
    if (!mounted) return;
    setState(() {
      _contacts
        ..clear()
        ..addAll(contacts);
      _contactsLoaded = true;
    });
  }

  Future<void> _saveContacts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _contactsKey,
      jsonEncode(_contacts.map((c) => c.toJson()).toList()),
    );
  }

  void _testPress(String direction) {
    final state = AppScope.read(context);
    _testMatcher.patterns = state.patterns;
    _testMatcher.press(direction);
  }

  void _resetTest() {
    _testMatcher.reset();
    setState(() {
      _testSequence.clear();
      _testMatched = null;
      _testCancelled = false;
    });
  }

  Future<void> _addContact() async {
    final contact = await showDialog<_EmergencyContact>(
      context: context,
      builder: (_) => const _AddContactDialog(),
    );
    if (contact == null) return;
    setState(() => _contacts.add(contact));
    await _saveContacts();
    if (mounted) {
      showToast(context, '${contact.name} added to emergency contacts.');
    }
  }

  Future<void> _removeContact(_EmergencyContact contact) async {
    final ok = await showConfirm(
      context,
      title: 'Remove ${contact.name}?',
      message: 'They will no longer appear as an emergency contact.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    setState(() => _contacts.remove(contact));
    await _saveContacts();
  }

  Future<void> _call(String number) async {
    final uri = Uri.parse('tel:${number.replaceAll(' ', '')}');
    if (!await launchUrl(uri) && mounted) {
      showToast(context, 'Dial $number on your phone.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;
    return Container(
      color: BoameColors.bg,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const SafeArea(
              bottom: false,
              child: SizedBox(
                height: 58,
                child: Center(
                  child: Text(
                    'Safety & SOS',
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
            ),
          ),
          const Divider(height: 1, color: BoameColors.line),
          Expanded(
            child: pageWidth(
              context,
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 34),
                children: [
                  // ------------------------------------------ volume SOS pattern
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoameColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: BoameColors.redSoft,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.volume_up_rounded,
                                size: 21,
                                color: BoameColors.red,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Volume-key SOS pattern',
                                    style: BoameText.h3,
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Press the keys in this exact order. An extra press cancels the alert.',
                                    style: BoameText.small,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        for (var i = 0; i < _categories.length; i++) ...[
                          _PatternRow(
                            category: _categories[i],
                            sequence:
                                state.patterns[_categories[i]] ?? const [],
                            onEdit: () => _editPattern(context, _categories[i]),
                          ),
                          if (i != _categories.length - 1)
                            const Divider(
                              height: 1,
                              color: BoameColors.line,
                              indent: 44,
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ------------------------------------------------ training mode
                  _SettingCard(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF5D9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.science_outlined,
                              size: 20,
                              color: Color(0xFF8A6100),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Training mode', style: BoameText.h3),
                                SizedBox(height: 2),
                                Text(
                                  'Alerts are labelled TEST and never sent to a live agency.',
                                  style: BoameText.small,
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: state.trainingMode,
                            activeThumbColor: BoameColors.red,
                            onChanged: (value) async {
                              await state.setTrainingMode(value);
                              if (context.mounted) {
                                showToast(
                                  context,
                                  value
                                      ? 'Training mode on. Alerts are labelled tests.'
                                      : 'Training mode off. Live demo routing restored.',
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // ------------------------------------------------- notifications
                  _SettingCard(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: BoameColors.blueSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              size: 20,
                              color: BoameColors.blue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Notifications', style: BoameText.h3),
                                SizedBox(height: 2),
                                Text(
                                  'Choose how BoaMe keeps you updated.',
                                  style: BoameText.small,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (final entry in [
                        ('push', 'Push notifications'),
                        ('sms', 'SMS updates'),
                        ('sound', 'Sound alerts'),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  entry.$2,
                                  style: BoameText.body.copyWith(
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: state.notifications[entry.$1] ?? false,
                                activeThumbColor: BoameColors.red,
                                onChanged: (value) =>
                                    state.setNotification(entry.$1, value),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // ------------------------------------------- emergency contacts
                  Row(
                    children: [
                      const SectionLabel('Emergency contacts'),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _addContact,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 30),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        icon: const Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: BoameColors.red,
                        ),
                        label: const Text(
                          'Add',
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
                  const SizedBox(height: 8),
                  if (!_contactsLoaded)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: CircularProgressIndicator(
                          color: BoameColors.red,
                          strokeWidth: 2.4,
                        ),
                      ),
                    )
                  else
                    for (final contact in _contacts) ...[
                      _ContactTile(
                        contact: contact,
                        onCall: () => _call(contact.phone),
                        onRemove: () => _removeContact(contact),
                      ),
                      const SizedBox(height: 8),
                    ],
                  if (_contactsLoaded && _contacts.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: BoameColors.line),
                      ),
                      child: const Text(
                        'No emergency contacts yet. Add someone you trust.',
                        style: BoameText.small,
                      ),
                    ),
                  const SizedBox(height: 22),

                  // ------------------------------------------------- emergency lines
                  const SectionLabel('Emergency lines'),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: BoameColors.line),
                    ),
                    child: Column(
                      children: [
                        _CallRow(
                          label: 'National emergency',
                          number: '112',
                          icon: Icons.emergency_rounded,
                        ),
                        const Divider(
                          height: 1,
                          color: BoameColors.line,
                          indent: 52,
                        ),
                        _CallRow(
                          label: 'Ghana Police Service',
                          number: '191',
                          icon: Icons.shield_outlined,
                        ),
                        const Divider(
                          height: 1,
                          color: BoameColors.line,
                          indent: 52,
                        ),
                        _CallRow(
                          label: 'Ghana Fire Service',
                          number: '192',
                          icon: Icons.local_fire_department_outlined,
                        ),
                        const Divider(
                          height: 1,
                          color: BoameColors.line,
                          indent: 52,
                        ),
                        _CallRow(
                          label: 'National Ambulance',
                          number: '193',
                          icon: Icons.medical_services_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // --------------------------------------------------- test pattern
                  Row(
                    children: [
                      const SectionLabel('Try a pattern'),
                      const Spacer(),
                      TextButton(
                        onPressed: _resetTest,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 30),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                        ),
                        child: const Text(
                          'Clear',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: BoameColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _TestPatternCard(
                    sequence: _testSequence,
                    matched: _testMatched,
                    cancelled: _testCancelled,
                    onUp: () => _testPress('up'),
                    onDown: () => _testPress('down'),
                  ),
                  const SizedBox(height: 22),

                  // ------------------------------------------ background detection
                  if (isAndroid) ...[
                    const SectionLabel('Background detection'),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: BoameColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Volume keys work while BoaMe is open. To detect them on the lock screen or while another app is open, enable the BoaMe accessibility service.',
                            style: BoameText.small,
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await VolumeKeyService.openAccessibilitySettings();
                              },
                              icon: const Icon(
                                Icons.accessibility_new_rounded,
                                size: 18,
                              ),
                              label: const Text('Enable background volume SOS'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FutureBuilder<bool>(
                            future:
                                VolumeKeyService.isAccessibilityServiceEnabled(),
                            builder: (context, snapshot) {
                              final enabled = snapshot.data ?? false;
                              return Text(
                                enabled
                                    ? 'Background volume-key SOS is enabled.'
                                    : 'Not enabled yet. Turn on BoaMe in Accessibility settings.',
                                style: BoameText.small.copyWith(
                                  color: enabled
                                      ? BoameColors.green
                                      : BoameColors.muted,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editPattern(BuildContext context, String category) async {
    final state = AppScope.read(context);
    final sequence = await showDialog<List<String>>(
      context: context,
      builder: (_) => _PatternEditorDialog(
        category: category,
        initial: state.patterns[category] ?? const [],
      ),
    );
    if (sequence != null && sequence.length >= 3) {
      await state.setPattern(category, sequence);
      if (context.mounted) {
        showToast(context, '${categoryLabel(category)} pattern updated.');
      }
    }
  }
}

class _EmergencyContact {
  const _EmergencyContact({required this.name, required this.phone});
  final String name;
  final String phone;

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone};
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: BoameColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _PatternRow extends StatelessWidget {
  const _PatternRow({
    required this.category,
    required this.sequence,
    required this.onEdit,
  });
  final String category;
  final List<String> sequence;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(
              categoryIcon(category),
              size: 18,
              color: categoryColors(category).$2,
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 82,
              child: Text(
                category == 'other' ? 'General' : categoryLabel(category),
                style: BoameText.h3.copyWith(fontSize: 12.5),
              ),
            ),
            Expanded(
              child: Wrap(
                spacing: 5,
                children: [
                  for (final step in sequence) _ArrowChip(direction: step),
                ],
              ),
            ),
            Text(
              'Edit',
              style: BoameText.small.copyWith(
                color: BoameColors.red,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TestPatternCard extends StatelessWidget {
  const _TestPatternCard({
    required this.sequence,
    required this.matched,
    required this.cancelled,
    required this.onUp,
    required this.onDown,
  });
  final List<String> sequence;
  final String? matched;
  final bool cancelled;
  final VoidCallback onUp;
  final VoidCallback onDown;

  @override
  Widget build(BuildContext context) {
    final recognised = matched != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: recognised ? BoameColors.greenSoft : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: recognised ? const Color(0xFFB9E5C8) : BoameColors.line,
        ),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 42,
            child: recognised
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 20,
                        color: BoameColors.green,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '${categoryLabel(matched!)} pattern recognised',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: BoameColors.greenInk,
                          ),
                        ),
                      ),
                    ],
                  )
                : cancelled
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cancel_outlined,
                        size: 19,
                        color: BoameColors.red,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Pattern cancelled — extra press detected',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: BoameColors.redDeep,
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: sequence.isEmpty
                          ? [
                              const Text(
                                'Press Up or Down to test your pattern',
                                style: BoameText.small,
                              ),
                            ]
                          : [
                              for (final step in sequence)
                                _ArrowChip(direction: step, large: true),
                            ],
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _VolumeButton(
                  label: 'Volume Up',
                  icon: Icons.keyboard_arrow_up_rounded,
                  onTap: onUp,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _VolumeButton(
                  label: 'Volume Down',
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: onDown,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Test only — this does not send an alert. A fourth press cancels recognition.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10,
              height: 1.4,
              color: BoameColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.contact,
    required this.onCall,
    required this.onRemove,
  });
  final _EmergencyContact contact;
  final VoidCallback onCall;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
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
              color: BoameColors.redSoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 19,
              color: BoameColors.red,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contact.name,
                  style: BoameText.h3.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 1),
                Text(contact.phone, style: BoameText.small),
              ],
            ),
          ),
          IconButton(
            onPressed: onCall,
            tooltip: 'Call ${contact.name}',
            icon: const Icon(
              Icons.phone_outlined,
              size: 19,
              color: BoameColors.green,
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove ${contact.name}',
            icon: const Icon(
              Icons.close_rounded,
              size: 17,
              color: BoameColors.mutedLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddContactDialog extends StatefulWidget {
  const _AddContactDialog();

  @override
  State<_AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends State<_AddContactDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }
    if (phone.replaceAll(RegExp(r'[^0-9+]'), '').length < 7) {
      setState(() => _error = 'Enter a valid phone number.');
      return;
    }
    Navigator.pop(context, _EmergencyContact(name: name, phone: phone));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add emergency contact'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FormFieldLabel('Name'),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Full name'),
            ),
            const SizedBox(height: 12),
            const FormFieldLabel('Phone number'),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: '+233 24 000 0000'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: BoameColors.redDeep,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: BoameColors.muted),
          ),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(backgroundColor: BoameColors.red),
          child: const Text('Add contact'),
        ),
      ],
    );
  }
}

class _ArrowChip extends StatelessWidget {
  const _ArrowChip({required this.direction, this.large = false});
  final String direction;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 9 : 6,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: BoameColors.bgDeep,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(
        direction == 'up'
            ? Icons.arrow_upward_rounded
            : Icons.arrow_downward_rounded,
        size: large ? 17 : 13,
        color: BoameColors.inkSoft,
      ),
    );
  }
}

class _VolumeButton extends StatelessWidget {
  const _VolumeButton({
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
      height: 62,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 22, color: BoameColors.inkSoft),
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: BoameColors.inkSoft,
          ),
        ),
        style: OutlinedButton.styleFrom(
          backgroundColor: BoameColors.bg,
          side: const BorderSide(color: BoameColors.lineStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }
}

class _CallRow extends StatelessWidget {
  const _CallRow({
    required this.label,
    required this.number,
    required this.icon,
  });
  final String label;
  final String number;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () async {
        if (!await launchUrl(Uri.parse('tel:$number')) && context.mounted) {
          showToast(context, 'Dial $number on your phone.', error: true);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: BoameColors.redSoft,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: BoameColors.red),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: BoameText.h3.copyWith(fontSize: 13.5)),
            ),
            Text(
              number,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: BoameColors.red,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.phone_outlined,
              size: 15,
              color: BoameColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternEditorDialog extends StatefulWidget {
  const _PatternEditorDialog({required this.category, required this.initial});
  final String category;
  final List<String> initial;

  @override
  State<_PatternEditorDialog> createState() => _PatternEditorDialogState();
}

class _PatternEditorDialogState extends State<_PatternEditorDialog> {
  late final List<String> _sequence = [...widget.initial];

  void _add(String direction) {
    if (_sequence.length >= 4) return;
    setState(() => _sequence.add(direction));
  }

  @override
  Widget build(BuildContext context) {
    final preview = _sequence.isEmpty
        ? 'No keys recorded'
        : _sequence.map((e) => e == 'up' ? 'up' : 'down').join(' · ');
    return AlertDialog(
      title: const Text('SOS pattern'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${categoryLabel(widget.category)} · Use 3 to 4 presses.',
            style: BoameText.bodyMuted,
          ),
          const SizedBox(height: 12),
          Text('Demo pattern: $preview.', style: BoameText.small),
          const SizedBox(height: 14),
          Container(
            height: 64,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: BoameColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 8,
              children: _sequence.isEmpty
                  ? [const Text('No keys recorded', style: BoameText.small)]
                  : [
                      for (final step in _sequence)
                        _ArrowChip(direction: step, large: true),
                    ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sequence.length >= 4 ? null : () => _add('up'),
                  icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                  label: const Text('Up'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sequence.length >= 4 ? null : () => _add('down'),
                  icon: const Icon(Icons.arrow_downward_rounded, size: 17),
                  label: const Text('Down'),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(() => _sequence.clear()),
              child: const Text(
                'Clear',
                style: TextStyle(color: BoameColors.muted, fontSize: 12),
              ),
            ),
          ),
          const Text(
            'A press after the full pattern cancels the alert.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              height: 1.4,
              color: BoameColors.muted,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'Cancel',
            style: TextStyle(color: BoameColors.muted),
          ),
        ),
        FilledButton(
          onPressed: _sequence.length < 3
              ? null
              : () => Navigator.pop(context, _sequence),
          style: FilledButton.styleFrom(backgroundColor: BoameColors.red),
          child: const Text('Save pattern'),
        ),
      ],
    );
  }
}
