import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/controller/client_controller.dart';
import 'package:licoup/src/application/features/navigation/controller/client_current_view_tracker.dart';
import 'package:licoup/src/contracts/agent_dispatch_lane.dart';
import 'package:licoup/src/contracts/client_conversation_models.dart';
import 'package:licoup/src/contracts/generated/client_state.g.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';
import 'package:licoup/src/platform/native_client/agent_service.dart';
import 'package:licoup/src/platform/native_client/agent_service_stdio_rpc.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';
import 'package:licoup/src/platform/native_client/native_cli_runtime_context.dart';
import 'package:licoup/src/platform/native_client/native_project_management_gateway.dart';
import 'package:path/path.dart' as p;

void main() {
  late _Sandbox sandbox;
  late AgentService service;
  late NativeStdioRpcClient rpc;

  setUp(() async {
    sandbox = _Sandbox(
      _binary(),
      await Directory.systemTemp.createTemp('licoup-rpc-'),
    );
    rpc = NativeStdioRpcClient(processContext: sandbox);
    service = AgentService(
      processContext: sandbox,
      stdioRpcTransport: rpc,
      persistentStdioRpcEnabled: true,
    );
    addTearDown(() async {
      try {
        await service.dispose();
        // Drain the sandbox-owned host even if a test failed mid-subscription.
        final stop = await sandbox.run(['rpc', 'conversation-host', '--stop']);
        expect(stop.exitCode, 0);
      } finally {
        await sandbox.root.delete(recursive: true);
      }
    });
  });

  if (Platform.environment['LICOUP_VERIFY_RECEIPT'] case final String receipt) {
    test(
      'built-in Agent echoes a live model receipt',
      () async {
        final controller = ClientController(
          portableData: PortableDataRoot(dataDirectoryOverride: sandbox.home),
          agentService: service,
        );
        addTearDown(controller.close);
        final project = await Directory(
          p.join(sandbox.root.path, 'project'),
        ).create();
        final result = await controller.conversationGateway.send(
          agentId: 'lico-agent',
          text: 'Reply with exactly this receipt, without tools: $receipt',
          sessionId: '',
          bind: AgentDispatchBind(
            workingDirectory: await project.resolveSymbolicLinks(),
            model: 'gemma4:e4b',
            licoProfile: 'base',
            gatewayPort: int.parse(
              Platform.environment['LICOUP_VERIFY_GATEWAY_PORT']!,
            ),
          ),
        );
        expect(
          result.ok,
          true,
          reason: '${result.failureCode}: ${result.errorMessage}',
        );
        expect(result.raw['driverId'], 'lico-agent-rpc');
        expect(result.raw['agentId'], 'lico-agent');
        expect(result.raw['model'], 'gemma4:e4b');
        expect(result.raw['output'], contains(receipt));
        expect(result.sessionId, isNotEmpty);
        expect(sandbox.starts, [
          ['serve', '--stdio'],
        ]);
      },
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }

  test(
    'fresh home admits ping, typed state, CLI parity and conversation discovery',
    () async {
      expect(sandbox.home.existsSync(), isFalse);
      expect(await rpc.executeStructured('rpc.ping', {}), {
        'ok': true,
        'protocol': 'jsonrpc-2.0',
      });
      const get = ClientStateGetRequest(
        collection: ClientStateCollection.settings,
      );
      final initial = await service.getClientState(get);
      expect(initial.document.content['items'], isEmpty);
      final saved = await service.setClientState(
        ClientStateSetRequest(
          collection: get.collection,
          document: ClientStateDocument(
            schemaVersion: clientStateSchemaVersion,
            collection: get.collection,
            content: {
              'items': [
                {'fixture': 'desktop'},
              ],
              'extension': 42,
            },
          ),
        ),
      );
      const args = ['state', 'get', '--collection', 'settings'];
      final desktop = await service.runCli(args);
      expect(desktop, await sandbox.cli([...args, '--json']));
      expect(desktop['document'], saved.document.toJson());
      expect(
        await service.conversationNativePort.active(agentId: 'codex'),
        containsPair('turns', isEmpty),
      );
      expect(sandbox.starts, [
        ['serve', '--stdio'],
      ]);
      expect(await sandbox.defaultHome.exists(), isFalse);
    },
  );

  test(
    'project management gateway reads the real empty registry cleanly',
    () async {
      final gateway = NativeProjectManagementGateway(agentService: service);
      expect(await gateway.listProjects(), isEmpty);
    },
  );

  test(
    'future state JSON survives RPC and CLI reads and an unrelated typed write',
    () async {
      final disk = File(
        p.join(sandbox.home.path, 'client-state', 'settings.json'),
      );
      const future = {
        'collection': 'settings',
        'schemaVersion': '99.99.99',
        'extra': {'nested': true},
        'items': [
          {
            'unknownField': [1, 2, 3],
          },
        ],
      };
      await sandbox.cli([
        'state',
        'set',
        '--collection',
        'settings',
        '--document',
        jsonEncode(future),
        '--json',
      ]);
      final original = await disk.readAsString();
      expect(jsonDecode(original), future);
      expect(
        (await rpc.executeStructured('state.get', {
          'collection': 'settings',
        }))['document'],
        future,
      );
      final typed = await service.getClientState(
        const ClientStateGetRequest(collection: ClientStateCollection.settings),
      );
      expect(typed.document.schemaVersion, '99.99.99');
      expect(typed.document.content['extra'], {'nested': true});
      expect(typed.document.content['items'], future['items']);
      await service.setClientState(
        ClientStateSetRequest(
          collection: ClientStateCollection.pins,
          document: ClientStateDocument(
            collection: ClientStateCollection.pins,
            schemaVersion: clientStateSchemaVersion,
            content: {'items': <Object?>[]},
          ),
        ),
      );
      expect(
        (await service.runCli(['state', 'get', 'settings']))['document'],
        future,
      );
      expect(await disk.readAsString(), original);
    },
  );

  test(
    'desktop startup over the real binary initializes and selects Local',
    () async {
      final tracker = ClientCurrentViewTracker();
      final controller = ClientController(
        portableData: PortableDataRoot(dataDirectoryOverride: sandbox.home),
        agentService: service,
        currentViewTracker: tracker,
      );
      addTearDown(() async {
        await controller.close();
        await tracker.flush();
        tracker.dispose();
      });

      await controller.initializeWithOptions(runBackgroundSteps: false);

      expect(controller.initialized, isTrue, reason: controller.lastError);
      expect(controller.lastError, '');
      expect(
        controller.clientConversationController.groupConversations.map(
          (conversation) => conversation.id,
        ),
        contains(ClientConversation.defaultLocalAgentGroupId),
      );
      await controller.clientConversationController.selectConversation(
        ClientConversation.defaultLocalAgentGroupId,
      );
      expect(controller.clientConversationController.failureCode, '');
      await controller.close();
      expect(await sandbox.defaultHome.exists(), isFalse);
    },
    skip: Platform.isWindows
        ? 'Windows login registrations are not isolated by the sandbox home.'
        : false,
  );

  test(
    'exclusive relocation preserves state and recovery repoints the sandbox locator',
    () async {
      final source = sandbox.defaultHome;
      final sourceState = File(
        p.join(source.path, 'client-state', 'kept.json'),
      );
      const contents = '{"fixture":"keep me"}';
      await sourceState.create(recursive: true);
      await sourceState.writeAsString(contents);
      final destinationParent = await Directory(
        p.join(sandbox.root.path, 'destination'),
      ).create();
      final destination = Directory(
        p.join(await destinationParent.resolveSymbolicLinks(), 'LicoUp'),
      );
      expect(await sandbox.locator.exists(), isFalse);

      final relocated = await service.relocateDataHome(destinationParent.path);
      expect(relocated, {
        'status': 'relocated',
        'previousDataHome': source.path,
        'dataHome': destination.path,
      });
      expect(await sandbox.locator.readAsString(), '${destination.path}\n');
      expect(await sourceState.readAsString(), contents);
      const statePath = ['client-state', 'kept.json'];
      expect(
        await File(p.joinAll([destination.path, ...statePath])).readAsString(),
        contents,
      );

      final recovered = await destination.rename(
        p.join(destination.parent.path, 'recovered'),
      );
      expect(await service.recoverDataHome(recovered.path), {
        'status': 'recovered',
      });
      expect(await sandbox.locator.readAsString(), '${recovered.path}\n');
      expect(await destination.exists(), isFalse);
      expect(
        await File(p.joinAll([recovered.path, ...statePath])).readAsString(),
        contents,
      );
      expect(sandbox.starts, [
        ['serve', '--stdio', '--exclusive-data-home'],
        ['serve', '--stdio', '--exclusive-data-home'],
      ]);
      expect(await sandbox.home.exists(), isFalse);
    },
    skip: Platform.isWindows
        ? 'Windows login registrations are not isolated by the sandbox home.'
        : false,
  );

  test(
    'one-shot catalog update notifies a live subscription without blocking other calls',
    () async {
      final initial = Completer<Map<String, dynamic>>();
      final change = Completer<Map<String, dynamic>>();
      final subscription = service
          .observeCatalog('fixture')
          .listen(
            (event) {
              if (!initial.isCompleted) {
                initial.complete(event);
              } else if (!change.isCompleted) {
                change.complete(event);
              }
            },
            onError: (Object error, StackTrace stack) {
              if (!initial.isCompleted) {
                initial.completeError(error, stack);
              } else if (!change.isCompleted) {
                change.completeError(error, stack);
              }
            },
          );
      addTearDown(subscription.cancel);
      expect(await initial.future, {
        'observed': false,
        'uiObservedRevision': -1,
      });
      final (ping, status) = await (
        rpc.executeStructured('rpc.ping', {}),
        service.dataHomeStatus(),
      ).wait;
      expect(ping['ok'], true);
      expect(status, containsPair('status', 'available'));
      expect(
        await sandbox.cli([
          'catalog',
          'refresh',
          '--params',
          jsonEncode({
            'partitionKey': 'fixture',
            'sourceRevision': 1,
            'catalogRevision': 'fixture-revision',
            'audienceRevision': 1,
            'tools': [
              {'name': 'fixture-tool'},
            ],
          }),
          '--json',
        ]),
        containsPair('outcome', 'replaced'),
      );
      expect(await change.future, {'changed': true});
      final snapshot = await service.runCatalogCommand(
        'list',
        params: {'partitionKey': 'fixture'},
      );
      expect(snapshot['tools'], contains(containsPair('name', 'fixture-tool')));
      await subscription.cancel();
      expect(
        await rpc.executeStructured('rpc.ping', {}),
        containsPair('ok', true),
      );
    },
  );

  test(
    'structured errors retain error.data.code and leave the shared pipe usable',
    () async {
      await expectLater(
        rpc.executeStructured('state.get', {
          'collection': 'settings',
          'portableDataDir': 'not-allowed',
        }),
        throwsA(
          isA<LicoClientRpcException>()
              .having((e) => e.code, 'code', 'invalid_params')
              .having(
                (e) => e.clientError?.code.wireName,
                'typed code',
                'invalid_params',
              ),
        ),
      );
      expect(
        await rpc.executeStructured('rpc.ping', {}),
        containsPair('ok', true),
      );
      expect(sandbox.starts, hasLength(1));
    },
  );
}

File _binary() {
  final override = Platform.environment['LICOUP_CLI_BIN'];
  if (override != null && override.isNotEmpty) {
    final binary = File(override);
    if (!binary.existsSync()) throw StateError('Explicit CLI binary not found');
    return binary.absolute;
  }
  final stagedTarget = resolveNativeCliTarget(
    operatingSystem: Platform.operatingSystem,
    version: Platform.version,
    environment: Platform.environment,
    uname: () {
      try {
        final result = Process.runSync('/usr/bin/uname', ['-m']);
        return result.exitCode == 0 ? result.stdout.toString() : '';
      } on ProcessException {
        return '';
      }
    },
  );
  final result = Process.runSync('node', [
    'scripts/run-macos-client.mjs',
    '--resolve-only',
    ?stagedTarget,
  ]);
  if (result.exitCode != 0) throw StateError(result.stderr.toString());
  return File(result.stdout.toString().trim()).absolute;
}

final class _Sandbox implements NativeCliProcessContext {
  _Sandbox(this.binary, this.root);
  final File binary;
  final Directory root;
  Directory get home => Directory(p.join(root.path, 'selected'));
  Directory get defaultHome => Directory(p.join(root.path, '.lico-up'));
  File get locator => File(
    Platform.isMacOS
        ? p.join(
            root.path,
            'Library',
            'Application Support',
            'LicoUp',
            'data-home',
          )
        : p.join(root.path, 'licoup', 'data-home'),
  );
  final starts = <List<String>>[];
  Map<String, String> get environment => {
    'LICOUP_HOME': home.path,
    'HOME': root.path,
    'USERPROFILE': root.path,
    'LICOUP_PORTABLE_DIR': p.join(root.path, 'unused'),
    'APPDATA': root.path,
    'LOCALAPPDATA': root.path,
    'XDG_CONFIG_HOME': root.path,
    if (Platform.environment['SYSTEMROOT'] case final String value)
      'SYSTEMROOT': value,
    if (Platform.environment['PATH'] case final String value) 'PATH': value,
    'TMPDIR': root.path,
    'TEMP': root.path,
    'TMP': root.path,
  };
  @override
  Duration get requestTimeout => const Duration(seconds: 20);
  @override
  Future<File?> resolveCliBinary() async => binary;
  @override
  Future<Map<String, String>> buildEnvironment() async => environment;
  @override
  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? env, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) {
    final exclusive = arguments.contains('--exclusive-data-home');
    expect(env?['LICOUP_HOME'], exclusive ? '' : home.path);
    expect(
      env?['LICOUP_PORTABLE_DIR'],
      exclusive ? '' : p.join(root.path, 'unused'),
    );
    for (final variable in [
      'HOME',
      'USERPROFILE',
      'XDG_CONFIG_HOME',
      'APPDATA',
    ]) {
      expect(env?[variable], root.path, reason: 'sandbox child $variable');
    }
    starts.add(List.of(arguments));
    return Process.start(
      executable,
      arguments,
      environment: env,
      mode: mode,
      workingDirectory: root.path,
      includeParentEnvironment: false,
    );
  }

  Future<ProcessResult> run(List<String> args) => Process.run(
    binary.path,
    args,
    workingDirectory: root.path,
    environment: environment,
    includeParentEnvironment: false,
  );
  Future<Map<String, dynamic>> cli(List<String> args) async {
    final result = await run(args);
    expect(result.exitCode, 0);
    return jsonDecode(result.stdout as String) as Map<String, dynamic>;
  }
}
