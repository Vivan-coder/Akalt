import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/user_model.dart';
import '../../providers/user_provider.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import '../../widgets/image_field.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  final UserModel user;

  const EditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.user.username,
  );
  late final _bioController = TextEditingController(text: widget.user.bio);
  XFile? _photo;
  bool _isBusy = false;

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      final photoUrl = _photo == null
          ? null
          : await ref
                .read(storageServiceProvider)
                .uploadImage('avatars', widget.user.uid, _photo!);
      await ref
          .read(userServiceProvider)
          .updateProfile(
            widget.user.uid,
            username: _nameController.text.trim(),
            bio: _bioController.text.trim(),
            photoUrl: photoUrl,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save your profile');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: SizedBox.square(
                dimension: 120,
                child: ImageField(
                  currentUrl: widget.user.photoUrl ?? '',
                  label: 'Photo',
                  borderRadius: 60,
                  onPicked: (file) => _photo = file,
                ),
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _nameController,
              maxLength: 40,
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Enter a username' : null,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _bioController,
              maxLength: 150,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Bio'),
            ),
            const SizedBox(height: 16),
            BusyButton(isBusy: _isBusy, label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
