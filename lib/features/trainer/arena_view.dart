import 'dart:async';

import 'package:flutter/material.dart';

import '../../training/arena.dart';
import 'board.dart';
import 'layout.dart';

class ArenaView extends StatefulWidget {
  const ArenaView({
    super.key,
    required this.game,
    required this.best,
    required this.onDone,
    required this.again,
    this.header = const [],
  });

  final ArenaGame game;
  final int best;
  final void Function(ArenaGame game) onDone;
  final VoidCallback again;
  final List<Widget> header;

  @override
  State<ArenaView> createState() => _ArenaViewState();
}

class _ArenaViewState extends State<ArenaView> {
  Timer? _opponent;
  String? _wrongSquare;
  bool _reported = false;

  ArenaGame get _game => widget.game;

  @override
  void initState() {
    super.initState();
    _next();
  }

  @override
  void dispose() {
    _opponent?.cancel();
    super.dispose();
  }

  void _next() {
    if (_game.isOver) {
      if (!_reported) {
        _reported = true;
        widget.onDone(_game);
      }
    } else if (!_game.isUserTurn) {
      _opponent = Timer(const Duration(milliseconds: 500), () {
        setState(_game.playOpponent);
        _next();
      });
    }
  }

  void _move(String from, String to) {
    setState(() {
      if (!_game.tryMove(from, to) && _game.lost) _wrongSquare = to;
    });
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final message = _game.lost
        ? 'Out of book. The course moves here: ${_game.bookMoves.join(', ')}.'
        : _game.isOver
        ? 'You reached the end of a line.'
        : 'Stay in book. Any move the course knows counts.';
    return BoardLayout(
      board: ChessBoard(
        position: _game.position,
        lastMove: _game.lastMove,
        wrongSquare: _wrongSquare,
        whiteAtBottom: _game.userIsWhite,
        onMove: _game.isUserTurn ? _move : null,
      ),
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...widget.header,
          Text('Score ${_game.score}', style: text.headlineMedium),
          Text('Best ${widget.best}', style: text.labelMedium),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(message, style: text.bodyLarge),
            ),
          ),
          if (_game.isOver)
            FilledButton(
              onPressed: widget.again,
              child: const Text('Play again'),
            ),
        ],
      ),
    );
  }
}
