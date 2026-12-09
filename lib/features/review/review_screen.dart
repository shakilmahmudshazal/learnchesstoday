import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../chess/course.dart';
import '../../core/providers.dart';
import '../../training/modes.dart';
import '../../training/session.dart';
import '../trainer/line_runner.dart';

typedef DueLine = ({Course course, CourseLine line, bool white});

/// Learned lines whose spaced repetition date has arrived, oldest first.
List<DueLine> dueLines(List<Course> courses, UserData data, DateTime now) {
  final due = <(DateTime, DueLine)>[];
  for (final course in courses) {
    final progress = data.courses[course.id];
    if (progress == null) continue;
    final white = progress.white ?? course.playsWhite;
    for (final line in course.lines) {
      final state = progress.line(line.id);
      if (line.playableAs(white) && state.isDue(now)) {
        due.add((state.due ?? now, (course: course, line: line, white: white)));
      }
    }
  }
  due.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final d in due) d.$2];
}

class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(catalogProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Review')),
      body: courses == null
          ? const Center(child: CircularProgressIndicator())
          : _Queue(
              dueLines(
                courses,
                ref.read(userDataProvider),
                ref.read(clockProvider)(),
              ),
            ),
    );
  }
}

class _Queue extends ConsumerStatefulWidget {
  const _Queue(this.initial);
  final List<DueLine> initial;

  @override
  ConsumerState<_Queue> createState() => _QueueState();
}

class _QueueState extends ConsumerState<_Queue> {
  // Fixed on entry, so finishing a line does not reshuffle the queue.
  late final List<DueLine> _queue = widget.initial;
  int _index = 0;
  TrainingSession? _session;

  TrainingSession _create() => TrainingSession(
    line: _queue[_index].line,
    userIsWhite: _queue[_index].white,
    mode: TrainingMode.practice,
    newFrom: ref
        .read(userDataProvider)
        .course(_queue[_index].course.id)
        .newFrom(_queue[_index].line.id),
  );

  @override
  Widget build(BuildContext context) {
    if (_index >= _queue.length) {
      return Center(
        child: Text(
          _queue.isEmpty
              ? 'Nothing is due. Learn a new line or come back later.'
              : 'Review finished: ${_queue.length} done.',
        ),
      );
    }
    final item = _queue[_index];
    final session = _session ??= _create();
    return LineRunner(
      key: ValueKey(_index),
      session: session,
      intro: item.course.intro,
      header: [
        Text(item.course.title, style: Theme.of(context).textTheme.titleMedium),
        Text('Line ${_index + 1} of ${_queue.length}'),
        const SizedBox(height: 8),
      ],
      onDone: (done) {
        final id = item.course.id;
        ref
            .read(userDataProvider.notifier)
            .save(
              id,
              ref
                  .read(userDataProvider)
                  .course(id)
                  .completed(
                    done.line.id,
                    learning: false,
                    success: !done.failed,
                    mistakes: done.mistakes,
                    hints: done.hints,
                    now: ref.read(clockProvider)(),
                  ),
              points: CourseMode.practice.points,
            );
        setState(() {});
      },
      next: () => setState(() {
        _index++;
        _session = null;
      }),
      nextLabel: 'Continue',
    );
  }
}
