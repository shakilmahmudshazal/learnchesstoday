import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

final communityProvider = FutureProvider.autoDispose<List<UserCourse>>(
  (ref) async => await ref.watch(cloudProvider)?.communityCourses() ?? [],
);

class CommunityScreen extends ConsumerWidget {
  const CommunityScreen({super.key});

  Future<void> _report(
    BuildContext context,
    WidgetRef ref,
    UserCourse course,
  ) async {
    final ok = await confirm(
      context,
      title: 'Report "${course.title}"?',
      message:
          'Report it as inappropriate or spam. The site owner will '
          'review it.',
      action: 'Report',
    );
    if (!ok) return;
    try {
      await ref
          .read(cloudProvider)!
          .report(course.publishedId!, 'Inappropriate or spam');
      if (context.mounted) showMessage(context, 'Report sent.');
    } on Object catch (e) {
      debugPrint('$e');
      if (context.mounted) showMessage(context, 'Could not send the report.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(communityProvider);
    final user = ref.watch(authProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Community courses')),
      body: courses.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(communityProvider),
            child: const Text('Could not load. Try again'),
          ),
        ),
        data: (list) => PageList(
          children: [
            if (list.isEmpty)
              const Text(
                'No community courses yet. Publish the first one from '
                '"Create a course".',
              ),
            for (final course in list)
              Card(
                child: ListTile(
                  title: Text(course.title),
                  subtitle: Text(
                    'by ${course.authorName} · '
                    '${course.white ? 'White' : 'Black'}',
                  ),
                  onTap: () => context.go('/course/${course.id}'),
                  trailing: user == null || user.uid == course.authorId
                      ? null
                      : IconButton(
                          tooltip: 'Report',
                          icon: const Icon(Icons.flag_outlined),
                          onPressed: () => _report(context, ref, course),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
