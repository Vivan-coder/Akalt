import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../models/restaurant_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/user_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/bahrain.dart';
import '../../utils/formatting.dart';
import '../../utils/order_links.dart';
import '../../utils/session.dart';
import '../../widgets/akalt_map.dart';
import '../../widgets/common.dart';
import '../../widgets/image_field.dart';

/// Creates a restaurant page, or edits [restaurant] when given one.
class RestaurantFormScreen extends ConsumerStatefulWidget {
  final RestaurantModel? restaurant;

  const RestaurantFormScreen({super.key, this.restaurant});

  @override
  ConsumerState<RestaurantFormScreen> createState() =>
      _RestaurantFormScreenState();
}

class _RestaurantFormScreenState extends ConsumerState<RestaurantFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final _existing = widget.restaurant;
  late final _name = TextEditingController(text: _existing?.name);
  late final _bio = TextEditingController(text: _existing?.bio);
  late final _address = TextEditingController(text: _existing?.address);
  late final _tags = TextEditingController(text: _existing?.tags.join(' '));
  late final _orderLink = TextEditingController(text: _existing?.orderLink);
  late final _whatsapp = _link('whatsapp');
  late final _talabat = _link('talabat');
  late final _instagram = _link('instagram');
  late final _website = _link('website');

  late String? _cuisine = _existing?.cuisine;
  late String _priceRange = _existing?.priceRange ?? '\$\$';
  late LatLng? _location = (_existing?.hasLocation ?? false)
      ? LatLng(_existing!.latitude, _existing.longitude)
      : null;
  XFile? _photo;
  bool _isBusy = false;

  TextEditingController _link(String key) =>
      TextEditingController(text: _existing?.referralLinks[key]);

  @override
  void dispose() {
    for (final controller in [
      _name,
      _bio,
      _address,
      _tags,
      _orderLink,
      _whatsapp,
      _talabat,
      _instagram,
      _website,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'Required' : null;

  String? _optionalLink(String? value) =>
      (value?.trim().isEmpty ?? true) || parseWebLink(value) != null
      ? null
      : 'Enter a web address, like talabat.com/bahrain/...';

  String? _optionalPhone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final isValid = text.contains('/')
        ? parseWebLink(text) != null
        : normalizePhone(text) != null;
    return isValid ? null : 'Enter a phone number, like 3300 0000';
  }

  Future<void> _pickLocation() async {
    final point = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(builder: (_) => _LocationPicker(initial: _location)),
    );
    if (point != null) setState(() => _location = point);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      showMessage(context, 'Check the highlighted fields');
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    setState(() => _isBusy = true);
    try {
      final imageUrl = _photo == null
          ? _existing?.imageUrl ?? ''
          : await ref
                .read(storageServiceProvider)
                .uploadImage('restaurants', userId, _photo!);
      final links = {
        'whatsapp': _whatsapp.text.trim(),
        'talabat': _talabat.text.trim(),
        'instagram': _instagram.text.trim(),
        'website': _website.text.trim(),
      }..removeWhere((_, value) => value.isEmpty);

      await ref
          .read(restaurantServiceProvider)
          .save(
            RestaurantModel(
              id: userId,
              name: _name.text.trim(),
              cuisine: _cuisine!,
              bio: _bio.text.trim(),
              imageUrl: imageUrl,
              address: _address.text.trim(),
              latitude: _location?.latitude ?? 0,
              longitude: _location?.longitude ?? 0,
              priceRange: _priceRange,
              tags: parseTags(_tags.text),
              orderLink: _orderLink.text.trim(),
              referralLinks: links,
            ),
            isNew: _existing == null,
          );
      if (!mounted) return;
      // A new page is shown in place by MainLayout, so there is no route to
      // close.
      if (_existing != null) Navigator.pop(context);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      child: Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _existing == null ? 'Set up your restaurant' : 'Edit restaurant',
        ),
        actions: [
          if (_existing == null)
            TextButton(
              onPressed: () => logOut(context, ref),
              child: const Text('Log out'),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 160,
                  child: ImageField(
                    currentUrl: _existing?.imageUrl ?? '',
                    label: 'Cover photo',
                    onPicked: (file) => _photo = file,
                  ),
                ),
                gap,
                TextFormField(
                  controller: _name,
                  validator: _required,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Restaurant name',
                    counterText: '',
                  ),
                ),
                gap,
                DropdownButtonFormField<String>(
                  initialValue: _cuisine,
                  validator: _required,
                  decoration: const InputDecoration(labelText: 'Cuisine'),
                  items: [
                    for (final cuisine in {
                      ...cuisines,
                      if (_existing != null) _existing.cuisine,
                    })
                      DropdownMenuItem(value: cuisine, child: Text(cuisine)),
                  ],
                  onChanged: (value) => _cuisine = value,
                ),
                gap,
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: '\$', label: Text('\$')),
                    ButtonSegment(value: '\$\$', label: Text('\$\$')),
                    ButtonSegment(value: '\$\$\$', label: Text('\$\$\$')),
                  ],
                  selected: {_priceRange},
                  onSelectionChanged: (values) =>
                      setState(() => _priceRange = values.first),
                ),
                gap,
                TextFormField(
                  controller: _bio,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'About',
                    hintText: 'What are you known for?',
                  ),
                ),
                TextFormField(
                  controller: _tags,
                  decoration: const InputDecoration(
                    labelText: 'Tags',
                    hintText: '#shawarma #latenight',
                  ),
                ),
                heading('Location'),
                TextFormField(
                  controller: _address,
                  validator: _required,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'Block 338, Adliya',
                  ),
                ),
                gap,
                OutlinedButton.icon(
                  onPressed: _pickLocation,
                  icon: Icon(
                    _location == null
                        ? Icons.add_location_alt_outlined
                        : Icons.check_circle,
                  ),
                  label: Text(
                    _location == null
                        ? 'Set location on map'
                        : 'Location set. Tap to change',
                  ),
                ),
                heading('How customers reach you'),
                TextFormField(
                  controller: _whatsapp,
                  validator: _optionalPhone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp number',
                    hintText: '3300 0000',
                  ),
                ),
                gap,
                TextFormField(
                  controller: _talabat,
                  validator: _optionalLink,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Talabat link'),
                ),
                gap,
                TextFormField(
                  controller: _orderLink,
                  validator: _optionalLink,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Your own ordering link',
                  ),
                ),
                gap,
                TextFormField(
                  controller: _instagram,
                  decoration: const InputDecoration(
                    labelText: 'Instagram',
                    hintText: '@yourrestaurant',
                  ),
                ),
                gap,
                TextFormField(
                  controller: _website,
                  validator: _optionalLink,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Website'),
                ),
                const SizedBox(height: 24),
                BusyButton(
                  isBusy: _isBusy,
                  label: _existing == null ? 'Submit for approval' : 'Save',
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationPicker extends StatefulWidget {
  final LatLng? initial;

  const _LocationPicker({this.initial});

  @override
  State<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<_LocationPicker> {
  late LatLng? _point = widget.initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tap your location'),
        actions: [
          TextButton(
            onPressed: _point == null
                ? null
                : () => Navigator.pop(context, _point),
            child: const Text('Done'),
          ),
        ],
      ),
      body: AkaltMap(
        center: widget.initial ?? bahrainCenter,
        zoom: widget.initial == null ? 11 : 16,
        onTap: (point) => setState(() => _point = point),
        markers: [
          if (_point != null)
            Marker(
              point: _point!,
              width: 48,
              height: 48,
              alignment: Alignment.topCenter,
              child: const Icon(
                Icons.location_on,
                color: AppTheme.primaryColor,
                size: 48,
              ),
            ),
        ],
      ),
    );
  }
}
