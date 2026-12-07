import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

final leaderboardProvider = FutureProvider.autoDispose<List<BoardEntry>>(
  (ref) async => await ref.watch(cloudProvider)?.leaderboard() ?? [],
);

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(leaderboardProvider);
    final me = ref.watch(authProvider).value?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(leaderboardProvider),
            child: const Text('Could not load. Try again'),
          ),
        ),
        data: (list) => PageList(
          children: [
            const Text(
              'Joining is optional: turn it on from the Account page.',
            ),
            const SizedBox(height: 12),
            if (list.isEmpty) const Text('Nobody has joined yet.'),
            for (final (i, e) in list.indexed)
              ListTile(
                selected: e.uid == me,
                leading: Text('${i + 1}'),
                title: Text(e.name),
                subtitle: Text('Streak ${e.streak}'),
                trailing: Text('${e.xp} XP'),
              ),
          ],
        ),
      ),
    );
  }
}
