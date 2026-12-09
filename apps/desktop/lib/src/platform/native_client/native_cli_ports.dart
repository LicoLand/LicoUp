import 'dart:io';

import 'package:licoup/src/contracts/generated/client_error.g.dart';

typedef NativeRunCliExecutable =
    Future<ProcessResult> Function(
      String executable,
      List<String> arguments,
      Map<String, String>? environment,
    );

typedef NativeStartCliExecutable =
    Future<Process> Function(
      String executable,
      List<String> arguments,
      Map<String, String>? environment,
    );

typedef NativeResolveCliBinary = Future<File?> Function();

/// Minimal command port consumed by platform command builders.
abstract interface class NativeCommandExecutor {
  Future<Map<String, dynamic>> execute(List<String> arguments);
}

/// Process setup required by both one-shot and persistent transports.
abstract interface class NativeCliProcessContext {
  Duration get requestTimeout;

  Future<File?> resolveCliBinary();

  Future<Map<String, String>?> buildEnvironment();

  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? environment, {
    ProcessStartMode mode = ProcessStartMode.normal,
  });
}

/// Environment required by the dedicated process that changes the boot
/// locator. It deliberately omits the selected data root so recovery can run
/// while that root is unavailable.
abstract interface class NativeCliDataHomeMutationContext {
  Future<Map<String, String>?> buildDataHomeMutationEnvironment();
}

/// Persistent stdio transport used only on supported desktop runtimes.
abstract interface class NativeStdioRpcTransport {
  Future<Map<String, dynamic>> execute(List<String> arguments);

  Future<Map<String, dynamic>> executeStructured(
    String method,
    Map<String, dynamic> params,
  );

  Stream<Map<String, dynamic>> streamConversation(Map<String, dynamic> request);

  Future<void> dispose();
}

abstract interface class NativeCatalogObservationTransport {
  Stream<Map<String, dynamic>> observeCatalog(String partitionKey);
}

class LicoClientRpcException implements Exception {
  const LicoClientRpcException(this.code) : clientError = null;
  LicoClientRpcException.fromClientError(ClientError error)
    : clientError = error,
      code = error.code.wireName;

  factory LicoClientRpcException.fromData(Object? data) {
    if (data is Map<String, Object?>) {
      final error = ClientError.fromJson(data);
      if (error.code != ClientErrorCode.unknown) {
        return LicoClientRpcException.fromClientError(error);
      }
      final code = data['code'];
      if (code is String &&
          code.length <= 64 &&
          RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(code)) {
        return LicoClientRpcException(code);
      }
    }
    return const LicoClientRpcException('invalid_response');
  }

  final String code;
  final ClientError? clientError;

  bool get authorizationRequired => code == 'authorization_required';

  @override
  String toString() {
    if (authorizationRequired) {
      return 'licoup authorization is required.';
    }
    return 'licoup RPC request failed (code: $code).';
  }
}
