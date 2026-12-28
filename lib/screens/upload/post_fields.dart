import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatting.dart';

/// Caption and price, shared by the new post and edit post forms.
class PostFields extends StatelessWidget {
  final TextEditingController caption;
  final TextEditingController price;

  const PostFields({super.key, required this.caption, required this.price});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextFormField(
          controller: caption,
          maxLength: 300,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          validator: (value) =>
              (value?.trim().isEmpty ?? true) ? 'Say what the dish is' : null,
          decoration: const InputDecoration(
            labelText: 'Dish and caption',
            hintText: 'Chicken machboos with extra daqoos',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: price,
          validator: validatePrice,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Price in BHD (optional)',
            hintText: '2.500',
          ),
        ),
      ],
    );
  }
}

/// Lets a restaurant attach an offer to a post.
class OfferFields extends StatelessWidget {
  final TextEditingController text;
  final DateTime? endsAt;
  final ValueChanged<DateTime?> onEndsAtChanged;

  const OfferFields({
    super.key,
    required this.text,
    required this.endsAt,
    required this.onEndsAtChanged,
  });

  Future<void> _pickDate(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDate: endsAt == null || endsAt!.isBefore(today) ? today : endsAt,
    );
    if (picked == null) return;
    // The offer runs until the end of the chosen day.
    onEndsAtChanged(DateTime(picked.year, picked.month, picked.day, 23, 59));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_offer, color: AppTheme.secondaryColor, size: 20),
              SizedBox(width: 8),
              Text(
                'Offer (optional)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: text,
            maxLength: 80,
            decoration: const InputDecoration(
              hintText: 'Buy one, get one free',
              fillColor: AppTheme.backgroundColor,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  endsAt == null ? 'No end date' : 'Ends ${formatDay(endsAt!)}',
                ),
              ),
              if (endsAt != null)
                IconButton(
                  tooltip: 'Remove end date',
                  icon: const Icon(Icons.clear),
                  onPressed: () => onEndsAtChanged(null),
                ),
              TextButton(
                onPressed: () => _pickDate(context),
                child: Text(endsAt == null ? 'Set end date' : 'Change'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
