import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/course.dart';
import '../../chess/notation.dart';
import '../../chess/position.dart';
import '../../core/open_url.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../data/catalog.dart';
import '../review/review_screen.dart';
import '../trainer/board.dart';
import '../update/update_card.dart';
import 'filters.dart';
import 'move_search.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  final _search = TextEditingController();
  bool? _white;
  CourseSource? _source;
  String? _level;
  bool _started = false;
  List<String> _moves = const [];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => FilterChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => setState(onTap),
  );

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(catalogProvider);
    final data = ref.watch(userDataProvider);
    final now = ref.watch(clockProvider)();
    final streak = data.stats.currentStreak(now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Learn Chess Today'),
        actions: [
          Tooltip(
            message: 'Daily streak',
            child: Row(
              children: [
                const Icon(Icons.local_fire_department, size: 20),
                Text(' $streak'),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Leaderboard',
            onPressed: () => context.go('/leaderboard'),
            icon: const Icon(Icons.emoji_events_outlined),
          ),
          IconButton(
            tooltip: 'Account',
            onPressed: () => context.go('/account'),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: courses.when(
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load courses.\n$e')),
        data: (all) {
          var shown = filterCourses(
            all,
            query: _search.text,
            white: _white,
            source: _source,
            level: _level,
            moves: _moves,
          );
          if (_started) {
            shown = [
              for (final c in shown)
                if (data.course(c.id).lines.isNotEmpty) c,
            ];
          }
          final due = dueLines(all, data, now).length;
          final lineCount = all.fold(0, (n, c) => n + c.lines.length);
          final header = <Widget>[
            Text(
              'Opening courses',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(
              '${all.length} courses · $lineCount lines · '
              '${data.stats.xp} XP',
            ),
            const SizedBox(height: 12),
            const UpdateCard(),
            if (due > 0)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.replay),
                  title: Text('$due ${due == 1 ? 'line' : 'lines'} to review'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/review'),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => context.go('/games'),
                  icon: const Icon(Icons.query_stats),
                  label: const Text('My Chess.com games'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/create'),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Create a course'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.go('/community'),
                  icon: const Icon(Icons.public),
                  label: const Text('Community courses'),
                ),
                if (kIsWeb)
                  OutlinedButton.icon(
                    onPressed: () => openUrl(apkUrl),
                    icon: const Icon(Icons.android),
                    label: const Text('Download Android app (APK)'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search openings',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: 'Search by moves',
                  icon: const Icon(Icons.grid_on),
                  onPressed: () async {
                    final moves = await pickMoves(
                      context,
                      title: 'Search by moves',
                      action: 'Search',
                    );
                    if (moves != null) setState(() => _moves = [...moves]);
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            _Filters(
              children: [
                _chip(
                  'White',
                  _white == true,
                  () => _white = _white == true ? null : true,
                ),
                _chip(
                  'Black',
                  _white == false,
                  () => _white = _white == false ? null : false,
                ),
                for (final level in levels)
                  _chip(
                    level,
                    _level == level,
                    () => _level = _level == level ? null : level,
                  ),
                _chip('Started', _started, () => _started = !_started),
                for (final (source, label) in const [
                  (CourseSource.guided, 'With coach notes'),
                  (CourseSource.mine, 'Mine'),
                  (CourseSource.library, 'Library'),
                ])
                  _chip(
                    label,
                    _source == source,
                    () => _source = _source == source ? null : source,
                  ),
                if (_moves.isNotEmpty)
                  InputChip(
                    label: Text(_moves.join(' ')),
                    onDeleted: () => setState(() => _moves = const []),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (shown.isEmpty) const Text('No courses match.'),
          ];
          return LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 900 ? 2 : 1;
              final rows = (shown.length / columns).ceil();
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: columns == 2 ? 1120 : 760,
                  ),
                  // Built lazily: there are well over a hundred courses.
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: header.length + rows + 1,
                    itemBuilder: (context, i) {
                      if (i < header.length) return header[i];
                      final row = i - header.length;
                      if (row < rows) {
                        final first = row * columns;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var c = first; c < first + columns; c++) ...[
                              if (c > first) const SizedBox(width: 12),
                              Expanded(
                                child: c < shown.length
                                    ? CourseCard(
                                        shown[c],
                                        key: ValueKey(shown[c].id),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ],
                        );
                      }
                      return TextButton(
                        onPressed: () => context.go('/privacy'),
                        child: const Text('Privacy and credits'),
                      );
                    },
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// A wrapping row of chips, or a single swipeable one on a narrow screen.
class _Filters extends StatelessWidget {
  const _Filters({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width >= 600
      ? Wrap(spacing: 8, runSpacing: 8, children: children)
      : SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(spacing: 8, children: children),
        );
}

class CourseCard extends ConsumerWidget {
  const CourseCard(this.course, {super.key});
  final Course course;

  /// The position after the first few moves of the first line.
  Position _preview() {
    final p = Position();
    for (final step in course.lines.first.moves.take(5)) {
      p.play(step.san);
    }
    return p;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(
      userDataProvider.select((d) => d.course(course.id)),
    );
    final lines = course.linesFor(
      progress.depth ?? Depth.full,
      white: progress.white,
    );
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
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: ChessBoard(
                      position: _preview(),
                      whiteAtBottom: course.playsWhite,
                      showCoordinates: false,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.title, style: text.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      scoresheet(
                        course.lines.first.moves.take(5).map((m) => m.san),
                      ),
                      style: text.titleSmall?.copyWith(
                        color: Palette.boxwood,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 14,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: course.playsWhite
                                    ? Palette.ivory
                                    : Colors.black,
                                shape: BoxShape.circle,
                                border: Border.all(color: Palette.sage),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              course.playsWhite ? 'White' : 'Black',
                              style: text.labelMedium,
                            ),
                          ],
                        ),
                        Text(course.level, style: text.labelMedium),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      // Always two lines tall, so cards side by side match.
                      '${course.summary}\n',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: Palette.sage),
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: lines.isEmpty ? 0 : learned / lines.length,
                    ),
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
