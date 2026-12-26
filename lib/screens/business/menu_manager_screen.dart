import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/menu_item_model.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/user_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';
import '../../utils/session.dart';
import '../../widgets/common.dart';
import '../../widgets/image_field.dart';
import '../profile/restaurant_profile_screen.dart';

class MenuManagerScreen extends ConsumerWidget {
  final String restaurantId;

  const MenuManagerScreen({super.key, required this.restaurantId});

  void _edit(BuildContext context, [MenuItemModel? item]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _MenuItemForm(restaurantId: restaurantId, item: item),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add item'),
      ),
      body: ref
          .watch(menuProvider(restaurantId))
          .when(
            data: (items) => items.isEmpty
                ? const EmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'Your menu is empty',
                    message: 'Add dishes so customers can see what you serve.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return MenuItemTile(
                        item: item,
                        onTap: () => _edit(context, item),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(formatPrice(item.price)),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      );
                    },
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => EmptyState.error(
              onAction: () => ref.invalidate(menuProvider(restaurantId)),
            ),
          ),
    );
  }
}

class _MenuItemForm extends ConsumerStatefulWidget {
  final String restaurantId;
  final MenuItemModel? item;

  const _MenuItemForm({required this.restaurantId, this.item});

  @override
  ConsumerState<_MenuItemForm> createState() => _MenuItemFormState();
}

class _MenuItemFormState extends ConsumerState<_MenuItemForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name);
  late final _description = TextEditingController(
    text: widget.item?.description,
  );
  late final _category = TextEditingController(text: widget.item?.category);
  late final _price = TextEditingController(
    text: widget.item?.price.toStringAsFixed(3),
  );
  late bool _isAvailable = widget.item?.isAvailable ?? true;
  XFile? _photo;
  bool _isBusy = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _category.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save. Try again.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    _run(() async {
      final imageUrl = _photo == null
          ? widget.item?.imageUrl ?? ''
          : await ref
                .read(storageServiceProvider)
                .uploadImage('menu', widget.restaurantId, _photo!);
      await ref
          .read(restaurantServiceProvider)
          .saveMenuItem(
            widget.restaurantId,
            MenuItemModel(
              id: widget.item?.id ?? '',
              name: _name.text.trim(),
              description: _description.text.trim(),
              category: _category.text.trim(),
              price: double.parse(_price.text.trim()),
              imageUrl: imageUrl,
              isAvailable: _isAvailable,
            ),
          );
    });
  }

  Future<void> _delete() async {
    final isConfirmed = await confirm(
      context,
      title: 'Delete ${widget.item!.name}?',
      message: 'It will be removed from your menu.',
      action: 'Delete',
    );
    if (!isConfirmed) return;
    await _run(
      () => ref
          .read(restaurantServiceProvider)
          .deleteMenuItem(widget.restaurantId, widget.item!.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? 'Add item' : 'Edit item'),
        actions: [
          if (widget.item != null)
            IconButton(
              tooltip: 'Delete item',
              icon: const Icon(Icons.delete_outline),
              onPressed: _isBusy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            SizedBox(
              height: 160,
              child: ImageField(
                currentUrl: widget.item?.imageUrl ?? '',
                label: 'Photo',
                onPicked: (file) => _photo = file,
              ),
            ),
            gap,
            TextFormField(
              controller: _name,
              maxLength: 80,
              validator: (value) =>
                  (value?.trim().isEmpty ?? true) ? 'Enter a name' : null,
              decoration: const InputDecoration(
                labelText: 'Name',
                counterText: '',
              ),
            ),
            gap,
            TextFormField(
              controller: _price,
              validator: (value) => validatePrice(value, isRequired: true),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Price (BHD)'),
            ),
            gap,
            TextFormField(
              controller: _category,
              decoration: const InputDecoration(
                labelText: 'Section',
                hintText: 'Starters, Mains, Drinks...',
              ),
            ),
            gap,
            TextFormField(
              controller: _description,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available'),
              value: _isAvailable,
              onChanged: (value) => setState(() => _isAvailable = value),
            ),
            gap,
            BusyButton(isBusy: _isBusy, label: 'Save', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
