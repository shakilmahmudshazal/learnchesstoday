import 'package:flutter/material.dart';

import '../../chess/position.dart';
import '../trainer/board.dart';

/// Lets the user play moves on a board; returns them in SAN.
Future<List<String>?> pickMoves(
  BuildContext context, {
  required String title,
  required String action,
}) => showDialog<List<String>>(
  context: context,
  builder: (_) => _MovesDialog(title: title, action: action),
);

class _MovesDialog extends StatefulWidget {
  const _MovesDialog({required this.title, required this.action});
  final String title, action;

  @override
  State<_MovesDialog> createState() => _MovesDialogState();
}

class _MovesDialogState extends State<_MovesDialog> {
  final List<String> _moves = [];

  Position _position() {
    final p = Position();
    for (final m in _moves) {
      p.play(m);
    }
    return p;
  }

  @override
  Widget build(BuildContext context) {
    final position = _position();
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChessBoard(
                position: position,
                onMove: (from, to) {
                  final san = position.sanFor(from, to);
                  if (san != null) setState(() => _moves.add(san));
                },
              ),
              const SizedBox(height: 8),
              Text(
                _moves.isEmpty ? 'Play moves on the board.' : _moves.join(' '),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _moves.isEmpty ? null : () => setState(_moves.removeLast),
          child: const Text('Undo'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _moves.isEmpty
              ? null
              : () => Navigator.pop(context, _moves),
          child: Text(widget.action),
        ),
      ],
    );
  }
}
