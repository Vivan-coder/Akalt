import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/restaurant_model.dart';
import '../../models/user_model.dart';
import '../../models/video_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/video_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import 'post_fields.dart';

const _maxPhotos = 5;
const _maxVideoBytes = 100 * 1024 * 1024; // Also enforced by storage.rules.

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key});

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _caption = TextEditingController();
  final _price = TextEditingController();
  final _tags = TextEditingController();
  final _offer = TextEditingController();
  final _picker = ImagePicker();

  /// What the user typed or picked as the restaurant.
  String _placeName = '';
  RestaurantModel? _restaurant;

  bool _isPhoto = false;
  List<XFile> _files = [];
  List<Uint8List> _previews = [];
  DateTime? _offerEndsAt;
  bool _isUploading = false;
  double _progress = 0;

  @override
  void dispose() {
    _caption.dispose();
    _price.dispose();
    _tags.dispose();
    _offer.dispose();
    super.dispose();
  }

  Future<void> _pick(Future<List<XFile>> Function() choose) async {
    try {
      final files = await choose();
      if (files.isEmpty) return;
      if (!_isPhoto && await files.first.length() > _maxVideoBytes) {
        if (mounted) showMessage(context, 'Choose a video under 100 MB');
        return;
      }
      final previews = [
        if (_isPhoto)
          for (final file in files) await file.readAsBytes(),
      ];
      if (!mounted) return;
      setState(() {
        _files = files;
        _previews = previews;
      });
    } catch (_) {
      if (mounted) showMessage(context, 'Could not open that file');
    }
  }

  void _fromGallery() => _pick(() async {
    if (_isPhoto) {
      final photos = await _picker.pickMultiImage(
        limit: _maxPhotos,
        maxWidth: 1440,
        maxHeight: 1920,
        imageQuality: 85,
      );
      // Some platforms ignore the limit.
      return photos.take(_maxPhotos).toList();
    }
    final video = await _picker.pickVideo(source: ImageSource.gallery);
    return [?video];
  });

  void _fromCamera() => _pick(() async {
    final file = _isPhoto
        ? await _picker.pickImage(
            source: ImageSource.camera,
            maxWidth: 1440,
            maxHeight: 1920,
            imageQuality: 85,
          )
        : await _picker.pickVideo(
            source: ImageSource.camera,
            maxDuration: const Duration(seconds: 60),
          );
    return [?file];
  });

  Future<void> _publish(UserModel user, RestaurantModel? ownRestaurant) async {
    if (!_formKey.currentState!.validate()) return;
    if (_files.isEmpty) {
      showMessage(
        context,
        _isPhoto ? 'Add a photo first' : 'Add a video first',
      );
      return;
    }
    final restaurant = ownRestaurant ?? _restaurant;
    final offer = ownRestaurant == null ? '' : _offer.text.trim();
    setState(() {
      _isUploading = true;
      _progress = 0;
    });
    try {
      await ref
          .read(videoServiceProvider)
          .publish(
            draft: VideoModel(
              id: '',
              mediaType: _isPhoto ? 'photo' : 'video',
              restaurantId: restaurant?.id ?? '',
              restaurantName: restaurant?.name ?? _placeName.trim(),
              dishName: _caption.text.trim(),
              userId: user.uid,
              username: user.username,
              tags: parseTags(_tags.text),
              price: double.tryParse(_price.text.trim()) ?? 0,
              offerText: offer,
              offerEndsAt: offer.isEmpty ? null : _offerEndsAt,
              createdAt: DateTime.now(),
            ),
            files: _files,
            onProgress: (progress) {
              if (mounted) setState(() => _progress = progress);
            },
          );
      ref.invalidate(homeFeedProvider);
      if (!mounted) return;
      showMessage(context, 'Posted');
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Upload failed: $e');
      if (mounted) {
        showMessage(context, 'Could not post. Check your connection.');
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userDetailsProvider).value;
    final isBusiness = user?.isBusiness ?? false;
    final ownRestaurant = isBusiness
        ? ref.watch(currentBusinessProvider).value
        : null;
    final isReady = user != null && (!isBusiness || ownRestaurant != null);
    const gap = SizedBox(height: 16);

    return PopScope(
      canPop: !_isUploading,
      child: Scaffold(
        appBar: AppBar(title: const Text('New post')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(
                        value: false,
                        icon: Icon(Icons.videocam_outlined),
                        label: Text('Video'),
                      ),
                      ButtonSegment(
                        value: true,
                        icon: Icon(Icons.photo_outlined),
                        label: Text('Photos'),
                      ),
                    ],
                    selected: {_isPhoto},
                    onSelectionChanged: _isUploading
                        ? null
                        : (values) => setState(() {
                            _isPhoto = values.first;
                            _files = [];
                            _previews = [];
                          }),
                  ),
                  gap,
                  _buildPreview(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isUploading ? null : _fromGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Gallery'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isUploading ? null : _fromCamera,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text('Camera'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  PostFields(caption: _caption, price: _price),
                  gap,
                  TextFormField(
                    controller: _tags,
                    decoration: const InputDecoration(
                      labelText: 'Tags (optional)',
                      hintText: '#burger #spicy',
                    ),
                  ),
                  gap,
                  if (isBusiness)
                    OfferFields(
                      text: _offer,
                      endsAt: _offerEndsAt,
                      onEndsAtChanged: (date) =>
                          setState(() => _offerEndsAt = date),
                    )
                  else
                    _buildRestaurantField(),
                  const SizedBox(height: 24),
                  if (_isUploading) ...[
                    LinearProgressIndicator(value: _progress),
                    const SizedBox(height: 8),
                    Text(
                      'Uploading ${(_progress * 100).round()}%',
                      textAlign: TextAlign.center,
                    ),
                    gap,
                  ],
                  BusyButton(
                    isBusy: _isUploading,
                    label: 'Post',
                    onPressed: isReady
                        ? () => _publish(user, ownRestaurant)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreview() {
    return Container(
      height: 200,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: _previews.isNotEmpty
          ? ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _previews.length,
              separatorBuilder: (_, _) => const SizedBox(width: 4),
              itemBuilder: (_, index) =>
                  Image.memory(_previews[index], height: 200, cacheHeight: 600),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _files.isNotEmpty
                      ? Icons.check_circle
                      : (_isPhoto ? Icons.photo_library : Icons.video_library),
                  size: 48,
                  color: _files.isNotEmpty
                      ? AppTheme.primaryColor
                      : Colors.white38,
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _files.isNotEmpty
                        ? _files.first.name
                        : (_isPhoto
                              ? 'Up to $_maxPhotos photos'
                              : 'One video, up to 100 MB'),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60),
                  ),
                ),
              ],
            ),
    );
  }

  /// Suggests restaurants on Akalt but accepts any name, so people can post
  /// about places that have not joined yet.
  Widget _buildRestaurantField() {
    final restaurants = ref.watch(restaurantsProvider).value ?? const [];
    return Autocomplete<RestaurantModel>(
      displayStringForOption: (restaurant) => restaurant.name,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        return restaurants.where((r) => r.name.toLowerCase().contains(query));
      },
      onSelected: (restaurant) => setState(() {
        _restaurant = restaurant;
        _placeName = restaurant.name;
      }),
      fieldViewBuilder: (_, controller, focusNode, _) => TextFormField(
        controller: controller,
        focusNode: focusNode,
        maxLength: 60,
        validator: (value) =>
            (value?.trim().isEmpty ?? true) ? 'Say where you had this' : null,
        onChanged: (text) => setState(() {
          _placeName = text;
          _restaurant = restaurants
              .where((r) => r.name.toLowerCase() == text.trim().toLowerCase())
              .firstOrNull;
        }),
        decoration: InputDecoration(
          labelText: 'Restaurant',
          counterText: '',
          prefixIcon: const Icon(Icons.store),
          suffixIcon: _restaurant == null
              ? null
              : const Icon(Icons.verified, color: AppTheme.primaryColor),
          helperText: _placeName.isNotEmpty && _restaurant == null
              ? 'Not on Akalt yet. You can still post.'
              : null,
        ),
      ),
    );
  }
}
