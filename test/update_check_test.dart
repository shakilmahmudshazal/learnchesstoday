import 'package:chesspro/core/providers.dart';
import 'package:chesspro/data/updates.dart';
import 'package:chesspro/features/account/account_screen.dart';
import 'package:chesspro/features/games/games_providers.dart';
import 'package:chesspro/features/update/update_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> press(WidgetTester tester, MockClient client) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        updatesSupportedProvider.overrideWithValue(true),
        httpClientProvider.overrideWithValue(client),
      ],
      child: const MaterialApp(home: AccountScreen()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Check for updates'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says when the app is up to date', (tester) async {
    await press(
      tester,
      MockClient(
        (_) async => http.Response('{"tag_name":"v$appVersion"}', 200),
      ),
    );
    expect(find.textContaining('latest version'), findsOneWidget);
  });

  testWidgets('says when the check fails', (tester) async {
    await press(tester, MockClient((_) async => http.Response('', 403)));
    expect(find.textContaining('Could not check'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
