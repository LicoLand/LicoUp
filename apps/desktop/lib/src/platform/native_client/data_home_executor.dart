import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:licoup/src/contracts/generated/conversation_protocol.g.dart';
import 'package:licoup/src/platform/native_client/native_json_rpc_connection.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';

const maxDataHomeStderrBytes = 512 * 1024;

typedef DataHomePhaseHandler = void Function(String phase);

/// Runs root-status requests through the ordinary admitted process and root
/// changes through their dedicated one-shot native process.
final class DataHomeExecutor {
  const DataHomeExecutor(this._processContext);

  final NativeCliProcessContext _processContext;

  Future<Map<String, dynamic>> relocate(
    String destinationParent, {
    DataHomePhaseHandler? onPhase,
  }) => _execute(
    ConversationProtocolMethod.dataHomeRelocate,
    <String, dynamic>{
      'destinationParent': destinationParent,
      'confirmed': true,
    },
    dedicated: true,
    onPhase: onPhase,
  );

  Future<Map<String, dynamic>> status({NativeStdioRpcTransport? transport}) =>
      transport?.executeStructured('data.home.status', {}) ??
      _execute(
        ConversationProtocolMethod.dataHomeStatus,
        const <String, dynamic>{},
      );

  Future<Map<String, dynamic>> recover(
    String dataHome, {
    DataHomePhaseHandler? onPhase,
  }) => _execute(
    ConversationProtocolMethod.dataHomeRecover,
    <String, dynamic>{'dataHome': dataHome, 'confirmed': true},
    dedicated: true,
    onPhase: onPhase,
  );

  Future<Map<String, dynamic>> cleanupPrevious(
    String expectedPreviousRootPath, {
    DataHomePhaseHandler? onPhase,
  }) => _execute(
    ConversationProtocolMethod.dataHomeCleanup,
    <String, dynamic>{
      'confirmed': true,
      'expectedPreviousRootPath': expectedPreviousRootPath,
    },
    dedicated: true,
    onPhase: onPhase,
  );

  /// Backups need exclusive access, but unlike locator mutations must use the
  /// selected data home (including an explicitly selected development root).
  Future<RpcDocument> executeExclusive(String method, RpcDocument params) {
    final operation = ConversationProtocolMethod.fromWire(method);
    if (operation == null ||
        !const {
          ConversationProtocolMethod.cliExecute,
          ConversationProtocolMethod.dataHomeCleanup,
          ConversationProtocolMethod.dataHomeRecover,
          ConversationProtocolMethod.dataHomeRelocate,
        }.contains(operation)) {
      throw const LicoClientRpcException('invalid_request');
    }
    return _execute(operation, params, dedicated: true);
  }

  Future<RpcDocument> _execute(
    ConversationProtocolMethod method,
    RpcDocument params, {
    bool dedicated = false,
    DataHomePhaseHandler? onPhase,
  }) async {
    final context = _processContext;
    final mutateLocator =
        dedicated && method != ConversationProtocolMethod.cliExecute;
    final binary = await context.resolveCliBinary();
    if (binary == null) throw const LicoClientRpcException('setup_failed');
    final builtEnvironment =
        mutateLocator && context is NativeCliDataHomeMutationContext
        ? await (context as NativeCliDataHomeMutationContext)
              .buildDataHomeMutationEnvironment()
        : await context.buildEnvironment();
    final process = await context.startProcess(
      binary.path,
      dedicated ? exclusiveStdioArguments : stdioArguments,
      mutateLocator
          ? environmentWithoutInheritedRoot(builtEnvironment)
          : builtEnvironment,
    );
    // A submitted move must finish even after malformed/oversized output.
    // Drain both pipes and wait for exit; never cancel the filesystem writer.
    final output = _readBounded(process.stdout, maxRpcFrameBytes);
    final rpc = NativeJsonRpcConnection(
      process,
      stdout: Stream.fromFuture(output),
    );
    final result = rpc.call(method.wireName, params).result;
    try {
      late int exit;
      late RpcDocument document;
      await Future.wait<void>([
        process.stdin.close(),
        process.exitCode.then<void>((value) => exit = value),
        _readProgress(process.stderr, onPhase),
        result.then<void>((value) => document = value),
      ]);
      if (exit != 0) {
        throw const LicoClientRpcException('data_home_operation_failed');
      }
      return document;
    } on LicoClientRpcException {
      rethrow;
    } on Object {
      throw const LicoClientRpcException('data_home_operation_failed');
    } finally {
      await rpc.close();
    }
  }
}

Map<String, String> environmentWithoutInheritedRoot(
  Map<String, String>? environment,
) => <String, String>{
  ...?environment,
  // buildEnvironment may add its internal effective root. The one-shot
  // process must resolve the boot locator itself, after the UI has closed all
  // old-root consumers; an inherited shell override is never forwarded.
  'LICOUP_HOME': '',
  'LICOUP_PORTABLE_DIR': '',
};

Future<List<int>> _readBounded(Stream<List<int>> stream, int limit) async {
  final output = BytesBuilder(copy: false);
  var oversized = false;
  await for (final chunk in stream) {
    if (oversized) continue;
    if (output.length + chunk.length > limit) {
      oversized = true;
      continue;
    }
    output.add(chunk);
  }
  if (oversized) throw const LicoClientRpcException('response_too_large');
  return output.takeBytes();
}

Future<void> _readProgress(
  Stream<List<int>> stream,
  DataHomePhaseHandler? onPhase,
) async {
  var totalBytes = 0;
  var oversized = false;
  final lineBuffer = StringBuffer();
  await for (final chunk in stream) {
    totalBytes += chunk.length;
    if (totalBytes > maxDataHomeStderrBytes) oversized = true;
    if (oversized) continue;
    final text = utf8.decode(chunk, allowMalformed: true);
    for (final codeUnit in text.codeUnits) {
      if (codeUnit == 10) {
        _reportPhase(lineBuffer.toString().trim(), onPhase);
        lineBuffer.clear();
      } else {
        lineBuffer.writeCharCode(codeUnit);
      }
    }
  }
  if (oversized) throw const LicoClientRpcException('stderr_too_large');
  if (lineBuffer.isNotEmpty) {
    _reportPhase(lineBuffer.toString().trim(), onPhase);
  }
}

void _reportPhase(String line, DataHomePhaseHandler? onPhase) {
  const prefix = 'LICOUP_DATA_HOME_PHASE=';
  if (!line.startsWith(prefix)) return;
  final phase = line.substring(prefix.length);
  if (!const <String>{
    'stopping-writers',
    'stopping-conversation-host',
    'stopping-mcp-service',
    'stopping-gateway',
    'waiting-for-native-access',
    'copying-data',
    'publishing-data',
    'updating-owned-references',
    'switching-data-home',
    'cleaning-previous-root',
    'complete',
  }.contains(phase)) {
    return;
  }
  try {
    onPhase?.call(phase);
  } on Object {
    // Progress projection does not own or interrupt the native operation.
  }
}
