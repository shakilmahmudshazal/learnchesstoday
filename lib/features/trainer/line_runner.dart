import 'dart:async';

import 'package:flutter/material.dart';

import '../../chess/explain.dart';
import '../../training/session.dart';
import 'board.dart';
import 'coach_bubble.dart';
import 'layout.dart';

/// Plays one session on screen. Give it a new key to start another.
class LineRunner extends StatefulWidget {
  const LineRunner({
    super.key,
    required this.session,
    required this.intro,
    required this.onDone,
    this.names = const {},
    this.timeLimit,
    this.top,
    this.header = const [],
    this.footer = const [],
    this.next,
    this.nextLabel = 'Next line',
  });

  final TrainingSession session;
  final String intro;

  /// Position names by space-separated moves, shown while learning.
  final Map<String, String> names;
  final Duration? timeLimit;
  final Widget? top;
  final List<Widget> header;
  final List<Widget> footer;

  /// Called once, when the line is finished or failed.
  final void Function(TrainingSession session) onDone;
  final VoidCallback? next;
  final String nextLabel;

  @override
  State<LineRunner> createState() => _LineRunnerState();
}

class _LineRunnerState extends State<LineRunner> {
  static const _delay = Duration(milliseconds: 500);
  static const _tick = Duration(milliseconds: 100);

  TrainingSession get _session => widget.session;
  Timer? _opponent;
  Timer? _flash;
  Timer? _clock;
  late Duration _left = widget.timeLimit ?? Duration.zero;
  String? _wrongSquare;
  int? _reviewPly;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    if (widget.timeLimit != null) {
      _clock = Timer.periodic(_tick, (_) {
        setState(() {
          _left -= _tick;
          if (_left <= Duration.zero) {
            _left = Duration.zero;
            _session.fail();
          }
        });
        _afterChange();
      });
    }
    _scheduleOpponent();
  }

  @override
  void dispose() {
    _opponent?.cancel();
    _flash?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  void _scheduleOpponent() {
    if (_session.isComplete || _session.isUserTurn) return;
    if (_opponent?.isActive ?? false) return;
    _opponent = Timer(_delay, () {
      setState(_session.playOpponent);
      _opponent = null;
      _afterChange();
    });
  }

  void _afterChange() {
    if (!_session.isComplete) return _scheduleOpponent();
    if (_reported) return;
    _reported = true;
    _clock?.cancel();
    _opponent?.cancel();
    widget.onDone(_session);
  }

  void _move(String from, String to) {
    final result = _session.tryMove(from, to);
    _flash?.cancel();
    setState(() => _wrongSquare = result == Attempt.wrong ? to : null);
    if (result == Attempt.wrong && !_session.failed) {
      _flash = Timer(
        const Duration(milliseconds: 900),
        () => setState(() => _wrongSquare = null),
      );
    }
    if (result != Attempt.ignored) _afterChange();
  }

  void _step(int delta) {
    final target = ((_reviewPly ?? _session.ply) + delta).clamp(
      0,
      _session.ply,
    );
    setState(() => _reviewPly = target == _session.ply ? null : target);
  }

  String? _positionName(int plies) =>
      widget.names[_session.line.moves.take(plies).map((m) => m.san).join(' ')];

  final Map<int, String> _reasons = {};

  /// Why the move at [ply] is played: the course's note if it has one,
  /// otherwise what can be read from the board.
  String _why(int ply) =>
      _session.line.moves[ply].note ??
      _reasons.putIfAbsent(ply, () {
        final name = _positionName(ply + 1);
        return [
          explainMove([for (final m in _session.line.moves) m.san], ply),
          if (name != null) 'This reaches the $name.',
        ].join(' ');
      });

  /// A move already on the board, with who made it.
  String _played(int ply) =>
      '${ply.isEven ? 'White' : 'Black'} played '
      '${_session.line.moves[ply].san}. ${_why(ply)}';

  String _coach() {
    final moves = _session.line.moves;
    final review = _reviewPly;
    if (review != null) {
      return review == 0 ? widget.intro : _played(review - 1);
    }
    if (_session.failed) {
      final answer = _session.expected?.san;
      final reason = widget.timeLimit != null && _left == Duration.zero
          ? 'Time is up.'
          : 'Not quite.';
      return [
        '$reason The move was $answer.',
        if (answer != null) _why(_session.ply),
      ].join('\n\n');
    }
    if (_wrongSquare != null) return 'Not the move in this line. Try again.';
    if (_session.isComplete) {
      final result = _session.mode == TrainingMode.puzzle
          ? 'Correct.'
          : _session.mistakes == 0
          ? 'Line complete with no mistakes.'
          : 'Line complete. Mistakes: ${_session.mistakes}.';
      // The last note of a coached line is the plan from here.
      return [
        result,
        if (_session.ply > 0 && moves.isNotEmpty) _played(_session.ply - 1),
      ].join('\n\n');
    }
    if (_session.guided && _session.isUserTurn) {
      return [
        if (_session.ply > 0) _played(_session.ply - 1),
        if (_session.mode != TrainingMode.learn)
          'This move is new in this line.',
        'Play ${_session.expected!.san}. ${_why(_session.ply)}',
      ].join('\n\n');
    }
    if (_session.ply == 0) return widget.intro;
    if (_session.mode == TrainingMode.puzzle) {
      return 'Find the move from your course.';
    }
    return _session.isUserTurn ? 'Your move.' : '…';
  }

  @override
  Widget build(BuildContext context) {
    final review = _reviewPly;
    final (position, lastMove) = review == null
        ? (_session.position, _session.lastMove)
        : _session.replay(review);
    final text = Theme.of(context).textTheme;
    // On a phone the coach sits right under the board, so the reason for a
    // move is on screen while it is played.
    final narrow = MediaQuery.sizeOf(context).width < 760;
    final coach = CoachBubble(_coach());

    return BoardLayout(
      top: widget.top,
      board: ChessBoard(
        position: position,
        lastMove: lastMove,
        whiteAtBottom: _session.userIsWhite,
        arrow: review == null ? _session.arrow : null,
        hintSquare: review == null ? _session.hintSquare : null,
        wrongSquare: _wrongSquare,
        onMove: review == null && _session.isUserTurn ? _move : null,
      ),
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!narrow) ...widget.header,
          if (widget.timeLimit != null) ...[
            LinearProgressIndicator(
              value: _left.inMilliseconds / widget.timeLimit!.inMilliseconds,
            ),
            Text(
              '${(_left.inMilliseconds / 1000).toStringAsFixed(1)} s',
              style: text.titleLarge,
              textAlign: TextAlign.end,
            ),
          ],
          coach,
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed:
                    (review ?? _session.ply) > 0 && widget.timeLimit == null
                    ? () => _step(-1)
                    : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Forward',
                onPressed: review == null ? null : () => _step(1),
                icon: const Icon(Icons.chevron_right),
              ),
              const Spacer(),
              if (_session.hintsAllowed)
                TextButton.icon(
                  onPressed: _session.isUserTurn && review == null
                      ? () => setState(_session.hint)
                      : null,
                  icon: const Icon(Icons.lightbulb_outline),
                  label: const Text('Hint'),
                ),
            ],
          ),
          if (_session.isComplete && widget.next != null)
            FilledButton(onPressed: widget.next, child: Text(widget.nextLabel)),
          if (narrow) ...[const SizedBox(height: 12), ...widget.header],
          ...widget.footer,
        ],
      ),
    );
  }
}
