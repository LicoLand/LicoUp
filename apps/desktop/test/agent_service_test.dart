import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:licoup/src/platform/native_client/agent_service.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/contracts/conversation_native_port.dart';

import 'stdio_transport_flow_control/transport_fixture.dart';

var _synthSeq = 0;
String _synth(String label) => '$label-${_synthSeq++}';

final svPrivatePathCanary = _synth('private-path-canary');
final svPrivateRequestCanary = _synth('private-request-canary');
final svPrivateSetupCanary = _synth('private-setup-canary');
final svPrivateProcessDetailCanary = _synth('private-process-detail-canary');

void main() {
  test('target candidate parses target adapter scan shape', () {
    final target = TargetCandidate.fromJson({
      'target': 'opencode',
      'label': 'OpenCode',
      'kind': 'cli',
      'status': 'detected',
      'configured': false,
      'confidence': 0.72,
      'detail': 'OpenCode local agent configuration',
      'configPath': 'test-data/opencode.jsonc',
      'binaryPath': 'test-binary-opencode',
      'historyRoots': ['test-data/opencode-history'],
      'adapterStatus': 'skeleton',
      'manual': true,
    });

    expect(target.target, 'opencode');
    expect(target.label, 'OpenCode');
    expect(target.configured, isFalse);
    expect(target.configPath, 'test-data/opencode.jsonc');
    expect(target.binaryPath, 'test-binary-opencode');
    expect(target.historyRoots, ['test-data/opencode-history']);
    expect(target.adapterStatus, 'skeleton');
    expect(target.manual, isTrue);
  });

  test('uses injected binary path in CLI execution', () async {
    final tempDir = await Directory.systemTemp.createTemp('lico-cli-binary-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cliPath = File('${tempDir.path}/licoup');
    final captured = <String>[];
    final agentService = AgentService(
      resolveCliBinary: () async => cliPath,
      runCliExecutable: (executable, args, env) {
        captured.add('$executable:${args.join(' ')}');
        return Future.value(
          ProcessResult(
            0,
            0,
            jsonEncode({
              'ok': true,
              'candidates': [
                {
                  'target': 'opencode',
                  'label': 'OpenCode',
                  'kind': 'cli',
                  'status': 'detected',
                  'configured': true,
                  'confidence': 0.88,
                  'configPath': 'test-data/opencode',
                  'adapterStatus': 'implemented',
                  'manual': true,
                },
                {
                  'target': 'openclaw',
                  'label': 'OpenClaw',
                  'kind': 'cli',
                  'status': 'not-detected',
                  'configured': false,
                  'confidence': 0.15,
                  'adapterStatus': 'unsupported',
                },
              ],
            }),
            '',
          ),
        );
      },
    );

    final targets = await agentService.scanTargets();

    expect(targets, hasLength(1));
    expect(targets.single.target, 'opencode');
    expect(targets.single.configured, isTrue);
    expect(captured.single, contains('targets scan'));
    expect(captured.single, contains('--include-accessible-environments true'));
    expect(captured.single, contains('--include-history-model-catalog false'));
  });

  test('sends private runtime request over stdin instead of argv', () async {
    final svStdinCanary = _synth('stdin-canary');
    if (Platform.isWindows) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-cli-stdin-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cliPath = File('${tempDir.path}/licoup');
    await cliPath.writeAsString('''#!/bin/sh
body=\$(cat)
if [ "\$body" = '{"text":"$svStdinCanary"}' ]; then
  printf '{"ok":true,"sawStdin":true}'
else
  printf '{"ok":false,"sawStdin":false}'
fi
''');
    final chmod = await Process.run('chmod', ['+x', cliPath.path]);
    expect(chmod.exitCode, 0);
    final agentService = AgentService(resolveCliBinary: () async => cliPath);

    final result = await agentService.runCliWithStdin(const [
      'agent',
      'message',
      'send',
      '--stdin-json',
      'true',
    ], '{"text":"$svStdinCanary"}');

    expect(result, {'ok': true, 'sawStdin': true});
  });

  test(
    'catalog snapshots use structured RPC without catalog bytes in argv',
    () async {
      final transport = _RecordingStructuredTransport();
      final agentService = AgentService(
        stdioRpcTransport: transport,
        persistentStdioRpcEnabled: true,
      );
      addTearDown(agentService.dispose);

      final result = await agentService.runCatalogCommand(
        'refresh',
        params: const {
          'partitionKey': 'opaque-a',
          'tools': [
            {'name': 'upstream.synthetic'},
          ],
        },
      );

      expect(result['outcome'], 'replaced');
      expect(transport.method, 'catalog.refresh');
      expect(transport.params['tools'], hasLength(1));
      expect(transport.executeCalls, isEmpty);
    },
  );

  test('redacts process start details from private runtime errors', () async {
    final agentService = AgentService(
      resolveCliBinary: () async => File('/$svPrivatePathCanary/licoup'),
      startCliExecutable: (executable, args, env) async {
        throw ProcessException(executable, args, svPrivateProcessDetailCanary);
      },
    );

    try {
      await agentService.runCliWithStdin(const [
        'agent',
        'message',
        'send',
        '--stdin-json',
        'true',
      ], '{"text":"$svPrivateRequestCanary"}');
      fail('expected the private runtime request to fail');
    } catch (error) {
      final message = error.toString();
      expect(message, contains('licoup executable could not be started'));
      expect(message, isNot(contains(svPrivatePathCanary)));
      expect(message, isNot(contains(svPrivateProcessDetailCanary)));
      expect(message, isNot(contains(svPrivateRequestCanary)));
    }
  });

  test('bounds private runtime input before starting the sidecar', () async {
    var started = false;
    final agentService = AgentService(
      startCliExecutable: (executable, args, env) async {
        started = true;
        throw StateError('must not start');
      },
    );

    await expectLater(
      agentService.runCliWithStdin(const [
        'agent',
        'message',
        'send',
        '--stdin-json',
        'true',
      ], List<String>.filled(1024 * 1024 + 1, 'x').join()),
      throwsA(
        predicate((error) => error.toString().contains('request is too large')),
      ),
    );
    expect(started, isFalse);
  });

  test('times out and terminates a stalled private runtime sidecar', () async {
    if (Platform.isWindows) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-cli-timeout-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cliPath = File('${tempDir.path}/licoup');
    await cliPath.writeAsString('''#!/bin/sh
exec sleep 5
''');
    final chmod = await Process.run('chmod', ['+x', cliPath.path]);
    expect(chmod.exitCode, 0);
    final agentService = AgentService(
      resolveCliBinary: () async => cliPath,
      privateRuntimeTimeout: const Duration(milliseconds: 100),
    );

    await expectLater(
      agentService.runCliWithStdin(const [
        'agent',
        'message',
        'send',
        '--stdin-json',
        'true',
      ], '{"text":"timeout-canary"}'),
      throwsA(
        predicate((error) => error.toString().contains('request timed out')),
      ),
    );
  });

  test(
    'fails typed when no bundled binary is discovered, never falling back to PATH',
    () async {
      final captured = <String>[];
      final agentService = AgentService(
        resolveCliBinary: () async => null,
        runCliExecutable: (executable, args, env) {
          captured.add(executable);
          return Future.value(ProcessResult(1, 0, '{"ok":true}', ''));
        },
      );

      await expectLater(
        agentService.restoreSnapshot('snapshot-codex-1'),
        throwsA(anything),
      );
      expect(captured, isEmpty);
    },
  );

  test('addTarget passes optional manual history root', () async {
    final captured = <List<String>>[];
    final agentService = AgentService(
      resolveCliBinary: () async => File('/synthetic/licoup'),
      runCliExecutable: (executable, args, env) {
        captured.add(List<String>.from(args));
        return Future.value(ProcessResult(0, 0, '{"ok":true}', ''));
      },
    );

    await agentService.addTarget(
      target: 'codex',
      configPath: ' test-data/codex.toml ',
      binaryPath: ' test-binary-codex ',
      historyRoot: ' /archives/codex ',
    );

    expect(captured.single, [
      'targets',
      'add',
      '--target',
      'codex',
      '--config-path',
      'test-data/codex.toml',
      '--binary-path',
      'test-binary-codex',
      '--history-root',
      '/archives/codex',
    ]);
  });

  test('wraps licoup execution failure as an exception', () async {
    final agentService = AgentService(
      resolveCliBinary: () async => File('/synthetic/licoup'),
      runCliExecutable: (executable, args, env) {
        return Future.value(ProcessResult(1, 1, '', 'cli failed'));
      },
    );

    await expectLater(
      agentService.inspectTarget('codex'),
      throwsA(
        isA<Exception>()
            .having(
              (e) => e.toString(),
              'message',
              contains('licoup command failed'),
            )
            .having(
              (e) => e.toString(),
              'redaction',
              isNot(contains('cli failed')),
            ),
      ),
    );
  });

  test(
    'builds action command arguments and trims optional parameters',
    () async {
      final captured = <List<String>>[];
      final agentService = AgentService(
        resolveCliBinary: () async => File('/synthetic/licoup'),
        runCliExecutable: (executable, args, env) {
          captured.add(List<String>.from(args));
          return Future.value(
            ProcessResult(
              0,
              0,
              jsonEncode({
                'ok': true,
                'snapshots': <Map<String, Object?>>[],
                'pairings': <Map<String, Object?>>[],
                'skills': <Map<String, Object?>>[],
                'profiles': <Map<String, Object?>>[],
              }),
              '',
            ),
          );
        },
      );

      await agentService.listSnapshots(target: 'codex');
      await agentService.listPairings(agent: 'codex');
      await agentService.requestPairing(agent: 'codex', target: 'manual');
      await agentService.approvePairing(agent: 'codex');
      await agentService.revokePairing(agent: 'codex');
      await agentService.listSkills(agent: 'codex');
      expect(captured[0], ['snapshots', 'list', '--target', 'codex']);
      expect(captured[1], ['agents', 'pair', 'list', '--agent', 'codex']);
      expect(captured[2], [
        'agents',
        'pair',
        'request',
        '--agent',
        'codex',
        '--target',
        'manual',
      ]);
      expect(captured[3], ['agents', 'pair', 'approve', '--agent', 'codex']);
      expect(captured[4], ['agents', 'pair', 'revoke', '--agent', 'codex']);
      expect(captured[5], ['skill', 'list', '--agent', 'codex']);
    },
  );

  test('returns empty list when list output is invalid', () async {
    final agentService = AgentService(
      resolveCliBinary: () async => File('/synthetic/licoup'),
      runCliExecutable: (executable, args, env) {
        return Future.value(
          ProcessResult(
            0,
            0,
            jsonEncode({'ok': true, 'pairings': 'broken'}),
            '',
          ),
        );
      },
    );

    final pairings = await agentService.listPairings(agent: 'codex');
    expect(pairings, isEmpty);
  });

  test(
    'service shares one bridge across CLI and semantic conversation calls',
    () async {
      final context = SyntheticProcessContext((request) {
        switch (request.method) {
          case 'cli.execute':
            expect(request.params['args'], [
              'state',
              'get',
              'settings',
              '--json',
            ]);
            request.reply({'collection': 'settings'});
          case 'agent.conversation.open':
            request.reply({'sessionId': 'synthetic-session'});
          case 'agent.conversation.send':
            request.notify(1, {
              'event': 'agent.message.chunk',
              'text': 'synthetic',
            });
            request.reply({'ok': true});
          default:
            fail('Unexpected method ${request.method}');
        }
      });
      final service = AgentService(processContext: context);
      addTearDown(service.dispose);
      expect(context.startCount, 0);
      expect(await service.runCli(['state', 'get', 'settings']), {
        'collection': 'settings',
      });
      const scope = AgentConversationSessionScope(agentId: 'synthetic');
      expect(await service.conversationNativePort.open(scope), {
        'sessionId': 'synthetic-session',
      });
      expect(
        await service.conversationNativePort
            .send(scope, text: 'synthetic')
            .toList(),
        [
          {'event': 'agent.message.chunk', 'text': 'synthetic'},
          {'event': 'done', 'ok': true},
        ],
      );
      expect(context.startCount, 1);
      await service.dispose();
      await service.dispose();
    },
  );

  test(
    'authorization failures retain their classification, never the diagnostic',
    () async {
      final context = SyntheticProcessContext(
        (request) => request.error({'code': 'authorization_required'}),
      );
      final service = AgentService(processContext: context);
      addTearDown(service.dispose);
      await expectLater(
        service.runCli(['mobile', 'relay', 'commands', 'sync']),
        throwsA(
          isA<LicoClientRpcException>()
              .having((e) => e.authorizationRequired, 'authorization', true)
              .having(
                (e) => e.toString(),
                'redaction',
                isNot(contains('private diagnostic')),
              ),
        ),
      );
    },
  );
  test('macOS conversation RPC fails closed on out-of-order frames', () async {
    if (!Platform.isMacOS) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-rpc-order-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cli = File('${tempDir.path}/licoup');
    await _writeExecutable(cli, r'''#!/bin/sh
while IFS= read -r line; do
  id=$(printf '%s' "$line" | sed -E 's/.*"id":([0-9]+).*/\1/')
  printf '{"jsonrpc":"2.0","method":"licoup.stream.event","params":{"topic":"conversation","requestId":%s,"sequence":2,"event":{"event":"agent.message.chunk","sessionId":"native-session","turnId":"turn-1","payload":{"text":"invalid"}}}}\n' "$id"
done
''');
    final service = AgentService(
      dataDirectory: () async => tempDir.path,
      resolveCliBinary: () async => cli,
    );
    addTearDown(service.dispose);

    await expectLater(
      service.conversationNativePort
          .send(
            const AgentConversationSessionScope(agentId: 'claude-code'),
            text: 'one',
          )
          .toList(),
      throwsA(
        isA<NativeConversationException>().having(
          (error) => error.code,
          'code',
          'invalid_response',
        ),
      ),
    );
  });

  test(
    'macOS conversation RPC fails closed on oversized event frame',
    () async {
      if (!Platform.isMacOS) {
        return;
      }
      final tempDir = await Directory.systemTemp.createTemp('lico-rpc-output-');
      addTearDown(() => tempDir.delete(recursive: true));
      final cli = File('${tempDir.path}/licoup');
      await _writeExecutable(cli, r'''#!/bin/sh
if IFS= read -r line; then
  head -c 16777216 /dev/zero | tr '\000' x
  printf '\n'
fi
''');
      final service = AgentService(
        dataDirectory: () async => tempDir.path,
        resolveCliBinary: () async => cli,
      );
      addTearDown(service.dispose);

      await expectLater(
        service.conversationNativePort
            .send(
              const AgentConversationSessionScope(agentId: 'claude-code'),
              text: 'one',
            )
            .toList(),
        throwsA(
          isA<NativeConversationException>().having(
            (error) => error.code,
            'code',
            'transport_failed',
          ),
        ),
      );
    },
  );

  test('macOS stdio RPC redacts setup failures', () async {
    final svPrivateBinaryCanary = _synth('private-binary-canary');
    if (!Platform.isMacOS) {
      return;
    }
    final service = AgentService(
      dataDirectory: () async {
        throw StateError(svPrivateSetupCanary);
      },
      resolveCliBinary: () async => File('/$svPrivateBinaryCanary/licoup'),
    );
    addTearDown(service.dispose);

    Object? caught;
    try {
      await service.runCli(const ['state', 'get', 'settings']);
    } on Object catch (error) {
      caught = error;
    }

    expect(caught, isA<LicoClientRpcException>());
    final rpcError = caught! as LicoClientRpcException;
    expect(rpcError.code, 'setup_failed');
    expect(rpcError.toString(), isNot(contains(svPrivateSetupCanary)));
    expect(rpcError.toString(), isNot(contains(svPrivateBinaryCanary)));
  });

  test('macOS stdio RPC never retries a request after writing it', () async {
    if (!Platform.isMacOS) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-rpc-once-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cli = File('${tempDir.path}/licoup');
    final marker = File('${tempDir.path}/rpc-events.log');
    await _writeExecutable(cli, r'''#!/bin/sh
dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
marker="$dir/rpc-events.log"
printf 'started\n' >> "$marker"
if IFS= read -r line; then
  printf 'received\n' >> "$marker"
fi
exit 0
''');
    final service = AgentService(
      dataDirectory: () async => tempDir.path,
      resolveCliBinary: () async => cli,
    );
    addTearDown(service.dispose);

    await expectLater(
      service.runCli(const ['state', 'set', 'settings', '{}']),
      throwsA(
        isA<LicoClientRpcException>().having(
          (error) => error.code,
          'code',
          'transport_failed',
        ),
      ),
    );

    final events = await marker.readAsLines();
    expect(events.where((event) => event == 'started'), hasLength(1));
    expect(events.where((event) => event == 'received'), hasLength(1));
  });

  test('macOS stdio RPC rejects oversized args before process start', () async {
    if (!Platform.isMacOS) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-rpc-input-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cli = File('${tempDir.path}/licoup');
    final marker = File('${tempDir.path}/started');
    await _writeExecutable(cli, r'''#!/bin/sh
dir=$(CDPATH= cd "$(dirname "$0")" && pwd)
touch "$dir/started"
exit 0
''');
    final service = AgentService(
      dataDirectory: () async => tempDir.path,
      resolveCliBinary: () async => cli,
    );
    addTearDown(service.dispose);
    final oversizedArg = String.fromCharCodes(
      Uint8List(1024 * 1024 + 1)..fillRange(0, 1024 * 1024 + 1, 0x78),
    );

    await expectLater(
      service.runCli(['state', 'set', 'settings', oversizedArg]),
      throwsA(
        isA<LicoClientRpcException>().having(
          (error) => error.code,
          'code',
          'invalid_request',
        ),
      ),
    );

    expect(await marker.exists(), isFalse);
  });

  test('macOS stdio RPC timeout terminates the persistent process', () async {
    if (!Platform.isMacOS) {
      return;
    }
    final tempDir = await Directory.systemTemp.createTemp('lico-rpc-timeout-');
    addTearDown(() => tempDir.delete(recursive: true));
    final cli = File('${tempDir.path}/licoup');
    await _writeExecutable(cli, r'''#!/bin/sh
if IFS= read -r line; then
  exec sleep 5
fi
''');
    final service = AgentService(
      dataDirectory: () async => tempDir.path,
      resolveCliBinary: () async => cli,
      privateRuntimeTimeout: const Duration(milliseconds: 100),
    );
    addTearDown(service.dispose);

    await expectLater(
      service.runCli(const ['state', 'get', 'settings']),
      throwsA(
        isA<LicoClientRpcException>().having(
          (error) => error.code,
          'code',
          'timeout',
        ),
      ),
    );
  });
}

final class _RecordingStructuredTransport implements NativeStdioRpcTransport {
  String method = '';
  Map<String, dynamic> params = const {};
  final List<List<String>> executeCalls = [];

  @override
  Future<void> dispose() async {}

  @override
  Future<Map<String, dynamic>> execute(List<String> arguments) async {
    executeCalls.add(List<String>.from(arguments));
    return {'ok': true};
  }

  @override
  Future<Map<String, dynamic>> executeStructured(
    String method,
    Map<String, dynamic> params,
  ) async {
    this.method = method;
    this.params = Map<String, dynamic>.from(params);
    return {'outcome': 'replaced'};
  }

  @override
  Stream<Map<String, dynamic>> streamConversation(
    Map<String, dynamic> request,
  ) => const Stream.empty();
}

Future<void> _writeExecutable(File file, String source) async {
  await file.writeAsString(source);
  final chmod = await Process.run('chmod', ['+x', file.path]);
  expect(chmod.exitCode, 0);
}
