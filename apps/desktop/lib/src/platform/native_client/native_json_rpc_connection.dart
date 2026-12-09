import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:json_rpc_2/json_rpc_2.dart' as rpc;
import 'package:stream_channel/stream_channel.dart';

import 'native_cli_ports.dart';
import 'stream_observation.dart';

const stdioArguments = ['serve', '--stdio'];
const exclusiveStdioArguments = [...stdioArguments, '--exclusive-data-home'];
const maxRpcFrameBytes = 16 * 1024 * 1024;

typedef RpcDocument = Map<String, dynamic>;
typedef RpcCall = ({int id, Future<RpcDocument> result});

/// One bidirectional peer. The CLI profile adds a per-line byte bound and
/// domain notifications; the package owns pending calls and response dispatch.
final class NativeJsonRpcConnection {
  NativeJsonRpcConnection(
    this.process, {
    this.observation,
    Stream<List<int>>? stdout,
  }) {
    final channel = StreamChannel<Object?>.withGuarantees(
      _documents(stdout ?? process.stdout),
      _NdjsonSink(process.stdin),
    );
    _peer = rpc.Peer.withoutJson(channel, idGenerator: () => ++_lastId);
    _peer.registerMethod('licoup.stream.event', (rpc.Parameters params) {
      final Object? value = params.value;
      if (value is RpcDocument) _observers[value['requestId']]?.call(value);
    });
    _peer.listen().whenComplete(() => process.stdin.close()).ignore();
    process.stdin.done.then<void>(
      (_) {},
      onError: (Object _) {
        _peer.close().ignore();
      },
    );
  }

  final Process process;
  final StreamObservationPort? observation;
  late final rpc.Peer _peer;
  int _lastId = 0;
  final _observers = <int, void Function(RpcDocument)>{};
  bool get closed => _peer.isClosed;
  int get observerCount => _observers.length;
  LicoClientRpcException? _readFailure;

  Stream<Object?> _documents(Stream<List<int>> stdout) async* {
    var lineBytes = 0;
    final bounded = stdout.map((chunk) {
      var start = 0;
      while (start < chunk.length) {
        final lf = chunk.indexOf(10, start);
        lineBytes += (lf < 0 ? chunk.length : lf) - start;
        if (lineBytes > maxRpcFrameBytes) {
          throw const LicoClientRpcException('response_too_large');
        }
        if (lf < 0) break;
        lineBytes = 0;
        start = lf + 1;
      }
      observation?.observe(
        phase: StreamObservationPhase.acquisition,
        sizeBytes: chunk.length,
      );
      return chunk;
    });
    try {
      await for (final line
          in bounded.transform(utf8.decoder).transform(const LineSplitter())) {
        final Object? frame = line.length < 256 * 1024
            ? jsonDecode(line)
            : await _decodeLargeDocument(line);
        if (frame is! RpcDocument || frame['jsonrpc'] != '2.0') {
          throw const LicoClientRpcException('invalid_response');
        }
        // Reject malformed replies rather than waiting on a call the package
        // would otherwise ignore. No batches or server requests on this pipe.
        if (frame.containsKey('id')) {
          final error = frame['error'];
          if (frame['id'] is! int ||
              frame.containsKey('method') ||
              frame.containsKey('result') == frame.containsKey('error') ||
              (frame.containsKey('error') &&
                  (error is! RpcDocument ||
                      error['code'] is! int ||
                      error['message'] is! String))) {
            throw const LicoClientRpcException('invalid_response');
          }
        } else if (frame['method'] is! String) {
          throw const LicoClientRpcException('invalid_response');
        }
        observation?.observe(phase: StreamObservationPhase.decode);
        yield frame;
      }
    } on Object catch (error) {
      _readFailure = error is LicoClientRpcException
          ? error
          : const LicoClientRpcException('transport_failed');
    }
  }

  RpcCall call(
    String method,
    RpcDocument params, {
    void Function(RpcDocument)? notify,
  }) {
    final result = _request(method, params);
    // Peer calls our idGenerator synchronously inside sendRequest, before any
    // inbound line can run. No prediction of a package-private ID sequence.
    final id = _lastId;
    if (notify != null) _observers[id] = notify;
    return (
      id: id,
      result: result.whenComplete(() {
        _observers.remove(id);
      }),
    );
  }

  Future<RpcDocument> _request(String method, RpcDocument params) async {
    final lane =
        const {
          'rpc.cancel',
          'agent.conversation.steer',
          'agent.conversation.cancel',
          'agent.conversation.execution.detach',
        }.contains(method)
        ? StreamObservationLane.control
        : StreamObservationLane.ordered;
    try {
      final response = _peer.sendRequest(method, params);
      final id = _lastId.toString();
      observation?.observe(
        phase: StreamObservationPhase.install,
        correlationId: id,
        lane: lane,
      );
      final Object? result = await response;
      observation?.observe(
        phase: StreamObservationPhase.dispatch,
        correlationId: id,
        lane: lane,
      );
      if (result is RpcDocument) return result;
      throw const LicoClientRpcException('invalid_response');
    } on rpc.RpcException catch (error) {
      throw LicoClientRpcException.fromData(error.data);
    } on LicoClientRpcException {
      rethrow;
    } on Object {
      throw _readFailure ?? const LicoClientRpcException('transport_failed');
    }
  }

  void forgetObserver(int id) => _observers.remove(id);

  Future<void> close() async {
    await _peer.close();
  }
}

final class _NdjsonSink implements StreamSink<Object?> {
  _NdjsonSink(this.output);
  final IOSink output;

  @override
  void add(Object? frame) {
    final bytes = utf8.encode('${jsonEncode(frame)}\n');
    if (bytes.length > maxRpcFrameBytes) {
      throw const LicoClientRpcException('request_too_large');
    }
    output.add(bytes);
  }

  @override
  Future<void> addStream(Stream<Object?> stream) => stream.forEach(add);
  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      output.addError(error, stackTrace);
  @override
  Future<void> close() async {
    try {
      await output.close();
    } on Object {
      /* A broken pipe is already closed. */
    }
  }

  @override
  Future<void> get done => output.done;
}

Future<Object?> _decodeLargeDocument(String line) =>
    Isolate.run<Object?>(() => jsonDecode(line));
