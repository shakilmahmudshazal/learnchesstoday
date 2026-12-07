import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app.dart';
import 'core/firebase_options.dart';
import 'core/providers.dart';
import 'data/cloud.dart';
import 'data/firebase_cloud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Web and Android are registered. If the server cannot be reached the app
  // still works, with progress kept on the device.
  final options = kIsWeb
      ? webFirebaseOptions
      : defaultTargetPlatform == TargetPlatform.android
      ? androidFirebaseOptions
      : null;
  Cloud? cloud;
  if (options != null) {
    try {
      await Firebase.initializeApp(options: options);
      cloud = FirebaseCloud();
    } on Object catch (e) {
      debugPrint('Firebase unavailable: $e');
    }
  }

  runApp(
    ProviderScope(
      // Screens offer their own "try again"; no silent retries.
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        cloudProvider.overrideWithValue(cloud),
      ],
      child: const ChessProApp(),
    ),
  );
}
