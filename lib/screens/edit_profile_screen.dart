import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _nationalId = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _uploadingPhoto = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = AppScope.read(context).user;
    _first.text = user?.firstName ?? '';
    _last.text = user?.lastName ?? '';
    _email.text = user?.email ?? '';
    _phone.text = user?.phone ?? '';
    _nationalId.text = user?.nationalId ?? '';
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _phone, _nationalId]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final state = AppScope.read(context);
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      imageQuality: 88,
    );
    if (file == null) return;
    setState(() => _uploadingPhoto = true);
    try {
      await state.uploadProfilePhoto(file);
      if (!mounted) return;
      showToast(context, 'Profile photo updated.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await AppScope.read(context).updateProfile(
        firstName: _first.text.trim(),
        lastName: _last.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        nationalId: _nationalId.text.trim(),
      );
      if (!mounted) return;
      showToast(context, 'Profile updated.');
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
    final state = AppScope.of(context);
    return Scaffold(
      backgroundColor: BoameColors.bg,
      appBar: BoameTopBar(
        title: 'Edit Profile',
        onBack: () => Navigator.of(context).maybePop(),
        bottomBorder: true,
      ),
      body: pageWidth(
        context,
        Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
            children: [
              Center(
                child: GestureDetector(
                  onTap: _uploadingPhoto ? null : _pickPhoto,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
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
                          borderRadius: BorderRadius.circular(24),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _photo(state),
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: BoameColors.line),
                          ),
                          child: const Icon(
                            Icons.photo_camera_outlined,
                            size: 16,
                            color: BoameColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: TextButton(
                  onPressed: _uploadingPhoto ? null : _pickPhoto,
                  child: const Text(
                    'Change profile photo',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: BoameColors.red,
                    ),
                  ),
                ),
              ),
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormFieldLabel('First Name'),
                        TextFormField(
                          controller: _first,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'First name',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FormFieldLabel('Last Name'),
                        TextFormField(
                          controller: _last,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            hintText: 'Last name',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Email Address'),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(hintText: 'name@example.com'),
                validator: (v) => (v == null || !v.contains('@'))
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('Phone Number'),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(hintText: '+233 24 000 0000'),
                validator: (v) => (v == null || v.trim().length < 7)
                    ? 'Enter a valid phone number.'
                    : null,
              ),
              const SizedBox(height: 17),
              const FormFieldLabel('National ID (Ghana Card)'),
              TextFormField(
                controller: _nationalId,
                decoration: const InputDecoration(hintText: 'GHA-000000000-0'),
              ),
              const SizedBox(height: 26),
              BoameButton(
                label: 'Save changes',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photo(AppState state) {
    final token = state.api.token;
    final path = state.user?.profilePhotoPath ?? '';
    if (path.isNotEmpty && token != null) {
      return Image.network(
        '${state.api.baseUrl}/api/auth/profile-photo',
        headers: {'Authorization': 'Bearer $token'},
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            _initials(user: state.user),
      );
    }
    return _initials(user: state.user);
  }

  Widget _initials({required dynamic user}) {
    return Center(
      child: Text(
        user?.initials ?? 'B',
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 29,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }
}
