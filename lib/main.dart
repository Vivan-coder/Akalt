import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'providers/notification_provider.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/post_screen.dart';
import 'theme/app_theme.dart';

/// Run with `--dart-define=EMULATOR_HOST=10.0.2.2` (Android emulator) or
/// `localhost` to use the local Firebase emulators instead of the live
/// project.
const _emulatorHost = String.fromEnvironment('EMULATOR_HOST');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (kDebugMode && _emulatorHost.isNotEmpty) {
    await FirebaseAuth.instance.useAuthEmulator(_emulatorHost, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(_emulatorHost, 8080);
    await FirebaseStorage.instance.useStorageEmulator(_emulatorHost, 9199);
  }

  runApp(const ProviderScope(child: AkaltApp()));
}

class AkaltApp extends ConsumerStatefulWidget {
  const AkaltApp({super.key});

  @override
  ConsumerState<AkaltApp> createState() => _AkaltAppState();
}

class _AkaltAppState extends ConsumerState<AkaltApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _subscriptions = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isEmpty) return; // Widget tests run without Firebase.
    final notifications = ref.read(notificationServiceProvider);
    _subscriptions
      ..add(notifications.openedPosts().listen(_openPost))
      ..add(
        notifications.foregroundMessages.listen((message) {
          final title = message.notification?.title;
          final videoId = message.data['videoId'];
          if (title == null) return;
          _messengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text(title),
              action: videoId is String
                  ? SnackBarAction(
                      label: 'View',
                      onPressed: () => _openPost(videoId),
                    )
                  : null,
            ),
          );
        }),
      );
  }

  Future<void> _openPost(String videoId) async {
    // On a cold start, wait for the splash screen to hand over first.
    while (mounted && SplashScreen.isShowing) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => PostScreen(videoId: videoId)),
    );
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akalt',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
    );
  }
}
