import 'dart:async';

import 'engine.dart';

/// A way of exchanging lines of text with a running engine.
abstract class UciTransport {
  /// Starts the engine. [onFailure] is called if it cannot run.
  Future<void> open(
    void Function(String line) onLine,
    void Function() onFailure,
  );
  void send(String command);
  void close();
}

/// Stockfish spoken to in UCI, wherever it runs.
class UciEngine implements Engine {
  UciEngine(this._transport);

  static const _timeout = Duration(seconds: 60);

  final UciTransport _transport;
  Future<void>? _ready;
  void Function(String line)? _listener;
  Completer<void>? _pending;
  Future<void> _queue = Future.value();
  bool _closed = false;

  static const _stopped = EngineFailure('The engine stopped.');

  void _fail(EngineFailure failure) {
    final pending = _pending;
    if (pending != null && !pending.isCompleted) pending.completeError(failure);
  }

  /// Completes when [until] accepts a line from the engine.
  Future<void> _ask(List<String> commands, bool Function(String) until) {
    if (_closed) return Future.error(_stopped);
    final done = _pending = Completer<void>();
    _listener = (line) {
      if (!done.isCompleted && until(line)) done.complete();
    };
    commands.forEach(_transport.send);
    return done.future.timeout(_timeout, onTimeout: () => throw _stopped);
  }

  Future<void> _start() async {
    await _transport.open(
      (line) => _listener?.call(line.trim()),
      () => _fail(const EngineFailure('The engine could not be loaded.')),
    );
    await _ask(['uci'], (l) => l == 'uciok');
    // Two lines, to tell when only one move was good.
    await _ask([
      'setoption name MultiPV value 2',
      'isready',
    ], (l) => l == 'readyok');
  }

  @override
  Future<Evaluation> evaluate(String fen, {required int depth}) {
    // One search at a time.
    final result = _queue.then((_) async {
      await (_ready ??= _start());
      var latest = const Evaluation();
      Evaluation? second;
      String? best;
      await _ask(['position fen $fen', 'go depth $depth'], (line) {
        final info = parseInfo(line);
        if (info != null) info.rank == 1 ? latest = info : second = info;
        if (!line.startsWith('bestmove ')) return false;
        final move = line.split(' ')[1];
        best = move == '(none)' ? null : move;
        return true;
      });
      return Evaluation(
        cp: latest.cp,
        mate: latest.mate,
        best: best,
        secondCp: second?.cp,
        secondMate: second?.mate,
      );
    });
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  @override
  void dispose() {
    _closed = true;
    _transport.close();
    // A closed engine never answers, so end the wait here.
    _fail(_stopped);
  }
}
