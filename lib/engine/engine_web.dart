import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'engine.dart';
import 'uci_engine.dart';

const engineSupported = true;

Engine? createEngine() => UciEngine(_WorkerTransport());

/// Stockfish running in a web worker.
class _WorkerTransport implements UciTransport {
  static const _script = 'engine/stockfish-19-lite-single.js';

  web.Worker? _worker;

  @override
  Future<void> open(
    void Function(String line) onLine,
    void Function() onFailure,
  ) async {
    final worker = _worker = web.Worker(_script.toJS);
    worker.onmessage = (web.MessageEvent event) {
      final data = event.data.dartify();
      if (data is String) onLine(data);
    }.toJS;
    worker.onerror = (web.Event event) {
      onFailure();
    }.toJS;
  }

  @override
  void send(String command) => _worker?.postMessage(command.toJS);

  @override
  void close() {
    _worker?.terminate();
    _worker = null;
  }
}
