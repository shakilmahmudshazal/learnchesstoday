import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/cloud.dart';

/// Sign in or create an account with an email address and password.
class EmailForm extends ConsumerStatefulWidget {
  const EmailForm({super.key});

  @override
  ConsumerState<EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends ConsumerState<EmailForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(Cloud cloud) task) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task(ref.read(cloudProvider)!);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    }
    // Signing in removes this form, so it may be gone by now.
    if (mounted) setState(() => _busy = false);
  }

  void _submit() {
    if (_busy || !_form.currentState!.validate()) return;
    final email = _email.text.trim();
    _run(
      (cloud) => _creating
          ? cloud.createAccount(_name.text.trim(), email, _password.text)
          : cloud.signInWithEmail(email, _password.text),
    );
  }

  static bool _looksLikeEmail(String? v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '');

  void _reset() {
    final email = _email.text.trim();
    if (!_looksLikeEmail(email)) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    _run((cloud) async {
      await cloud.resetPassword(email);
      if (mounted) {
        showMessage(
          context,
          'If there is an account for that address, a reset link was sent.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_creating) ...[
            TextFormField(
              key: const ValueKey('name'),
              controller: _name,
              maxLength: 30,
              autofillHints: const [AutofillHints.givenName],
              decoration: const InputDecoration(
                labelText: 'First name',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v?.trim().isEmpty ?? true) ? 'Enter a name.' : null,
            ),
            const SizedBox(height: 8),
          ],
          TextFormField(
            key: const ValueKey('email'),
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                _looksLikeEmail(v) ? null : 'Enter a valid email.',
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const ValueKey('password'),
            controller: _password,
            obscureText: true,
            autofillHints: [
              _creating ? AutofillHints.newPassword : AutofillHints.password,
            ],
            decoration: const InputDecoration(
              labelText: 'Password',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v?.length ?? 0) < 6 ? 'Use at least 6 characters.' : null,
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_creating ? 'Create account' : 'Sign in'),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => setState(() {
                  _creating = !_creating;
                  _error = null;
                }),
                child: Text(
                  _creating ? 'I already have an account' : 'Create an account',
                ),
              ),
              if (!_creating)
                TextButton(
                  onPressed: _busy ? null : _reset,
                  child: const Text('Forgot password?'),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
