import 'dart:io';

import 'package:licoup/src/backend/features/settings/services/client_update_service.dart';
import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/platform/native_client/agent_service.dart';
import 'package:licoup/src/presentation/settings/settings_projection.dart';

import 'stdio_transport_flow_control/transport_fixture.dart';

void main() {
  testWidgets(
    'update shutdown starts only the stop helper and bounds a stuck wait',
    (tester) async {
      final process = SyntheticNativeProcess(
        (_) => fail('not an RPC operation'),
      );
      final service = AgentService(
        resolveCliBinary: () async => File('/synthetic/licoup'),
        dataDirectory: () async => '/synthetic/isolated',
        startCliExecutable: (binary, args, env) async {
          expectSync(binary, '/synthetic/licoup');
          expectSync(args, ['rpc', 'conversation-host', '--stop']);
          expectSync(env?['LICOUP_CLIENT_PID'], '$pid');
          expectSync(env?['LICOUP_HOME'], '/synthetic/isolated');
          return process;
        },
      );
      addTearDown(service.dispose);
      var stopped = false;
      final stop = service.stopConversationHostForUpdate().then(
        (_) => stopped = true,
      );
      await tester.pump();
      expect(stopped, isFalse);
      await tester.pump(const Duration(milliseconds: 1500));
      await stop;
      expect(process.killed, isTrue);
    },
  );

  test(
    'update service binds every artifact phase to signed metadata',
    () async {
      final runner = _RecordingCommandRunner();
      const service = ClientUpdateService();

      await service.download(
        agentService: runner,
        manifestPath: 'manifest.json',
        publicKeysPath: 'keys.json',
        sourcePath: 'artifact.bin',
        revocationPath: 'revocation.json',
      );
      await service.verify(
        agentService: runner,
        manifestPath: 'manifest.json',
        publicKeysPath: 'keys.json',
        revocationPath: 'revocation.json',
        dataRoot: ' /data/lico ',
      );
      await service.apply(
        agentService: runner,
        execute: false,
        manifestPath: 'manifest.json',
        publicKeysPath: 'keys.json',
        revocationPath: 'revocation.json',
        dataRoot: '/data/lico',
      );

      expect(runner.calls, hasLength(3));
      for (final args in runner.calls) {
        expect(args, containsAll(['--manifest-path', 'manifest.json']));
        expect(args, containsAll(['--public-keys-path', 'keys.json']));
        expect(args, isNot(contains('--target-release-track')));
        expect(args, containsAll(['--revocation-path', 'revocation.json']));
        expect(args, containsAll(['--source', 'local']));
        expect(args, isNot(contains('--staged-file-name')));
        expect(args, isNot(contains('--sha256')));
        expect(args, isNot(contains('--size')));
      }
      expect(runner.calls[0], containsAll(['--source-path', 'artifact.bin']));
      expect(runner.calls[1], isNot(contains('--source-path')));
      expect(runner.calls[2], containsAll(['--execute', 'false']));
      expect(runner.calls[2], isNot(contains('--gui-pid')));
      expect(runner.calls[0], isNot(contains('--data-root')));
      expect(
        runner.calls[1],
        containsAllInOrder(['--data-root', '/data/lico']),
      );
      expect(runner.calls[2], containsAll(['--data-root', '/data/lico']));
    },
  );

  test(
    'github source binds repo and roots without local manifest files',
    () async {
      final runner = _RecordingCommandRunner();
      const service = ClientUpdateService();

      await service.check(
        agentService: runner,
        force: true,
        source: 'github',
        repo: 'LicoLand/LicoUp',
        stagingRoot: '/data/client-update-staging',
        stateRoot: '/data/client-update-state',
      );
      await service.download(
        agentService: runner,
        source: 'github',
        repo: 'LicoLand/LicoUp',
        stagingRoot: '/data/client-update-staging',
        stateRoot: '/data/client-update-state',
      );
      await service.apply(
        agentService: runner,
        execute: true,
        source: 'github',
        repo: 'LicoLand/LicoUp',
        stagingRoot: '/data/client-update-staging',
        stateRoot: '/data/client-update-state',
        dataRoot: '/data/lico',
      );
      expect(runner.calls, hasLength(3));
      for (final args in runner.calls) {
        expect(args, containsAll(['--source', 'github']));
        expect(args, containsAll(['--repo', 'LicoLand/LicoUp']));
        expect(
          args,
          containsAll(['--staging-root', '/data/client-update-staging']),
        );
        expect(
          args,
          containsAll(['--state-root', '/data/client-update-state']),
        );
        expect(args, isNot(contains('--manifest-path')));
        expect(args, isNot(contains('--public-keys-path')));
        expect(args, isNot(contains('--target-release-track')));
      }
      expect(runner.calls[2], containsAll(['--execute', 'true']));
      expect(runner.calls[2][runner.calls[2].indexOf('--gui-pid') + 1], '$pid');
      expect(runner.calls[0], containsAllInOrder(['--force', 'true']));
      expect(runner.calls[0], isNot(contains('--data-root')));
      expect(runner.calls[1], isNot(contains('--data-root')));
      expect(runner.calls[2], containsAll(['--data-root', '/data/lico']));
    },
  );

  test('local checks never send the GitHub force flag', () async {
    final runner = _RecordingCommandRunner();
    await const ClientUpdateService().check(
      agentService: runner,
      source: 'local',
      manifestPath: 'manifest.json',
      publicKeysPath: 'keys.json',
      force: true,
    );
    expect(runner.calls.single, isNot(contains('--force')));
  });

  test('status projects the native host admission answer', () async {
    final runner = _AdmissionCommandRunner();
    const service = ClientUpdateService();

    final status = await service.status(
      agentService: runner,
      stateRoot: '/data/client-update-state',
      dataRoot: ' /data/lico ',
    );

    expect(status.runningVersion, '1.0.0');
    expect(status.admission.decision, ClientUpdateAdmissionDecision.blocked);
    expect(status.admission.allowsMaintenance, isFalse);
    expect(status.admission.blockers, hasLength(2));
    expect(
      status.admission.blockers.first.owner,
      ClientUpdateBlockerOwner.canonicalConversation,
    );
    expect(status.admission.blockers.first.kind, 'conversation-dispatch');
    expect(status.admission.blockers.first.identity, 'dispatch-1');
    expect(status.admission.blockers.first.state, 'claimed');
    expect(
      status.admission.blockers.last.owner,
      ClientUpdateBlockerOwner.acativa,
    );
    expect(status.admission.truncated, isTrue);
    expect(status.admission.lockReasonCode, 'client_update_admission_blocked');
    expect(runner.calls.single, containsAll(['update', 'status']));
    expect(
      runner.calls.single,
      containsAllInOrder(['--data-root', '/data/lico']),
    );
  });

  test('status fails closed when the host answers no admission', () async {
    final runner = _RecordingCommandRunner();
    const service = ClientUpdateService();

    final status = await service.status(agentService: runner);
    expect(runner.calls.single, isNot(contains('--data-root')));

    expect(status.admission.observed, isFalse);
    expect(status.admission.allowsMaintenance, isFalse);
    expect(
      status.admission.lockReasonCode,
      'client_update_admission_unavailable',
    );
  });

  test(
    'default checks and blank verification roots omit optional flags',
    () async {
      final runner = _RecordingCommandRunner();
      const service = ClientUpdateService();
      await service.check(agentService: runner);
      await service.verify(agentService: runner, dataRoot: '  ');
      expect(runner.calls.first, isNot(contains('--force')));
      expect(runner.calls.last, isNot(contains('--data-root')));
    },
  );

  test('admission and settings equality include the reported blockers', () {
    ClientUpdateAdmission blocked(String identity) =>
        ClientUpdateAdmission.fromJson({
          'decision': 'blocked',
          'blockers': [
            {
              'owner': 'canonical-conversation',
              'kind': 'dispatch',
              'identity': identity,
            },
          ],
        });
    SettingsClientUpdateProjection projection(
      ClientUpdateAdmission admission,
    ) => SettingsClientUpdateProjection(
      phase: ClientUpdatePhase.blocked,
      runningVersion: '1.0.0',
      runningReleaseTrack: ReleaseTrack.stable,
      targetReleaseTrack: ReleaseTrack.stable,
      availableVersion: '1.1.0',
      githubReleaseUrl: '',
      artifactSha256: '',
      updateAvailable: true,
      admission: admission,
    );

    final first = blocked('dispatch-1');
    final same = blocked('dispatch-1');
    final changed = blocked('dispatch-2');
    expect(first, same);
    expect(first.hashCode, same.hashCode);
    expect(first, isNot(changed));
    expect(projection(first), projection(same));
    expect(projection(first).hashCode, projection(same).hashCode);
    expect(projection(first), isNot(projection(changed)));
  });

  test('admission facts stay bounded and ignore unknown owners', () {
    final admission = ClientUpdateAdmission.fromJson({
      'decision': 'blocked',
      'truncated': false,
      'blockers': [
        {
          'owner': 'some-future-owner',
          'kind': 'workflow-run',
          'identity': 'x' * 400,
          'state': 'running',
        },
        'not-a-map',
      ],
    });

    expect(admission.blockers, hasLength(1));
    expect(admission.blockers.single.owner, ClientUpdateBlockerOwner.unknown);
    expect(admission.blockers.single.identity.length, 160);
    expect(admission.blockers.single.kind, 'workflow-run');
  });

  test('an unknown admission decision never unlocks maintenance', () {
    final admission = ClientUpdateAdmission.fromJson({
      'decision': 'something-new',
      'blockers': const <Map<String, Object?>>[],
    });

    expect(admission.observed, isFalse);
    expect(admission.allowsMaintenance, isFalse);
    expect(admission.lockReasonCode, 'client_update_admission_unreadable');
  });
}

final class _AdmissionCommandRunner implements AgentCommandRunner {
  final List<List<String>> calls = [];

  @override
  Future<Map<String, dynamic>> runCli(List<String> args) async {
    calls.add(List<String>.of(args));
    return const {
      'phase': 'idle',
      'runningVersion': '1.0.0',
      'runningReleaseTrack': 'nightly',
      'targetReleaseTrack': 'nightly',
      'admission': {
        'decision': 'blocked',
        'truncated': true,
        'blockers': [
          {
            'owner': 'canonical-conversation',
            'kind': 'conversation-dispatch',
            'scope': 'conversation-1',
            'identity': 'dispatch-1',
            'state': 'claimed',
          },
          {
            'owner': 'adaptive-flywheel',
            'kind': 'workflow-run',
            'scope': 'graph-1',
            'identity': 'run-1',
            'state': 'running',
          },
        ],
      },
    };
  }

  @override
  Future<Map<String, dynamic>> runCliWithStdin(
    List<String> args,
    String stdinText,
  ) async => const {};

  @override
  Stream<Map<String, dynamic>> streamCliJsonLines(List<String> args) =>
      const Stream.empty();

  @override
  Stream<Map<String, dynamic>> streamCliJsonLinesWithStdin(
    List<String> args,
    String stdinText,
  ) => const Stream.empty();
}

final class _RecordingCommandRunner implements AgentCommandRunner {
  final List<List<String>> calls = [];

  @override
  Future<Map<String, dynamic>> runCli(List<String> args) async {
    calls.add(List<String>.of(args));
    return const {
      'phase': 'verified',
      'runningReleaseTrack': 'nightly',
      'targetReleaseTrack': 'stable',
      'artifactSha256': 'sha256:artifact',
      'artifactReceipt': {
        'receiptId': 'sha256:receipt',
        'manifestSha256': 'sha256:manifest',
        'targetId': 'test-target',
        'sha256': 'sha256:artifact',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> runCliWithStdin(
    List<String> args,
    String stdinText,
  ) async => const {};

  @override
  Stream<Map<String, dynamic>> streamCliJsonLines(List<String> args) =>
      const Stream.empty();

  @override
  Stream<Map<String, dynamic>> streamCliJsonLinesWithStdin(
    List<String> args,
    String stdinText,
  ) => const Stream.empty();
}
