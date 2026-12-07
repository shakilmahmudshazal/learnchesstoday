import 'dart:io';

import 'package:multistockfish/multistockfish.dart';

import 'engine.dart';
import 'uci_engine.dart';

/// The native engine is built for Android only so far.
final engineSupported = Platform.isAndroid;

Engine? createEngine() =>
    engineSupported ? UciEngine(_NativeTransport()) : null;

/// Stockfish compiled into the app.
class _NativeTransport implements UciTransport {
  /// Only one engine may exist at a time, so wait for the last to finish.
  static Future<void> _closing = Future.value();

  Stockfish? _engine;
  bool _closed = false;

  @override
  Future<void> open(
    void Function(String line) onLine,
    void Function() onFailure,
  ) async {
    await _closing;
    try {
      final engine = await Stockfish.create(onStdout: onLine);
      if (_closed) {
        _closing = engine.dispose();
        throw const EngineFailure('The engine stopped.');
      }
      _engine = engine;
    } on EngineFailure {
      rethrow;
    } on Object {
      throw const EngineFailure('The engine could not be started.');
    }
  }

  @override
  void send(String command) => _engine?.stdin = command;

  @override
  void close() {
    _closed = true;
    final engine = _engine;
    _engine = null;
    if (engine != null) _closing = engine.dispose();
  }
}
