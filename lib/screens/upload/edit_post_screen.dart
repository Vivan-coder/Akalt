import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/video_model.dart';
import '../../providers/video_provider.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import 'post_fields.dart';

class EditPostScreen extends ConsumerStatefulWidget {
  final VideoModel video;

  const EditPostScreen({super.key, required this.video});

  @override
  ConsumerState<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends ConsumerState<EditPostScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _caption = TextEditingController(text: widget.video.dishName);
  late final _price = TextEditingController(
    text: widget.video.price > 0 ? widget.video.price.toStringAsFixed(3) : '',
  );
  late final _offer = TextEditingController(text: widget.video.offerText);
  late DateTime? _offerEndsAt = widget.video.offerEndsAt?.toLocal();
  bool _isBusy = false;

  @override
  void dispose() {
    _caption.dispose();
    _price.dispose();
    _offer.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      final offer = _offer.text.trim();
      await ref
          .read(videoServiceProvider)
          .updatePost(
            widget.video.id,
            dishName: _caption.text.trim(),
            price: double.tryParse(_price.text.trim()) ?? 0,
            offerText: offer,
            offerEndsAt: offer.isEmpty ? null : _offerEndsAt,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit post')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            PostFields(caption: _caption, price: _price),
            if (widget.video.isOfficial) ...[
              const SizedBox(height: 16),
              OfferFields(
                text: _offer,
                endsAt: _offerEndsAt,
                onEndsAtChanged: (date) => setState(() => _offerEndsAt = date),
              ),
            ],
            const SizedBox(height: 24),
            BusyButton(isBusy: _isBusy, label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
