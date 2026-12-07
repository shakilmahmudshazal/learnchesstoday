import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/updates.dart';
import '../games/games_providers.dart';

/// Only the sideloaded Android app updates itself; the web app is always
/// current.
final updatesSupportedProvider = Provider<bool>(
  (ref) => !kIsWeb && Platform.isAndroid,
);

/// Null when up to date or where updating does not apply.
final updateProvider = FutureProvider<AppUpdate?>((ref) async {
  if (!ref.watch(updatesSupportedProvider)) return null;
  return checkForUpdate(ref.watch(httpClientProvider));
});

const _channel = MethodChannel('updates');

/// Downloads the update and opens Android's installer.
Future<void> installUpdate(
  WidgetRef ref,
  AppUpdate update, {
  void Function(double fraction)? onProgress,
}) async {
  final folder = await _channel.invokeMethod<String>('folder');
  await downloadUpdate(
    ref.read(httpClientProvider),
    update,
    folder!,
    onProgress: onProgress,
  );
  try {
    await _channel.invokeMethod<void>('install', apkName);
  } on PlatformException {
    throw const UpdateFailure('Could not open the installer.');
  }
}
