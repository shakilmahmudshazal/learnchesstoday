import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/course.dart';
import '../../chess/position.dart';
import '../../core/providers.dart';
import '../trainer/board.dart';

class CatalogScreen extends ConsumerWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(coursesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Learn Chess Today')),
      body: courses.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load courses.\n$e')),
        data: (list) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Opening courses',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                for (final course in list) _CourseCard(course),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseCard extends ConsumerWidget {
  const _CourseCard(this.course);
  final Course course;

  /// The position after the first few moves of the main line.
  Position _preview() {
    final p = Position();
    for (final step in course.lines.first.moves.take(5)) {
      p.play(step.san);
    }
    return p;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider(course.id));
    final lines = course.linesFor(progress.depth ?? Depth.full);
    final learned = progress.learnedCount(lines);
    final text = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => context.go('/course/${course.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox.square(
                dimension: 112,
                child: IgnorePointer(
                  child: ChessBoard(
                    position: _preview(),
                    whiteAtBottom: course.playsWhite,
                    showCoordinates: false,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.title, style: text.titleLarge),
                    Text(
                      '${course.playsWhite ? 'White' : 'Black'} · ${course.level}',
                      style: text.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(course.summary, style: text.bodyMedium),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(value: learned / lines.length),
                    const SizedBox(height: 4),
                    Text(
                      '$learned of ${lines.length} lines learned',
                      style: text.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
