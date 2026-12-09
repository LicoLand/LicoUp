import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/platform/native_client/native_json_rpc_connection.dart';
import 'package:licoup/src/platform/native_client/data_home_executor.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';

void main() {
  test('dedicated relocation environment drops inherited root selections', () {
    final environment = environmentWithoutInheritedRoot({
      'LICOUP_HOME': '/old/root',
      'LICOUP_PORTABLE_DIR': '/stale/root',
      'PATH': '/synthetic/bin',
    });

    expect(environment['LICOUP_HOME'], '');
    expect(environment['LICOUP_PORTABLE_DIR'], '');
    expect(environment['PATH'], '/synthetic/bin');
  });

  test(
    'recovery builds its process environment without resolving the root',
    () async {
      final process = _DataHomeProcess();
      final context = _ProcessContext(process);

      await DataHomeExecutor(context).recover('/synthetic/existing-root');

      expect(context.normalEnvironmentBuilds, 0);
      expect(context.dataHomeEnvironmentBuilds, 1);
      expect(context.startedArguments, [
        'serve',
        '--stdio',
        '--exclusive-data-home',
      ]);
      expect(context.startedEnvironment?['LICOUP_HOME'], '');
      expect(context.startedEnvironment?['LICOUP_PORTABLE_DIR'], '');
      expect(context.startedEnvironment?['PATH'], '/synthetic/bin');
    },
  );

  test(
    'one-shot sends one standard request and reads only admitted phase diagnostics',
    () async {
      final process = _DataHomeProcess();
      final context = _ProcessContext(process);
      final phases = <String>[];
      final result = await DataHomeExecutor(
        context,
      ).relocate('/synthetic/destination', onPhase: phases.add);
      expect(process.request, {
        'jsonrpc': '2.0',
        'id': isA<int>(),
        'method': 'data.home.relocate',
        'params': {
          'destinationParent': '/synthetic/destination',
          'confirmed': true,
        },
      });
      expect(result, {'status': 'relocated'});
      expect(phases, ['copying-data']);
    },
  );

  test('status uses normal environment and normal serve process', () async {
    final process = _DataHomeProcess();
    final context = _ProcessContext(process);
    await DataHomeExecutor(context).status();
    expect(context.startedArguments, ['serve', '--stdio']);
    expect(context.normalEnvironmentBuilds, 1);
    expect(process.request['method'], 'data.home.status');
  });

  test(
    'backup uses exclusive process without discarding its selected data home',
    () async {
      final process = _DataHomeProcess();
      final context = _ProcessContext(process);
      await DataHomeExecutor(context).executeExclusive('cli.execute', {
        'args': ['backup', 'export', '--json'],
      });
      expect(context.startedArguments, [
        'serve',
        '--stdio',
        '--exclusive-data-home',
      ]);
      expect(context.startedEnvironment?['LICOUP_HOME'], '/old/root');
      expect(process.request['method'], 'cli.execute');
    },
  );
  test(
    'oversized stdout is drained without cancelling a submitted move',
    () async {
      final process = _DataHomeProcess(oversizedStdout: maxRpcFrameBytes + 1);
      final executor = DataHomeExecutor(_ProcessContext(process));

      final error = await _captureError(
        executor.relocate('/synthetic/destination'),
      );

      expect(process.stdoutBytesRead, maxRpcFrameBytes + 1);
      expect(process.killCount, 0);
      expect(error, isA<LicoClientRpcException>());
      expect((error as LicoClientRpcException).code, 'response_too_large');
    },
  );

  test(
    'oversized progress stderr is drained without cancelling a submitted move',
    () async {
      final process = _DataHomeProcess(
        oversizedStderr: maxDataHomeStderrBytes + 1,
      );
      final executor = DataHomeExecutor(_ProcessContext(process));

      final error = await _captureError(
        executor.relocate('/synthetic/destination'),
      );

      expect(process.stderrBytesRead, maxDataHomeStderrBytes + 1);
      expect(process.killCount, 0);
      expect(error, isA<LicoClientRpcException>());
      expect((error as LicoClientRpcException).code, 'stderr_too_large');
    },
  );
}

Future<Object?> _captureError<T>(Future<T> operation) async {
  try {
    await operation;
    return null;
  } on Object catch (error) {
    return error;
  }
}

final class _ProcessContext
    implements NativeCliProcessContext, NativeCliDataHomeMutationContext {
  _ProcessContext(this.process);

  final _DataHomeProcess process;
  var normalEnvironmentBuilds = 0;
  var dataHomeEnvironmentBuilds = 0;
  List<String>? startedArguments;
  Map<String, String>? startedEnvironment;

  @override
  Duration get requestTimeout => const Duration(seconds: 1);

  @override
  Future<Map<String, String>?> buildEnvironment() async {
    normalEnvironmentBuilds += 1;
    return const {'LICOUP_HOME': '/old/root'};
  }

  @override
  Future<Map<String, String>?> buildDataHomeMutationEnvironment() async {
    dataHomeEnvironmentBuilds += 1;
    return const {
      'LICOUP_HOME': '/old/root',
      'LICOUP_PORTABLE_DIR': '/older/root',
      'PATH': '/synthetic/bin',
    };
  }

  @override
  Future<File?> resolveCliBinary() async => File('/synthetic/licoup');

  @override
  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? environment, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    startedArguments = arguments;
    startedEnvironment = environment;
    return process;
  }
}

final class _DataHomeProcess extends Fake implements Process {
  _DataHomeProcess({this.oversizedStdout, this.oversizedStderr}) {
    stdin = IOSink(input.sink);
    input.stream.transform(utf8.decoder).transform(const LineSplitter()).listen(
      (line) {
        request = jsonDecode(line) as Map<String, dynamic>;
      },
      onDone: _finish,
    );
  }

  final int? oversizedStdout;
  final int? oversizedStderr;
  final input = StreamController<List<int>>();
  final output = StreamController<List<int>>();
  final errors = StreamController<List<int>>();
  final exited = Completer<int>();
  @override
  late final IOSink stdin;
  late Map<String, dynamic> request;
  var stdoutBytesRead = 0;
  var stderrBytesRead = 0;
  var killCount = 0;

  @override
  Stream<List<int>> get stdout => output.stream.map((chunk) {
    stdoutBytesRead += chunk.length;
    return chunk;
  });

  @override
  Stream<List<int>> get stderr => errors.stream.map((chunk) {
    stderrBytesRead += chunk.length;
    return chunk;
  });

  @override
  Future<int> get exitCode => exited.future;

  @override
  int get pid => 42;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    killCount += 1;
    return true;
  }

  void _finish() {
    if (oversizedStdout case final size?) {
      output.add(List<int>.filled(size, 0, growable: false));
    } else {
      output.add(
        utf8.encode(
          '${jsonEncode({
            'jsonrpc': '2.0',
            'id': request['id'],

            'result': {'status': 'relocated'},
          })}\n',
        ),
      );
    }
    if (oversizedStderr case final size?) {
      errors.add(List<int>.filled(size, 120, growable: false));
    }
    if (oversizedStderr == null) {
      errors.add(
        utf8.encode(
          'LICOUP_DATA_HOME_PHASE=copying-data\nprivate diagnostics\n',
        ),
      );
    }
    unawaited(output.close());
    unawaited(errors.close());
    exited.complete(0);
  }
}
