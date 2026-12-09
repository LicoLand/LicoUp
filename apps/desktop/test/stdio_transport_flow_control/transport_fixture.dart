import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:licoup/src/platform/native_client/native_cli_ports.dart';

/// Request as seen at the other end of the JSON-RPC pipe.
final class SyntheticNativeRequest {
  SyntheticNativeRequest(this.process, this.frame);

  final SyntheticNativeProcess process;
  final Map<String, dynamic> frame;
  int get id => frame['id'] as int;
  String get method => frame['method'] as String;
  Map<String, dynamic> get params => frame['params'] as Map<String, dynamic>;

  void reply(Map<String, dynamic> result) => process.sendFrame(
    jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'result': method == 'cli.execute'
          ? {'exitCode': 0, 'json': result}
          : result,
    }),
  );

  void error(Map<String, Object?> data) => process.sendFrame(
    jsonEncode({
      'jsonrpc': '2.0',
      'id': id,
      'error': {'code': -32000, 'message': 'private diagnostic', 'data': data},
    }),
  );

  void notify(
    int sequence,
    Map<String, Object?> event, {
    String topic = 'conversation',
  }) => process.sendFrame(
    jsonEncode({
      'jsonrpc': '2.0',
      'method': 'licoup.stream.event',
      'params': {
        'requestId': id,
        'sequence': sequence,
        'topic': topic,
        'event': event,
      },
    }),
  );
}

/// In-process stand-in for one native CLI sidecar process.
final class SyntheticNativeProcess implements Process {
  SyntheticNativeProcess(this._onRequest) {
    stdin = IOSink(_input.sink);
    _input.stream
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          if (line.trim().isEmpty) return;
          final frame = jsonDecode(line) as Map<String, dynamic>;
          final request = SyntheticNativeRequest(this, frame);
          if (frame['method'] == 'shutdown') {
            request.reply(const {});
            unawaited(_close());
            _exited.complete(0);
            return;
          }
          _onRequest(request);
        });
  }

  final void Function(SyntheticNativeRequest request) _onRequest;
  final _input = StreamController<List<int>>();
  final _output = StreamController<List<int>>();
  final _errors = StreamController<List<int>>();
  final _exited = Completer<int>();
  var killed = false;

  /// Frames written by the client, in arrival order.
  final List<Map<String, dynamic>> received = [];

  @override
  late final IOSink stdin;

  @override
  Stream<List<int>> get stdout => _output.stream;

  @override
  Stream<List<int>> get stderr => _errors.stream;

  @override
  Future<int> get exitCode => _exited.future;

  @override
  int get pid => 1;

  void sendFrame(String frame) => sendFrameBytes(utf8.encode('$frame\n'));

  void sendFrameBytes(List<int> bytes) => _output.add(bytes);

  Future<void> _close() async {
    await _output.close();
    await _errors.close();
  }

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killed = true;
    if (!_exited.isCompleted) {
      unawaited(_close());
      _exited.complete(-1);
    }
    return true;
  }
}

/// Process context that hands every transport session its own synthetic peer.
final class SyntheticProcessContext implements NativeCliProcessContext {
  SyntheticProcessContext(
    this.onRequest, {
    this.requestTimeout = const Duration(seconds: 30),
  });

  final void Function(SyntheticNativeRequest request) onRequest;

  @override
  final Duration requestTimeout;

  final List<SyntheticNativeProcess> processes = [];

  int get startCount => processes.length;

  @override
  Future<Map<String, String>?> buildEnvironment() async => null;

  @override
  Future<File?> resolveCliBinary() async => File('/synthetic/licoup');

  @override
  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? environment, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    late final SyntheticNativeProcess process;
    process = SyntheticNativeProcess((request) {
      process.received.add(request.frame);
      onRequest(request);
    });
    processes.add(process);
    return process;
  }
}
