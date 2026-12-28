import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../theme/app_theme.dart';
import '../utils/session.dart';
import 'common.dart';

/// Shows the current picture and lets the user choose another.
class ImageField extends StatefulWidget {
  final String currentUrl;
  final String label;
  final double borderRadius;
  final ValueChanged<XFile> onPicked;

  const ImageField({
    super.key,
    required this.currentUrl,
    required this.label,
    this.borderRadius = 16,
    required this.onPicked,
  });

  @override
  State<ImageField> createState() => _ImageFieldState();
}

class _ImageFieldState extends State<ImageField> {
  Uint8List? _preview;

  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1440,
        maxHeight: 1440,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _preview = bytes);
      widget.onPicked(file);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not open that image');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasImage = _preview != null || widget.currentUrl.isNotEmpty;
    return Semantics(
      button: true,
      label: '${hasImage ? 'Change' : 'Add'} ${widget.label.toLowerCase()}',
      child: Material(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _pick,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_preview != null)
                Image.memory(_preview!, fit: BoxFit.cover)
              else if (widget.currentUrl.isNotEmpty)
                NetworkPicture(url: widget.currentUrl),
              if (hasImage) const ColoredBox(color: Colors.black38),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.add_a_photo_outlined),
                  const SizedBox(height: 4),
                  Text(widget.label),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
