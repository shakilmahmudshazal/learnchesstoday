import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chess/course.dart';
import '../../core/providers.dart';
import '../../training/session.dart';
import 'board.dart';

class TrainerScreen extends ConsumerWidget {
  const TrainerScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(coursesProvider);
    final course = courses.value?.where((c) => c.id == courseId).firstOrNull;
    final depth = ref.watch(progressProvider(courseId)).depth;

    return Scaffold(
      appBar: AppBar(title: Text(course?.title ?? 'Course')),
      body: switch (course) {
        null when courses.isLoading => const Center(
          child: CircularProgressIndicator(),
        ),
        null => const Center(child: Text('Course not found.')),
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
    void choose(Depth depth) {
      final notifier = ref.read(progressProvider(course.id).notifier);
      notifier.update(ref.read(progressProvider(course.id)).withDepth(depth));
    }

    Widget option(Depth depth, String title, String subtitle) => Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Text('${course.linesFor(depth).length} lines'),
        onTap: () => choose(depth),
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
            option(Depth.full, 'Everything', 'Every line in the course'),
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
  static const _delay = Duration(milliseconds: 500);

  late TrainingSession _session;
  Timer? _opponent;
  Timer? _flash;
  String? _wrongSquare;
  int? _reviewPly;

  List<CourseLine> get _lines => widget.course.linesFor(widget.depth);

  @override
  void initState() {
    super.initState();
    _start(TrainingMode.learn);
  }

  @override
  void dispose() {
    _opponent?.cancel();
    _flash?.cancel();
    super.dispose();
  }

  /// Learn takes the first unlearned line; practice takes the learned line
  /// practised least, avoiding an immediate repeat.
  CourseLine _pick(TrainingMode mode, String? previous) {
    final progress = ref.read(progressProvider(widget.course.id));
    if (mode == TrainingMode.learn) {
      return _lines.firstWhere(
        (l) => !progress.line(l.id).learned,
        orElse: () => _lines.first,
      );
    }
    final learned = _lines.where((l) => progress.line(l.id).learned).toList()
      ..sort(
        (a, b) => progress
            .line(a.id)
            .practiced
            .compareTo(progress.line(b.id).practiced),
      );
    return learned.firstWhere(
      (l) => l.id != previous,
      orElse: () => learned.first,
    );
  }

  void _start(TrainingMode mode, {CourseLine? line, String? previous}) {
    _opponent?.cancel();
    _wrongSquare = null;
    _reviewPly = null;
    _session = TrainingSession(
      line: line ?? _pick(mode, previous),
      userIsWhite: widget.course.playsWhite,
      mode: mode,
    );
    _scheduleOpponent();
  }

  void _scheduleOpponent() {
    if (_session.isComplete || _session.isUserTurn) return;
    _opponent = Timer(_delay, () {
      setState(_session.playOpponent);
      _afterAdvance();
    });
  }

  void _afterAdvance() {
    if (!_session.isComplete) return _scheduleOpponent();
    final id = widget.course.id;
    ref
        .read(progressProvider(id).notifier)
        .update(
          ref
              .read(progressProvider(id))
              .completed(
                _session.line.id,
                learning: _session.mode == TrainingMode.learn,
                mistakes: _session.mistakes,
              ),
        );
  }

  void _move(String from, String to) {
    final result = _session.tryMove(from, to);
    _flash?.cancel();
    setState(() => _wrongSquare = result == Attempt.wrong ? to : null);
    if (result == Attempt.correct) _afterAdvance();
    if (result == Attempt.wrong) {
      _flash = Timer(
        const Duration(milliseconds: 900),
        () => setState(() => _wrongSquare = null),
      );
    }
  }

  void _step(int delta) {
    final target = ((_reviewPly ?? _session.ply) + delta).clamp(
      0,
      _session.ply,
    );
    setState(() => _reviewPly = target == _session.ply ? null : target);
  }

  /// The note on the next move while learning, otherwise on the last one.
  String _coach() {
    final moves = _session.line.moves;
    final review = _reviewPly;
    if (review != null) {
      return review == 0
          ? widget.course.intro
          : moves[review - 1].note ?? 'Reviewing ${moves[review - 1].san}.';
    }
    if (_wrongSquare != null) return 'Not the move in this line. Try again.';
    if (_session.isComplete) {
      return _session.mistakes == 0
          ? 'Line complete with no mistakes.'
          : 'Line complete. Mistakes: ${_session.mistakes}.';
    }
    if (_session.mode == TrainingMode.learn && _session.isUserTurn) {
      final step = _session.expected!;
      final note = step.note == null ? '' : '\n${step.note}';
      return 'Play ${step.san}.$note';
    }
    if (_session.ply == 0) return widget.course.intro;
    return _session.isUserTurn ? 'Your move.' : '…';
  }

  @override
  Widget build(BuildContext context) {
    final progress = ref.watch(progressProvider(widget.course.id));
    final learned = progress.learnedCount(_lines);
    final review = _reviewPly;
    final (position, lastMove) = review == null
        ? (_session.position, _session.lastMove)
        : _session.replay(review);

    final board = ChessBoard(
      position: position,
      lastMove: lastMove,
      whiteAtBottom: widget.course.playsWhite,
      arrow: review == null ? _session.arrow : null,
      hintSquare: review == null ? _session.hintSquare : null,
      wrongSquare: _wrongSquare,
      onMove: review == null && _session.isUserTurn ? _move : null,
    );

    final text = Theme.of(context).textTheme;
    final panel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<TrainingMode>(
          segments: [
            const ButtonSegment(
              value: TrainingMode.learn,
              label: Text('Learn'),
            ),
            ButtonSegment(
              value: TrainingMode.practice,
              label: const Text('Practice'),
              icon: learned == 0 ? const Icon(Icons.lock) : null,
              enabled: learned > 0,
            ),
          ],
          selected: {_session.mode},
          onSelectionChanged: (s) => setState(() => _start(s.first)),
        ),
        const SizedBox(height: 12),
        Text(
          // Practice hides the name so it cannot give the line away.
          _session.mode == TrainingMode.learn || _session.isComplete
              ? _session.line.name
              : 'Practice line',
          style: text.titleMedium,
        ),
        Text(
          '$learned of ${_lines.length} lines learned',
          style: text.labelMedium,
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(_coach(), style: text.bodyLarge),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: (review ?? _session.ply) > 0 ? () => _step(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Forward',
              onPressed: review == null ? null : () => _step(1),
              icon: const Icon(Icons.chevron_right),
            ),
            const Spacer(),
            if (_session.mode == TrainingMode.practice)
              TextButton.icon(
                onPressed: _session.isUserTurn && review == null
                    ? () => setState(_session.hint)
                    : null,
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Hint'),
              ),
            TextButton(
              onPressed: () =>
                  setState(() => _start(_session.mode, line: _session.line)),
              child: const Text('Restart'),
            ),
          ],
        ),
        if (_session.isComplete)
          FilledButton(
            onPressed: () => setState(
              () => _start(_session.mode, previous: _session.line.id),
            ),
            child: const Text('Next line'),
          ),
        TextButton(
          onPressed: () {
            final id = widget.course.id;
            ref
                .read(progressProvider(id).notifier)
                .update(
                  progress.withDepth(
                    widget.depth == Depth.full ? Depth.essentials : Depth.full,
                  ),
                );
          },
          child: Text(
            widget.depth == Depth.full
                ? 'Switch to Essentials'
                : 'Switch to all lines',
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 760) {
          final side = math.max(
            240.0,
            math.min(box.maxHeight - 32, box.maxWidth - 392),
          );
          return Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: SizedBox.square(dimension: side, child: board),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 336,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: panel,
                  ),
                ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(children: [board, const SizedBox(height: 12), panel]),
        );
      },
    );
  }
}
