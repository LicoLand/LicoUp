import 'dart:async';

import 'data_home_executor.dart';
import 'native_cli_ports.dart';
import 'native_conversation_command_policy.dart';
import 'native_json_rpc_connection.dart';
import 'stream_observation.dart';

/// Lazily starts a single CLI bridge. Concurrent requests, notifications and
/// controls all share its peer; a failed mutation is never replayed.
final class NativeStdioRpcClient
    implements NativeStdioRpcTransport, NativeCatalogObservationTransport {
  NativeStdioRpcClient({
    required NativeCliProcessContext processContext,
    this.observation,
  }) : _context = processContext;

  final NativeCliProcessContext _context;
  final StreamObservationPort? observation;
  NativeJsonRpcConnection? _connection;
  Future<NativeJsonRpcConnection>? _opening;
  Future<void>? _disposing;
  Future<RpcDocument>? _exclusive;
  int _activeCalls = 0;

  Future<NativeJsonRpcConnection> _session() {
    if (_disposing != null) {
      throw const LicoClientRpcException('service_disposed');
    }
    if (_exclusive != null) {
      throw const LicoClientRpcException('data_home_busy');
    }
    final existing = _connection;
    if (existing != null && !existing.closed) return Future.value(existing);
    return _opening ??= _open().whenComplete(() => _opening = null);
  }

  Future<NativeJsonRpcConnection> _open() async {
    try {
      final binary = await _context.resolveCliBinary();
      if (binary == null) throw const LicoClientRpcException('setup_failed');
      final process = await _context.startProcess(
        binary.path,
        stdioArguments,
        await _context.buildEnvironment(),
      );
      process.stderr.drain<void>().ignore();
      return _connection = NativeJsonRpcConnection(
        process,
        observation: observation,
      );
    } on Object {
      throw const LicoClientRpcException('setup_failed');
    }
  }

  @override
  Future<RpcDocument> execute(List<String> arguments) async {
    if (arguments.isEmpty ||
        arguments.length > 256 ||
        arguments.fold<int>(0, (sum, arg) => sum + arg.length) > 1024 * 1024) {
      throw const LicoClientRpcException('invalid_request');
    }
    if (nativeCliTargetsConversation(arguments)) {
      throw const LicoClientRpcException('conversation_port_required');
    }
    final params = {
      'args': [...arguments, if (arguments.last != '--json') '--json'],
    };
    final result = await executeStructured('cli.execute', params);
    final document = result['json'];
    if (result['exitCode'] != 0 || document is! RpcDocument) {
      throw const LicoClientRpcException('invalid_response');
    }
    return document;
  }

  @override
  Future<RpcDocument> executeStructured(
    String method,
    RpcDocument params,
  ) async {
    final dedicated = switch ((method, params['args'])) {
      ('cli.execute', ['backup', 'export' || 'import', ...]) ||
      (
        'data.home.relocate' || 'data.home.recover' || 'data.home.cleanup',
        _,
      ) => true,
      _ => false,
    };
    if (dedicated) {
      if (_disposing != null) {
        throw const LicoClientRpcException('service_disposed');
      }
      if (_activeCalls != 0 || _exclusive != null) {
        throw const LicoClientRpcException('data_home_busy');
      }
      final task = _runExclusive(method, params);
      _exclusive = task;
      try {
        return await task;
      } finally {
        _exclusive = null;
      }
    }
    _activeCalls++;
    try {
      final session = await _session();
      final result = session.call(method, params).result;
      // Bound ordinary read-only queries, never Agent work or mutations. A
      // stalled read cannot tear down a different request's live connection.
      final boundedRead = switch ((method, params['args'])) {
        ('cli.execute', ['state', 'get', ...]) ||
        (
          'state.get' || 'rpc.ping' || 'catalog.list' || 'data.home.status',
          _,
        ) => true,
        _ => false,
      };
      if (!boundedRead) return await result;
      return await result.timeout(
        _context.requestTimeout,
        onTimeout: () async {
          if (_activeCalls == 1 && identical(_connection, session)) {
            _connection = null;
            await session.close();
            session.process.kill();
          }
          throw const LicoClientRpcException('timeout');
        },
      );
    } finally {
      _activeCalls--;
    }
  }

  Future<RpcDocument> _runExclusive(String method, RpcDocument params) async {
    // A bridge process holds a shared data-home lease until it has exited,
    // not just until it has acknowledged shutdown.
    final previous = _connection;
    await _disconnect();
    if (previous != null) await previous.process.exitCode;
    return DataHomeExecutor(_context).executeExclusive(method, params);
  }

  @override
  Stream<RpcDocument> observeCatalog(String partitionKey) => _observe(
    'catalog.observe',
    {'partitionKey': partitionKey, 'subscribe': true},
  );

  @override
  Stream<RpcDocument> streamConversation(RpcDocument request) {
    final params = RpcDocument.from(request);
    final operation = params.remove('_rpcOperation') ?? 'send';
    if (!const {'send', 'stream', 'execution', 'attach'}.contains(operation)) {
      return Stream.error(const LicoClientRpcException('invalid_request'));
    }
    return _observe('agent.conversation.$operation', params);
  }

  Stream<RpcDocument> _observe(String method, RpcDocument params) {
    final catalog = method == 'catalog.observe';
    final execution = method == 'agent.conversation.execution';
    NativeJsonRpcConnection? connection;
    RpcCall? pending;
    var cancelled = false;
    var finished = false;
    var resumed = false;
    Object? handle = params['turnHandle'];
    Object? conversation = params['conversationId'];
    var cursor = params['afterCursor'] is int
        ? params['afterCursor'] as int
        : 0;
    late StreamController<RpcDocument> output;

    Future<void> cancel() async {
      if (cancelled) return;
      cancelled = true;
      final call = pending;
      final peer = connection;
      if (finished || call == null || peer == null || peer.closed) return;
      peer.forgetObserver(call.id);
      // A completed request can race cancellation. On a positive
      // acknowledgement, consume and verify the original terminal response too.
      final key = execution ? 'detached' : 'cancelled';
      // Public observers do not own Agent work.
      if (!execution && !catalog) return;
      final reply = execution
          ? await peer.call('agent.conversation.execution.detach', {
              for (final field in [
                'turnHandle',
                'conversationId',
                'membershipId',
              ])
                field: params[field],
              'requestId': call.id,
            }).result
          : await peer.call('rpc.cancel', {'id': call.id}).result;
      if (reply[key] is! bool ||
          (reply[key] == true && (await call.result)[key] != true)) {
        throw const LicoClientRpcException('invalid_response');
      }
    }

    Future<void> listen() async {
      _activeCalls++;
      try {
        while (!cancelled) {
          final peer = connection = await _session();
          if (cancelled) return;
          var sequence = 0;
          final call = pending = peer.call(
            resumed ? 'agent.conversation.attach' : method,
            resumed
                ? {
                    'turnHandle': handle,
                    'conversationId': conversation,
                    'afterCursor': cursor,
                  }
                : params,
            notify: (notification) {
              if (cancelled || finished) return;
              final event = notification['event'];
              if (notification['topic'] !=
                      (catalog ? 'catalog' : 'conversation') ||
                  notification['sequence'] != ++sequence ||
                  event is! RpcDocument ||
                  !_matchesScope(handle, event['turnHandle']) ||
                  !_matchesScope(conversation, event['conversationId']) ||
                  (execution &&
                      !_matchesScope(
                        params['membershipId'],
                        event['membershipId'],
                      ))) {
                output.addError(
                  const LicoClientRpcException('invalid_response'),
                );
                cancel().ignore();
                output.close();
                return;
              }
              handle ??= event['turnHandle'];
              conversation ??= event['conversationId'];
              if ((execution, event['cursor']) case (false, final int next)) {
                if (next <= cursor) return;
                cursor = next;
              }
              output.add(event);
            },
          );
          try {
            final result = await call.result;
            finished = true;
            if (!cancelled) {
              output.add(catalog ? result : {...result, 'event': 'done'});
            }
          } on LicoClientRpcException catch (error) {
            if (!catalog &&
                !execution &&
                !resumed &&
                !cancelled &&
                _disposing == null &&
                error.code == 'transport_failed' &&
                peer.closed &&
                handle != null &&
                conversation != null) {
              resumed = true;
              continue;
            }
            if (!catalog && error.clientError != null && !cancelled) {
              output.add({
                'ok': false,
                'event': 'done',
                'error': error.clientError!.toJson(),
              });
            } else {
              rethrow;
            }
          }
          return;
        }
      } on Object catch (error, stack) {
        if (!cancelled) output.addError(error, stack);
      } finally {
        _activeCalls--;
        finished = true;
        if (!output.isClosed) unawaited(output.close());
      }
    }

    output = StreamController<RpcDocument>(onListen: listen, onCancel: cancel);
    return output.stream;
  }

  Future<void> _disconnect() async {
    final opening = _opening;
    if (opening != null) {
      try {
        await opening;
      } on Object {
        return;
      }
    }
    final session = _connection;
    _connection = null;
    if (session == null || session.closed) return;
    try {
      final ack = session.call('shutdown', {}).result;
      if (session.observerCount == 0) {
        await ack.timeout(const Duration(seconds: 2));
      } else {
        ack.ignore();
      }
    } on Object {
      // Close only this bridge; do not send host:true or stop Agent work.
    } finally {
      await session.close();
    }
  }

  @override
  Future<void> dispose() => _disposing ??= _dispose();

  Future<void> _dispose() async {
    final exclusive = _exclusive;
    if (exclusive != null) {
      try {
        await exclusive;
      } on Object {
        /* The caller owns the operation error. */
      }
    }
    await _disconnect();
  }
}

bool _matchesScope(Object? expected, Object? received) =>
    expected == null || received == null || expected == received;
