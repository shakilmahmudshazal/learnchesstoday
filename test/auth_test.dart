import 'dart:async';

import 'package:chesspro/core/providers.dart';
import 'package:chesspro/data/cloud.dart';
import 'package:chesspro/data/models.dart';
import 'package:chesspro/features/account/email_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuth implements Cloud {
  final calls = <String>[];
  AuthFailure? failure;

  Future<void> _record(String call) async {
    calls.add(call);
    if (failure != null) throw failure!;
  }

  @override
  Stream<CloudUser?> get users => Stream.value(null);

  @override
  Future<void> signInWithEmail(String email, String password) =>
      _record('signIn $email');

  @override
  Future<void> createAccount(String name, String email, String password) =>
      _record('create $name $email');

  @override
  Future<void> resetPassword(String email) => _record('reset $email');

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeAuth auth;

  Future<void> show(WidgetTester tester) async {
    auth = FakeAuth();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cloudProvider.overrideWithValue(auth)],
        child: const MaterialApp(home: Scaffold(body: EmailForm())),
      ),
    );
  }

  Future<void> enter(WidgetTester tester, String field, String text) =>
      tester.enterText(find.byKey(ValueKey(field)), text);

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('invalid input never reaches the server', (tester) async {
    await show(tester);
    await enter(tester, 'email', 'nope');
    await enter(tester, 'password', '123');
    await press(tester, 'Sign in');
    expect(find.text('Enter a valid email.'), findsOneWidget);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('signs in and shows a failure', (tester) async {
    await show(tester);
    auth.failure = const AuthFailure('That email and password do not match.');
    await enter(tester, 'email', ' a@example.com ');
    await enter(tester, 'password', 'test-only-value');
    await press(tester, 'Sign in');
    expect(auth.calls, ['signIn a@example.com']);
    expect(find.text('That email and password do not match.'), findsOneWidget);
  });

  testWidgets('creates an account with a name', (tester) async {
    await show(tester);
    await press(tester, 'Create an account');
    await enter(tester, 'name', 'Sam');
    await enter(tester, 'email', 's@example.com');
    await enter(tester, 'password', 'test-only-value');
    await press(tester, 'Create account');
    expect(auth.calls, ['create Sam s@example.com']);
  });

  testWidgets('password reset needs an email first', (tester) async {
    await show(tester);
    await press(tester, 'Forgot password?');
    expect(auth.calls, isEmpty);
    await enter(tester, 'email', 'a@example.com');
    await press(tester, 'Forgot password?');
    expect(auth.calls, ['reset a@example.com']);
  });
}
