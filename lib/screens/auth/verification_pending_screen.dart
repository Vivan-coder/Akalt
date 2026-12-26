import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/restaurant_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/session.dart';
import '../business/restaurant_form_screen.dart';

/// Shown to a restaurant until an admin approves its page.
class VerificationPendingScreen extends ConsumerWidget {
  final RestaurantModel restaurant;

  const VerificationPendingScreen({super.key, required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needsChanges = restaurant.reviewNote.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(
                  needsChanges ? Icons.edit_note : Icons.verified_user_outlined,
                  size: 96,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(height: 24),
                Text(
                  needsChanges ? 'Changes needed' : 'Verification in progress',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 12),
                Text(
                  needsChanges
                      ? restaurant.reviewNote
                      : 'Thanks for joining Akalt! We are checking the details '
                            'for ${restaurant.name}. This screen will update '
                            'as soon as you can start posting.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          RestaurantFormScreen(restaurant: restaurant),
                    ),
                  ),
                  child: Text(
                    needsChanges ? 'Update and resubmit' : 'Edit details',
                  ),
                ),
                TextButton(
                  onPressed: () => logOut(context, ref),
                  child: const Text('Log out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
