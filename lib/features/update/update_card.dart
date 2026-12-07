import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/updates.dart';
import 'update_providers.dart';

/// Offers the newer version, when there is one.
class UpdateCard extends ConsumerStatefulWidget {
  const UpdateCard({super.key});

  @override
  ConsumerState<UpdateCard> createState() => _UpdateCardState();
}

class _UpdateCardState extends ConsumerState<UpdateCard> {
  /// Null when nothing is being downloaded.
  double? _progress;
  String? _error;

  Future<void> _install(AppUpdate update) async {
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await installUpdate(
        ref,
        update,
        onProgress: (f) {
          if (mounted) setState(() => _progress = f);
        },
      );
    } on UpdateFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object catch (e) {
      debugPrint('Update failed: $e');
      if (mounted) setState(() => _error = 'The update failed. Try again.');
    }
    if (mounted) setState(() => _progress = null);
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updateProvider).value;
    if (update == null) return const SizedBox.shrink();
    final size = update.size > 0 ? ' · ${(update.size / 1e6).round()} MB' : '';
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.system_update),
            title: Text('Version ${update.version} is available'),
            subtitle: Text(_error ?? 'You have $appVersion$size'),
            trailing: FilledButton(
              onPressed: _progress == null ? () => _install(update) : null,
              child: const Text('Update'),
            ),
          ),
          if (_progress != null) LinearProgressIndicator(value: _progress),
        ],
      ),
    );
  }
}
