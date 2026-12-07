import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/chesscom.dart';
import '../../training/engine_review.dart';
import '../../training/game_analysis.dart';
import '../../training/move_grades.dart';
import 'game_view.dart';
import 'games_providers.dart';
import 'quality_badge.dart';
import 'review_controller.dart';

class GamesScreen extends ConsumerStatefulWidget {
  const GamesScreen({super.key});

  @override
  ConsumerState<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends ConsumerState<GamesScreen> {
  static const _stale = Duration(hours: 1);

  final _handle = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _handle.text = ref.read(handleProvider) ?? '';
    // Refresh on opening if the stored games are old.
    final age =
        ref.read(clockProvider)().millisecondsSinceEpoch -
        ref.read(importedProvider).syncedAt;
    if (ref.read(handleProvider) != null && age > _stale.inMilliseconds) {
      unawaited(Future.microtask(_sync));
    }
  }

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  Future<void> _sync() async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final added = await ref.read(importedProvider.notifier).sync();
      if (mounted) {
        showMessage(
          context,
          added == 0
              ? 'No new games.'
              : '$added new ${added == 1 ? 'game' : 'games'}.',
        );
      }
    } on ImportFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      debugPrint('$e');
      if (mounted) setState(() => _error = 'Import failed. Try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  void _import() {
    final name = _handle.text.trim();
    if (!isValidHandle(name)) {
      setState(() => _error = 'Enter your Chess.com username.');
      return;
    }
    ref.read(handleProvider.notifier).set(name);
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final handle = ref.watch(handleProvider);
    // The username may arrive from another device while this is open.
    ref.listen(handleProvider, (_, next) => _handle.text = next ?? '');
    final imported = ref.watch(importedProvider);
    final reports = ref.watch(reportsProvider);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My Chess.com games')),
      body: PageList(
        children: [
          const Text(
            'Enter a Chess.com username to see how your openings are '
            'going. Only public games are read; no password is needed.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _handle,
            autocorrect: false,
            onSubmitted: (_) => _import(),
            decoration: InputDecoration(
              labelText: 'Chess.com username',
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _import,
                icon: const Icon(Icons.sync),
                label: Text(handle == null ? 'Import games' : 'Sync games'),
              ),
              if (handle != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          ref.read(handleProvider.notifier).set(null);
                          _handle.clear();
                        },
                  child: const Text('Remove'),
                ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (imported.syncedAt > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${imported.games.length} games · synced '
              '${_when(imported.syncedAt)}',
              style: text.labelMedium,
            ),
          ],
          if (imported.syncedAt > 0 && imported.games.isEmpty)
            const Text(
              'No standard games found in the last six months of play.',
            ),
          if (reports != null && reports.isNotEmpty)
            ..._analysis(reports, text),
        ],
      ),
    );
  }

  static String _when(int millis) {
    final d = DateTime.fromMillisecondsSinceEpoch(millis);
    String two(int n) => '$n'.padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} '
        '${two(d.hour)}:${two(d.minute)}';
  }

  List<Widget> _analysis(List<GameReport> reports, TextTheme text) {
    final wins = reports.where((r) => r.game.score == 1).length;
    final losses = reports.where((r) => r.game.score == 0).length;
    final reviewed = [for (final r in reports) ?r.game.accuracy];
    final slips = reports.where((r) => r.deviation != null).toList();
    final records = GameAnalyzer.records(reports);

    return [
      const Divider(height: 32),
      Text('Overview', style: text.titleLarge),
      Text(
        '$wins won · ${reports.length - wins - losses} drawn · '
        '$losses lost',
      ),
      if (reviewed.isNotEmpty)
        Text(
          'Average Chess.com accuracy '
          '${(reviewed.reduce((a, b) => a + b) / reviewed.length).toStringAsFixed(1)}'
          ' over ${reviewed.length} reviewed games',
        ),
      ..._engine(reports, text),
      const SizedBox(height: 16),
      Text('Where you left your lines', style: text.titleLarge),
      if (slips.isEmpty)
        const Text(
          'No games leave the lines you have learned. Learn more '
          'lines to have your games checked against them.',
        ),
      for (final r in slips.take(10))
        Card(
          child: ListTile(
            title: Text(
              'Move ${r.deviation!.ply ~/ 2 + 1}: you played '
              '${r.deviation!.played}, your line has '
              '${r.deviation!.expected}',
            ),
            subtitle: Text(
              '${r.deviation!.courseTitle} · vs ${r.game.opponent}',
            ),
            onTap: () => _open(r),
            trailing: IconButton(
              tooltip: 'Train this course',
              icon: const Icon(Icons.school_outlined),
              onPressed: () => context.go('/course/${r.deviation!.courseId}'),
            ),
          ),
        ),
      const SizedBox(height: 16),
      Text('Your openings', style: text.titleLarge),
      const Text('Score counts a win as 1 and a draw as half.'),
      for (final o in records.take(15))
        Card(
          child: ListTile(
            title: Text('${o.family} · ${o.white ? 'White' : 'Black'}'),
            subtitle: Text(
              '${o.games} games: ${o.wins} won, ${o.draws} '
              'drawn, ${o.losses} lost · ${(o.score * 100).round()}%',
            ),
            trailing: o.course == null
                ? null
                : TextButton(
                    onPressed: () {
                      trainFromSide(ref, o.course!.id, white: o.white);
                      context.go('/course/${o.course!.id}');
                    },
                    child: const Text('Train'),
                  ),
          ),
        ),
      const SizedBox(height: 16),
      Text('Recent games', style: text.titleLarge),
      for (final r in reports.take(30))
        ListTile(
          leading: Icon(
            r.game.score == 1
                ? Icons.add_circle
                : r.game.score == 0
                ? Icons.remove_circle
                : Icons.pause_circle,
            semanticLabel: r.game.score == 1
                ? 'Won'
                : r.game.score == 0
                ? 'Lost'
                : 'Drawn',
          ),
          title: Text('vs ${r.game.opponent} (${r.game.opponentRating})'),
          subtitle: Text('${r.opening} · ${r.game.speed}'),
          onTap: () => _open(r),
        ),
    ];
  }

  /// Stockfish over several games at once.
  List<Widget> _engine(List<GameReport> reports, TextTheme text) {
    if (!ref.watch(engineAvailableProvider)) {
      return const [
        SizedBox(height: 16),
        Text(
          'Game review with Stockfish is in the web app: '
          'learnchesstoday.web.app',
        ),
      ];
    }
    final state = ref.watch(reviewProvider);
    final recent = [for (final r in reports.take(10)) r.game];
    var analysed = 0;
    var accuracy = 0.0;
    final counts = {for (final q in MoveQuality.values) q: 0};
    for (final r in reports) {
      final review = state.reviews[r.game.url];
      if (review == null) continue;
      analysed++;
      accuracy += review.accuracy(white: r.game.white);
      final moves = gradeMoves(review, r.game.sans, bookPlies: r.bookPlies);
      for (final e in countQualities(moves, white: r.game.white).entries) {
        counts[e.key] = counts[e.key]! + e.value;
      }
    }
    final waiting = recent
        .where((g) => !state.reviews.containsKey(g.url))
        .length;
    return [
      const SizedBox(height: 16),
      Text('Stockfish analysis', style: text.titleLarge),
      if (analysed == 0)
        const Text(
          'The engine runs in your browser. Open a game to analyse '
          'it, or analyse your latest ten together.',
        )
      else ...[
        Text(
          '$analysed games analysed, estimated accuracy '
          '${(accuracy / analysed).toStringAsFixed(1)}. Your moves:',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in MoveQuality.values)
              Chip(
                avatar: QualityBadge(q),
                label: Text('${q.label} ${counts[q]}'),
              ),
          ],
        ),
      ],
      const SizedBox(height: 8),
      if (state.running != null) ...[
        LinearProgressIndicator(
          value: state.total == 0 ? null : state.done / state.total,
        ),
        Text('Analysing… ${state.queued} more waiting'),
        TextButton(
          onPressed: ref.read(reviewProvider.notifier).cancel,
          child: const Text('Stop'),
        ),
      ] else if (waiting > 0)
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => ref.read(reviewProvider.notifier).analyse(recent),
            icon: const Icon(Icons.memory),
            label: Text(
              'Analyse $waiting recent '
              '${waiting == 1 ? 'game' : 'games'}',
            ),
          ),
        ),
      if (state.error != null)
        Text(
          state.error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ];
  }

  void _open(GameReport report) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => GameView(report)));
}
