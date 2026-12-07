import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/board_colors.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/cloud.dart';
import '../../data/models.dart';
import '../../data/updates.dart';
import '../update/update_card.dart';
import '../update/update_providers.dart';
import 'email_form.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  final _name = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.text = ref.read(repositoryProvider).boardName ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task, String failure) async {
    setState(() => _busy = true);
    try {
      await task();
    } on AuthFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } on Object catch (e) {
      debugPrint('$e');
      if (mounted) showMessage(context, failure);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _join(CloudUser user) => _run(() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final stats = ref.read(userDataProvider).stats;
    await ref
        .read(cloudProvider)!
        .setBoardEntry(
          BoardEntry(
            uid: user.uid,
            name: name,
            xp: stats.xp,
            streak: stats.streak,
          ),
        );
    await ref.read(repositoryProvider).setBoardName(name);
  }, 'Could not join the leaderboard.');

  Future<void> _leave(CloudUser user) => _run(() async {
    await ref.read(cloudProvider)!.removeBoardEntry(user.uid);
    await ref.read(repositoryProvider).setBoardName(null);
    _name.clear();
  }, 'Could not leave the leaderboard.');

  Future<void> _delete(CloudUser user) async {
    final ok = await confirm(
      context,
      title: 'Delete your account?',
      message:
          'Your progress, leaderboard entry and published courses are '
          'removed from the server and from this device. This cannot be '
          'undone.',
      action: 'Delete everything',
    );
    if (!ok || !mounted) return;
    String? password;
    if (user.usesPassword) {
      password = await showDialog<String>(
        context: context,
        builder: (_) => const _PasswordDialog(),
      );
      if (password == null || password.isEmpty || !mounted) return;
    }
    await _run(() async {
      await ref.read(cloudProvider)!.deleteAccount(password: password);
      await ref.read(userDataProvider.notifier).reset();
    }, 'Could not delete the account. Try again.');
  }

  bool _checking = false;
  String? _updateStatus;

  Future<void> _checkUpdate() async {
    setState(() {
      _checking = true;
      _updateStatus = null;
    });
    ref.invalidate(updateProvider);
    String message;
    try {
      final update = await ref.read(updateProvider.future);
      message = update == null
          ? 'You have the latest version.'
          : 'Version ${update.version} is ready. Press Update above.';
    } on UpdateFailure catch (e) {
      message = e.message;
    } on Object catch (e) {
      debugPrint('Update check failed: $e');
      message = 'Could not check for updates.';
    }
    if (mounted) {
      setState(() {
        _checking = false;
        _updateStatus = message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(cloudProvider);
    final user = ref.watch(authProvider).value;
    final stats = ref.watch(userDataProvider).stats;
    final sync = ref.watch(syncStateProvider);
    final joined = ref.read(repositoryProvider).boardName != null;
    final text = Theme.of(context).textTheme;
    // A sync may bring the leaderboard name from another device.
    ref.listen(syncStateProvider, (_, next) {
      if (next == SyncState.synced) {
        _name.text = ref.read(repositoryProvider).boardName ?? '';
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: PageList(
        children: [
          Text(
            '${stats.xp} XP · '
            '${stats.currentStreak(ref.watch(clockProvider)())} day streak',
          ),
          const SizedBox(height: 16),
          if (cloud == null)
            const Text(
              'Accounts are not available here. Progress is saved on '
              'this device.',
            )
          else if (user == null) ...[
            const Text('Sign in to keep your progress across devices.'),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run(
                      cloud.signInWithGoogle,
                      'Sign-in did not complete.',
                    ),
              icon: const Icon(Icons.login),
              label: const Text('Continue with Google'),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('or use your email', textAlign: TextAlign.center),
            ),
            const EmailForm(),
          ] else ...[
            Text(user.name, style: text.titleLarge),
            Text(user.email),
            Text(switch (sync) {
              SyncState.syncing => 'Syncing…',
              SyncState.synced => 'Progress is synced.',
              SyncState.failed =>
                'Sync failed. Progress is safe on this device.',
              SyncState.off => '',
            }),
            if (sync == SyncState.failed)
              TextButton(
                onPressed: () =>
                    ref.read(userDataProvider.notifier).sync(user.uid),
                child: const Text('Try sync again'),
              ),
            const Divider(height: 32),
            Text('Leaderboard', style: text.titleMedium),
            const Text(
              'Your chosen name, XP and streak are shown to everyone.',
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: 30,
              decoration: const InputDecoration(
                labelText: 'Public name',
                border: OutlineInputBorder(),
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: _busy ? null : () => _join(user),
                  child: Text(joined ? 'Update name' : 'Join'),
                ),
                if (joined)
                  TextButton(
                    onPressed: _busy ? null : () => _leave(user),
                    child: const Text('Leave'),
                  ),
              ],
            ),
            const Divider(height: 32),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _run(cloud.signOut, 'Could not sign out.'),
                  child: const Text('Sign out'),
                ),
                TextButton(
                  onPressed: _busy ? null : () => _delete(user),
                  child: const Text('Delete account'),
                ),
              ],
            ),
          ],
          const Divider(height: 32),
          Text('Board colours', style: text.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final style in BoardStyle.values)
                ChoiceChip(
                  avatar: CircleAvatar(backgroundColor: style.dark),
                  label: Text(style.label),
                  selected: ref.watch(boardStyleProvider) == style,
                  onSelected: (_) =>
                      ref.read(boardStyleProvider.notifier).set(style),
                ),
            ],
          ),
          if (ref.watch(updatesSupportedProvider)) ...[
            const Divider(height: 32),
            Text('App version $appVersion', style: text.titleMedium),
            const UpdateCard(),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _checking ? null : _checkUpdate,
                child: Text(_checking ? 'Checking…' : 'Check for updates'),
              ),
            ),
            if (_updateStatus != null) Text(_updateStatus!),
          ],
          const SizedBox(height: 24),
          TextButton(
            onPressed: () => context.go('/privacy'),
            child: const Text('Privacy and credits'),
          ),
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Enter your password'),
    content: TextField(
      controller: _password,
      obscureText: true,
      autofocus: true,
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _password.text),
        child: const Text('Delete account'),
      ),
    ],
  );
}
