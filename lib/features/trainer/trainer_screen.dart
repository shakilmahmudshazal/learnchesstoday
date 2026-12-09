import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chess/course.dart';
import '../../core/providers.dart';
import '../../training/arena.dart';
import '../../training/modes.dart';
import '../../training/session.dart';
import 'arena_view.dart';
import 'line_runner.dart';

class TrainerScreen extends ConsumerWidget {
  const TrainerScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(courseProvider(courseId));
    final course = loaded.value;
    final depth = ref.watch(
      userDataProvider.select((d) => d.course(courseId).depth),
    );

    return Scaffold(
      appBar: AppBar(title: Text(course?.title ?? 'Course')),
      body: switch (course) {
        null when loaded.isLoading => const Center(
          child: CircularProgressIndicator(),
        ),
        null => Center(
          child: Text(
            loaded.hasError
                ? 'Could not load this course.'
                : 'Course not found.',
          ),
        ),
        _ when depth == null => _DepthPicker(course),
        _ => _Trainer(course, depth, key: ValueKey('$courseId-$depth')),
      },
    );
  }
}

class _DepthPicker extends ConsumerWidget {
  const _DepthPicker(this.course);
  final Course course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget option(Depth depth, String title, String subtitle) => Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Text('${course.linesFor(depth).length} lines'),
        onTap: () => ref
            .read(userDataProvider.notifier)
            .save(
              course.id,
              ref
                  .read(userDataProvider)
                  .course(course.id)
                  .copyWith(depth: depth),
            ),
      ),
    );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'How much do you want to learn?',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            option(Depth.essentials, 'Essentials', 'The lines to start with'),
            option(Depth.full, 'All lines', 'Every line in the course'),
          ],
        ),
      ),
    );
  }
}

class _Trainer extends ConsumerStatefulWidget {
  const _Trainer(this.course, this.depth, {super.key});
  final Course course;
  final Depth depth;

  @override
  ConsumerState<_Trainer> createState() => _TrainerState();
}

class _TrainerState extends ConsumerState<_Trainer> {
  final _random = Random();
  CourseMode _mode = CourseMode.learn;
  TrainingSession? _session;
  ArenaGame? _arena;
  int _run = 0;
  int _drillStreak = 0;

  String get _id => widget.course.id;
  bool get _white =>
      ref.read(userDataProvider).course(_id).white ?? widget.course.playsWhite;
  List<CourseLine> get _lines =>
      widget.course.linesFor(widget.depth, white: _white);

  @override
  void initState() {
    super.initState();
    _start(CourseMode.learn);
  }

  void _start(CourseMode mode, {CourseLine? line, String? previous}) {
    _mode = mode;
    _run++;
    _session = null;
    _arena = null;
    final lines = _lines;
    if (lines.isEmpty) return;
    final progress = ref.read(userDataProvider).course(_id);
    if (mode == CourseMode.arena) {
      _arena = ArenaGame(
        lines.where((l) => progress.line(l.id).learned).toList(),
        userIsWhite: _white,
      );
      return;
    }
    final chosen =
        line ??
        pickLine(
          mode,
          lines,
          progress,
          now: ref.read(clockProvider)(),
          previous: previous,
          random: _random,
        );
    var startPly = 0;
    int? endPly;
    if (mode == CourseMode.puzzles) {
      final spots = puzzlePlies(chosen, white: _white);
      startPly = spots[_random.nextInt(spots.length)];
      endPly = startPly + 1;
    }
    _session = TrainingSession(
      line: chosen,
      userIsWhite: _white,
      mode: mode.training,
      startPly: startPly,
      endPly: endPly,
      newFrom: progress.newFrom(chosen.id),
    );
  }

  void _lineDone(TrainingSession session) {
    final data = ref.read(userDataProvider);
    var progress = data.course(_id);
    final success = !session.failed;
    if (_mode != CourseMode.puzzles) {
      progress = progress.completed(
        session.line.id,
        learning: _mode == CourseMode.learn,
        success: success,
        mistakes: session.mistakes,
        hints: session.hints,
        now: ref.read(clockProvider)(),
      );
    }
    if (_mode == CourseMode.drill) {
      _drillStreak = success ? _drillStreak + 1 : 0;
      progress = progress.copyWith(
        bestDrill: max(progress.bestDrill, _drillStreak),
      );
    }
    ref
        .read(userDataProvider.notifier)
        .save(_id, progress, points: success ? _mode.points : 0);
    setState(() {});
  }

  void _arenaDone(ArenaGame game) {
    final progress = ref.read(userDataProvider).course(_id);
    ref
        .read(userDataProvider.notifier)
        .save(
          _id,
          progress.copyWith(bestArena: max(progress.bestArena, game.score)),
          points: game.score,
        );
    setState(() {});
  }

  Future<void> _chooseLine() async {
    final progress = ref.read(userDataProvider).course(_id);
    final lines = _lines;
    final chosen = await showModalBottomSheet<CourseLine>(
      context: context,
      showDragHandle: true,
      builder: (context) => ListView.builder(
        itemCount: lines.length,
        itemBuilder: (context, i) {
          final line = lines[i];
          return ListTile(
            leading: Icon(
              progress.line(line.id).learned
                  ? Icons.check_circle
                  : Icons.circle_outlined,
            ),
            title: Text('${i + 1}. ${line.name}'),
            subtitle: Text(
              line.id,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.pop(context, line),
          );
        },
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _start(CourseMode.learn, line: chosen));
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(userDataProvider.select((d) => d.course(_id)));
    final lines = _lines;
    final learned = progress.learnedCount(lines);
    final text = Theme.of(context).textTheme;
    final session = _session;

    if (lines.isEmpty) {
      return const Center(child: Text('No lines to train from this side.'));
    }

    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<Depth>(
          showSelectedIcon: false,
          segments: [
            for (final (depth, label) in const [
              (Depth.essentials, 'Essentials'),
              (Depth.full, 'All lines'),
            ])
              ButtonSegment(
                value: depth,
                label: Text(
                  '$label (${widget.course.linesFor(depth, white: _white).length})',
                ),
              ),
          ],
          selected: {widget.depth},
          onSelectionChanged: (chosen) => ref
              .read(userDataProvider.notifier)
              .save(_id, progress.copyWith(depth: chosen.single)),
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(value: learned / lines.length),
        const SizedBox(height: 4),
        Text(
          '$learned of ${lines.length} lines learned',
          style: text.labelMedium,
        ),
        const SizedBox(height: 12),
      ],
    );

    final header = <Widget>[
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final mode in CourseMode.values)
            Tooltip(
              message: learned >= mode.required(lines.length)
                  ? mode.about
                  : 'Learn ${mode.required(lines.length)} '
                        '${mode.required(lines.length) == 1 ? 'line' : 'lines'} '
                        'to unlock',
              child: ChoiceChip(
                label: Text(mode.label),
                avatar: learned >= mode.required(lines.length)
                    ? null
                    : const Icon(Icons.lock, size: 16),
                selected: _mode == mode,
                onSelected: learned >= mode.required(lines.length)
                    ? (_) => setState(() {
                        _drillStreak = 0;
                        _start(mode);
                      })
                    : null,
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      if (session != null)
        Text(
          // Other modes hide the name so it cannot give the line away.
          _mode == CourseMode.learn || session.isComplete
              ? session.line.name
              : '${_mode.label} line',
          style: text.titleMedium,
        ),
      if (_mode == CourseMode.drill)
        Text(
          'Run $_drillStreak · best ${progress.bestDrill}',
          style: text.labelMedium,
        ),
      const SizedBox(height: 8),
    ];

    if (_arena != null) {
      return ArenaView(
        key: ValueKey(_run),
        game: _arena!,
        best: progress.bestArena,
        onDone: _arenaDone,
        again: () => setState(() => _start(CourseMode.arena)),
        top: top,
        header: header,
      );
    }

    final userMoves = session!.line.moves.length ~/ 2 + 1;
    return LineRunner(
      key: ValueKey(_run),
      session: session,
      intro: widget.course.intro,
      names: ref.watch(libraryProvider).value?.names ?? const {},
      timeLimit: _mode == CourseMode.time
          ? Duration(seconds: 5 + 3 * userMoves)
          : null,
      top: top,
      header: header,
      onDone: _lineDone,
      next: () => setState(() => _start(_mode, previous: session.line.id)),
      nextLabel: _mode == CourseMode.puzzles ? 'Next puzzle' : 'Next line',
      footer: [
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.replay, size: 18),
              onPressed: () => setState(
                () => _start(
                  _mode,
                  line: _mode == CourseMode.puzzles ? null : session.line,
                ),
              ),
              label: const Text('Restart'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.format_list_numbered, size: 18),
              onPressed: _chooseLine,
              label: const Text('Choose line'),
            ),
            TextButton.icon(
              icon: const Icon(Icons.swap_vert, size: 18),
              onPressed: () {
                ref
                    .read(userDataProvider.notifier)
                    .save(_id, progress.copyWith(white: !_white));
                setState(() => _start(CourseMode.learn));
              },
              label: Text('Play as ${_white ? 'Black' : 'White'}'),
            ),
          ],
        ),
      ],
    );
  }
}
