import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../chess/pgn.dart';
import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../catalog/move_search.dart';

/// Appends a recorded line to PGN text as its own game.
String addLine(String pgn, List<String> moves) {
  var base = pgn.trimRight();
  if (base.isNotEmpty && !base.endsWith('*')) base = '$base *';
  final text = [
    for (var i = 0; i < moves.length; i++)
      i.isEven ? '${i ~/ 2 + 1}. ${moves[i]}' : moves[i],
  ].join(' ');
  return '${base.isEmpty ? '' : '$base\n'}$text *';
}

class CreatorScreen extends ConsumerStatefulWidget {
  const CreatorScreen({super.key});

  @override
  ConsumerState<CreatorScreen> createState() => _CreatorScreenState();
}

class _CreatorScreenState extends ConsumerState<CreatorScreen> {
  final _title = TextEditingController();
  final _pgn = TextEditingController();
  bool _white = true;
  String? _editing;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _pgn.dispose();
    super.dispose();
  }

  void _edit(UserCourse? c) => setState(() {
    _editing = c?.id;
    _title.text = c?.title ?? '';
    _pgn.text = c?.pgn ?? '';
    _white = c?.white ?? true;
    _error = null;
  });

  void _save() {
    final title = _title.text.trim();
    try {
      if (title.isEmpty || title.length > 60) {
        throw const FormatException('Give a title of up to 60 characters.');
      }
      final lines = parseUserPgn(_pgn.text);
      final old = ref
          .read(myCoursesProvider)
          .where((c) => c.id == _editing)
          .firstOrNull;
      ref
          .read(myCoursesProvider.notifier)
          .save(
            UserCourse(
              id:
                  _editing ??
                  'my-${ref.read(clockProvider)().microsecondsSinceEpoch}',
              title: title,
              white: _white,
              pgn: _pgn.text,
              publishedId: old?.publishedId,
            ),
          );
      _edit(null);
      showMessage(context, 'Saved with ${lines.length} lines.');
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _server(Future<void> Function() task, String done) async {
    setState(() => _busy = true);
    try {
      await task();
      if (mounted) showMessage(context, done);
    } on Object catch (e) {
      debugPrint('$e');
      if (mounted) showMessage(context, 'That did not work. Try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _publish(UserCourse course, CloudUser user) async {
    final ok = await confirm(
      context,
      title: 'Publish "${course.title}"?',
      message:
          'Anyone will be able to see this course, with your name '
          '"${_publicName(user)}".',
      action: 'Publish',
    );
    if (!ok) return;
    await _server(() async {
      final id = await ref
          .read(cloudProvider)!
          .publish(course, _publicName(user));
      ref.read(myCoursesProvider.notifier).save(course.withPublished(id));
    }, 'Published.');
  }

  /// First name only, unless the user picked a leaderboard name.
  String _publicName(CloudUser user) {
    final name =
        ref.read(repositoryProvider).boardName ?? user.name.split(' ').first;
    return name.length > 30 ? name.substring(0, 30) : name;
  }

  Future<void> _unpublish(UserCourse course) => _server(() async {
    await ref.read(cloudProvider)!.unpublish(course.publishedId!);
    ref.read(myCoursesProvider.notifier).save(course.withPublished(null));
  }, 'Removed from the community.');

  Future<void> _delete(UserCourse course) async {
    final published = course.publishedId != null;
    // The public copy can only be removed while signed in.
    if (published && ref.read(authProvider).value == null) {
      showMessage(context, 'Sign in first, so the published copy goes too.');
      return;
    }
    final ok = await confirm(
      context,
      title: 'Delete "${course.title}"?',
      message: published
          ? 'The published copy is removed too. This cannot be undone.'
          : 'This cannot be undone.',
      action: 'Delete',
    );
    if (!ok) return;
    await _server(() async {
      if (published) {
        await ref.read(cloudProvider)!.unpublish(course.publishedId!);
      }
      ref.read(myCoursesProvider.notifier).remove(course.id);
      if (_editing == course.id) _edit(null);
    }, 'Deleted.');
  }

  @override
  Widget build(BuildContext context) {
    final mine = [
      for (final c in ref.watch(myCoursesProvider))
        if (!c.deleted) c,
    ];
    final user = ref.watch(authProvider).value;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Create a course')),
      body: PageList(
        children: [
          Text(
            _editing == null ? 'New course' : 'Edit course',
            style: text.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Title',
              border: OutlineInputBorder(),
            ),
          ),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Train as White')),
              ButtonSegment(value: false, label: Text('Train as Black')),
            ],
            selected: {_white},
            onSelectionChanged: (s) => setState(() => _white = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pgn,
            minLines: 6,
            maxLines: 14,
            decoration: InputDecoration(
              labelText: 'Moves (PGN)',
              alignLabelWithHint: true,
              hintText: '1. e4 e5 (1... c5 2. Nf3) 2. Nf3 {Attack e5.} *',
              border: const OutlineInputBorder(),
              errorText: _error,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.grid_on),
                label: const Text('Add a line on the board'),
                onPressed: () async {
                  final moves = await pickMoves(
                    context,
                    title: 'Record a line',
                    action: 'Add line',
                  );
                  if (moves != null) _pgn.text = addLine(_pgn.text, moves);
                },
              ),
              FilledButton(onPressed: _save, child: const Text('Save')),
              if (_editing != null)
                TextButton(
                  onPressed: () => _edit(null),
                  child: const Text('Cancel'),
                ),
            ],
          ),
          const Divider(height: 32),
          Text('My courses', style: text.titleLarge),
          if (mine.isEmpty) const Text('Nothing saved yet.'),
          if (user == null)
            const Text('Sign in on the Account page to publish a course.'),
          for (final course in mine)
            Card(
              child: ListTile(
                title: Text(course.title),
                subtitle: Text(
                  course.publishedId == null ? 'Private' : 'Published',
                ),
                onTap: () => context.go('/course/${course.id}'),
                trailing: PopupMenuButton<String>(
                  enabled: !_busy,
                  onSelected: (action) => switch (action) {
                    'edit' => _edit(course),
                    'publish' => _publish(course, user!),
                    'unpublish' => _unpublish(course),
                    _ => _delete(course),
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (user != null)
                      PopupMenuItem(
                        value: 'publish',
                        child: Text(
                          course.publishedId == null
                              ? 'Publish'
                              : 'Update published copy',
                        ),
                      ),
                    if (user != null && course.publishedId != null)
                      const PopupMenuItem(
                        value: 'unpublish',
                        child: Text('Unpublish'),
                      ),
                    const PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
