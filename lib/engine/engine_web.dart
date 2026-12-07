import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'engine.dart';

Engine? createEngine() => StockfishWorker();

/// Stockfish running in a web worker, spoken to in UCI.
class StockfishWorker implements Engine {
  static const _script = 'engine/stockfish-19-lite-single.js';
  static const _timeout = Duration(seconds: 60);

  web.Worker? _worker;
  Future<void>? _ready;
  void Function(String line)? _listener;
  Completer<void>? _pending;
  Future<void> _queue = Future.value();

  void _send(String command) => _worker!.postMessage(command.toJS);

  /// Completes when [until] accepts a line from the engine.
  Future<void> _ask(List<String> commands, bool Function(String) until) {
    final done = _pending = Completer<void>();
    _listener = (line) {
      if (!done.isCompleted && until(line)) done.complete();
    };
    commands.forEach(_send);
    return done.future.timeout(
      _timeout,
      onTimeout: () => throw const EngineFailure('The engine stopped.'),
    );
  }

  Future<void> _start() async {
    final worker = _worker = web.Worker(_script.toJS);
    worker.onmessage = (web.MessageEvent event) {
      final data = event.data.dartify();
      if (data is String) _listener?.call(data);
    }.toJS;
    worker.onerror = (web.Event event) {
      final pending = _pending;
      if (pending != null && !pending.isCompleted) {
        pending.completeError(
          const EngineFailure('The engine could not be loaded.'),
        );
      }
    }.toJS;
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
    _worker?.terminate();
    _worker = null;
    // A terminated worker never answers, so end the wait here.
    final pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const EngineFailure('The engine stopped.'));
    }
  }
}
