import 'dart:io';

import 'package:licoup/src/application/features/settings/controller/client_update_controller.dart';
import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:licoup/src/contracts/client_update_gateway.dart';
import 'package:licoup/src/contracts/client_update_models.dart';
import 'package:licoup/src/platform/storage/client_json_document_store.dart';
import 'package:licoup/src/platform/storage/client_update_track_preference.dart';
import 'package:licoup/src/platform/storage/portable_data_root.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'up-to-date check clears an earlier candidate without claiming signature verification',
    () async {
      final gateway = _FakeClientUpdateGateway();
      final updates = <ClientUpdateStatusUpdate>[];
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: updates.add,
      );
      addTearDown(controller.dispose);
      await controller.checkGithub();
      expect(controller.canDownloadUpdate, isTrue);
      gateway.checkPhase = ClientUpdatePhase.upToDate;
      await controller.checkGithub();
      expect(controller.status.phase, ClientUpdatePhase.upToDate);
      expect(controller.artifactReceiptId, isEmpty);
      expect(controller.status.availableVersion, isEmpty);
      expect(controller.canDownloadUpdate, isFalse);
      expect(controller.canApplyUpdate, isFalse);
      expect(updates.last.chinese, '已是最新版本。');
      expect(updates.last.errorCode, isEmpty);
    },
  );

  test(
    'missing release metadata is unavailable and never reports up to date',
    () async {
      final gateway = _FakeClientUpdateGateway()
        ..checkPhase = ClientUpdatePhase.unavailable;
      final updates = <ClientUpdateStatusUpdate>[];
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: updates.add,
      );
      addTearDown(controller.dispose);
      await controller.checkGithub();
      expect(controller.status.phase, ClientUpdatePhase.unavailable);
      expect(controller.status.runningVersion, '1.0.0');
      expect(controller.artifactReceiptId, isEmpty);
      expect(controller.canCheckUpdate, isTrue);
      expect(controller.canDownloadUpdate, isFalse);
      expect(controller.canApplyUpdate, isFalse);
      expect(updates.last.errorCode, 'client_update_metadata_unavailable');
      expect(updates.last.chinese, isNot(contains('最新')));
    },
  );

  test('unexpected native check phase cannot report success', () async {
    final gateway = _FakeClientUpdateGateway()
      ..checkPhase = ClientUpdatePhase.failed;
    final updates = <ClientUpdateStatusUpdate>[];
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: updates.add,
    );
    addTearDown(controller.dispose);
    await controller.checkGithub();
    expect(controller.status.phase, ClientUpdatePhase.failed);
    expect(updates.last.errorCode, 'client_update_check_failed');
  });

  test(
    'download verifies internally so apply can run without chrome steps',
    () async {
      final gateway = _FakeClientUpdateGateway();
      final updates = <ClientUpdateStatusUpdate>[];
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: updates.add,
      );
      addTearDown(controller.dispose);

      await controller.verify();
      expect(updates.last.errorCode, 'client_update_verify_invalid');

      await controller.check(
        manifestPath: ' manifest.json ',
        publicKeysPath: ' keys.json ',
      );
      await controller.download(sourcePath: 'client-update.bin');

      expect(gateway.calls, ['status', 'check', 'download', 'verify']);
      expect(gateway.lastCheckForce, isFalse);
      expect(controller.manifestPath, 'manifest.json');
      expect(controller.publicKeysPath, 'keys.json');
      expect(controller.artifactReceiptId, startsWith('sha256:'));
      expect(controller.status.phase, ClientUpdatePhase.verified);
      expect(controller.canDownloadUpdate, isFalse);
      expect(controller.canApplyUpdate, isTrue);
      expect(controller.busy, isFalse);
    },
  );

  test('signed update slice fails closed with stable error codes', () async {
    final gateway = _FakeClientUpdateGateway()..failCheck = true;
    final updates = <ClientUpdateStatusUpdate>[];
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: updates.add,
    );
    addTearDown(controller.dispose);

    await controller.check(
      manifestPath: 'manifest.json',
      publicKeysPath: 'keys.json',
    );

    expect(controller.status.phase, ClientUpdatePhase.failed);
    expect(controller.status.errorCode, 'client_update_check_failed');
    expect(controller.status.updateAvailable, isFalse);
    expect(controller.canDownloadUpdate, isFalse);
    expect(controller.canApplyUpdate, isFalse);
    expect(updates.last.errorCode, 'client_update_check_failed');
  });

  test('signed update slice rejects a substituted artifact receipt', () async {
    final gateway = _FakeClientUpdateGateway()..mismatchDownloadReceipt = true;
    final updates = <ClientUpdateStatusUpdate>[];
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: updates.add,
    );
    addTearDown(controller.dispose);

    await controller.check(
      manifestPath: 'manifest.json',
      publicKeysPath: 'keys.json',
    );
    await controller.download(sourcePath: 'client-update.bin');

    expect(controller.status.phase, ClientUpdatePhase.failed);
    expect(controller.status.errorCode, 'client_update_download_failed');
    expect(controller.canApplyUpdate, isFalse);
    expect(updates.last.errorCode, 'client_update_download_failed');
  });

  test('github source check-download-apply uses the running version', () async {
    final gateway = _FakeClientUpdateGateway();
    final updates = <ClientUpdateStatusUpdate>[];
    var exited = false;
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: updates.add,
      dataDirectory: () async => '/data/lico',
    );
    addTearDown(controller.dispose);

    await controller.hydrateIdentity();
    expect(controller.status.runningVersion, '1.0.0');
    expect(controller.sourceAddress, kClientUpdateGithubReleasesUrl);
    expect(gateway.statusDataRoots, ['/data/lico']);

    await controller.checkGithub(repo: kClientUpdateGithubRepo);
    expect(gateway.lastCheckForce, isTrue);
    expect(controller.source, 'github');
    expect(controller.status.phase, ClientUpdatePhase.updateAvailable);
    expect(controller.status.availableVersion, '1.1.0');
    expect(controller.status.runningVersion, '1.0.0');
    expect(controller.canDownloadUpdate, isTrue);
    expect(controller.canApplyUpdate, isFalse);
    expect(
      controller.sourceAddress,
      'https://github.com/LicoLand/LicoUp/releases/tag/v1.1.0',
    );

    await controller.downloadGithub();
    expect(gateway.lastVerifyDataRoot, '/data/lico');
    expect(controller.status.phase, ClientUpdatePhase.verified);
    expect(controller.canDownloadUpdate, isFalse);
    expect(controller.canApplyUpdate, isTrue);

    await controller.applyThenExit(() => exited = true);
    expect(controller.status.phase, ClientUpdatePhase.applied);
    expect(exited, isTrue);
    expect(gateway.lastApplyDataRoot, '/data/lico');
    expect(gateway.statusDataRoots, ['/data/lico', '/data/lico']);
    expect(gateway.calls, [
      'status',
      'check',
      'download',
      'verify',
      // The native admission answer is re-read immediately before the switch.
      'status',
      'apply',
    ]);
  });

  test(
    'nightly targets stable until the user explicitly selects nightly',
    () async {
      final gateway = _FakeClientUpdateGateway();
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);

      expect(controller.status.runningReleaseTrack, ReleaseTrack.stable);
      expect(controller.status.targetReleaseTrack, ReleaseTrack.stable);
      await controller.hydrateIdentity();

      expect(gateway.lastStatusTargetReleaseTrack, 'stable');
      expect(controller.status.runningReleaseTrack, ReleaseTrack.nightly);
      expect(controller.status.targetReleaseTrack, ReleaseTrack.stable);
      expect(controller.status.phase, ClientUpdatePhase.idle);

      await controller.checkGithub();
      expect(gateway.lastCheckTargetReleaseTrack, 'stable');
      expect(controller.status.updateAvailable, isTrue);
      expect(controller.artifactReceiptId, isNotEmpty);

      await controller.selectTargetReleaseTrack(ReleaseTrack.nightly);
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
      expect(controller.status.phase, ClientUpdatePhase.idle);
      expect(controller.status.updateAvailable, isFalse);
      expect(controller.status.availableVersion, isEmpty);
      expect(controller.artifactReceiptId, isEmpty);
      expect(controller.canDownloadUpdate, isFalse);
      expect(controller.canApplyUpdate, isFalse);
      await controller.hydrateIdentity();
      expect(gateway.lastStatusTargetReleaseTrack, 'nightly');
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
      await controller.checkGithub();
      expect(gateway.lastCheckTargetReleaseTrack, 'nightly');
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
    },
  );

  group('stored target track', () {
    late Directory directory;
    setUp(() async {
      directory = await Directory.systemTemp.createTemp('client-update-track-');
      addTearDown(() => directory.delete(recursive: true));
    });

    ClientUpdateController fresh(_FakeClientUpdateGateway gateway) {
      final root = PortableDataRoot(dataDirectoryOverride: directory);
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
        dataDirectory: () async => (await root.dataDirectory()).path,
        trackPreference: FileClientUpdateTrackPreference(root),
      );
      addTearDown(controller.dispose);
      return controller;
    }

    test(
      'first check restores an explicit Nightly selection after restart',
      () async {
        final previous = fresh(_FakeClientUpdateGateway());
        await previous.hydrateIdentity();
        await previous.selectTargetReleaseTrack(ReleaseTrack.nightly);
        previous.dispose();

        final gateway = _FakeClientUpdateGateway();
        final restarted = fresh(gateway);
        await restarted.checkGithub();
        expect(gateway.lastCheckTargetReleaseTrack, 'nightly');
        expect(restarted.status.targetReleaseTrack, ReleaseTrack.nightly);
        await restarted.selectTargetReleaseTrack(ReleaseTrack.stable);
        final next = _FakeClientUpdateGateway();
        await fresh(next).checkGithub();
        expect(next.lastCheckTargetReleaseTrack, 'stable');
      },
    );

    test('first check targets Stable with no stored selection', () async {
      final gateway = _FakeClientUpdateGateway();
      await fresh(gateway).checkGithub();
      expect(gateway.lastCheckTargetReleaseTrack, 'stable');
      final preference = FileClientUpdateTrackPreference(
        PortableDataRoot(dataDirectoryOverride: directory),
      );
      expect(await preference.load(), isNull);
    });

    test(
      'first check ignores an unknown stored track without overwriting it',
      () async {
        final root = PortableDataRoot(dataDirectoryOverride: directory);
        const documents = ClientJsonDocumentStore();
        await documents.write(
          root,
          FileClientUpdateTrackPreference.fileName,
          'preview',
        );
        final gateway = _FakeClientUpdateGateway();
        await fresh(gateway).checkGithub();
        expect(gateway.lastCheckTargetReleaseTrack, 'stable');
        expect(
          await documents.read(root, FileClientUpdateTrackPreference.fileName),
          'preview',
        );
      },
    );

    test(
      'a stored Nightly choice cannot downgrade a Stable installation',
      () async {
        final preference = FileClientUpdateTrackPreference(
          PortableDataRoot(dataDirectoryOverride: directory),
        );
        await preference.save(ReleaseTrack.nightly);
        final gateway = _FakeClientUpdateGateway()
          ..runningTrack = ReleaseTrack.stable;
        await fresh(gateway).checkGithub();
        expect(gateway.lastStatusTargetReleaseTrack, 'stable');
        expect(gateway.lastCheckTargetReleaseTrack, 'stable');
      },
    );
  });

  test('stable cannot select nightly', () async {
    final gateway = _FakeClientUpdateGateway()
      ..runningTrack = ReleaseTrack.stable;
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: (_) {},
    );
    addTearDown(controller.dispose);
    await controller.hydrateIdentity();
    await controller.selectTargetReleaseTrack(ReleaseTrack.nightly);
    expect(controller.status.targetReleaseTrack, ReleaseTrack.stable);
    await controller.checkGithub();
    expect(gateway.lastCheckTargetReleaseTrack, 'stable');
  });

  test(
    'identity remount preserves the selected track and verified artifact',
    () async {
      final gateway = _FakeClientUpdateGateway();
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);
      await controller.hydrateIdentity();
      await controller.selectTargetReleaseTrack(ReleaseTrack.nightly);
      await controller.hydrateIdentity();
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
      await controller.checkGithub();
      expect(gateway.lastCheckTargetReleaseTrack, 'nightly');
      final receipt = controller.artifactReceiptId;
      expect(receipt, isNotEmpty);
      await controller.hydrateIdentity();
      expect(controller.status.phase, ClientUpdatePhase.updateAvailable);
      expect(controller.canDownloadUpdate, isTrue);
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
      await controller.downloadGithub();
      await controller.hydrateIdentity();
      expect(controller.status.phase, ClientUpdatePhase.verified);
      expect(controller.status.targetReleaseTrack, ReleaseTrack.nightly);
      expect(controller.status.artifactReceiptId, receipt);
      expect(controller.artifactReceiptId, receipt);
      expect(controller.canApplyUpdate, isTrue);
    },
  );

  test('applyThenExit only exits after the applied phase confirms', () async {
    final gateway = _FakeClientUpdateGateway();
    final updates = <ClientUpdateStatusUpdate>[];
    final calls = <String>[];
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: updates.add,
      beforeExit: () async {
        await Future<void>.value();
        calls.add('stop');
        throw StateError('host already gone');
      },
    );
    addTearDown(controller.dispose);

    var exited = false;
    await controller.applyThenExit(() => exited = true);
    expect(exited, isFalse);
    expect(calls, isEmpty);
    expect(updates.last.errorCode, 'client_update_apply_invalid');

    await controller.checkGithub();
    await controller.downloadGithub();
    await controller.applyThenExit(() {
      calls.add('exit');
      exited = true;
    });
    expect(calls, ['stop', 'exit']);
    expect(exited, isTrue);
    expect(controller.status.phase, ClientUpdatePhase.applied);
  });

  test(
    'failed check keeps the running version and does not enable download',
    () async {
      final gateway = _FakeClientUpdateGateway()..failCheck = true;
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);

      await controller.hydrateIdentity();
      expect(controller.status.runningVersion, '1.0.0');
      expect(controller.status.phase, ClientUpdatePhase.idle);

      await controller.checkGithub();
      expect(controller.status.phase, ClientUpdatePhase.failed);
      expect(controller.status.errorCode, 'client_update_check_failed');
      expect(controller.status.runningVersion, '1.0.0');
      expect(controller.status.updateAvailable, isFalse);
      expect(controller.canCheckUpdate, isTrue);
      expect(controller.canDownloadUpdate, isFalse);
      expect(controller.canApplyUpdate, isFalse);
    },
  );

  test(
    'a blocked host admission keeps apply locked and never reaches native apply',
    () async {
      final gateway = _FakeClientUpdateGateway()
        ..admission = const ClientUpdateAdmission(
          decision: ClientUpdateAdmissionDecision.blocked,
          blockers: [
            ClientUpdateBlocker(
              owner: ClientUpdateBlockerOwner.canonicalConversation,
              kind: 'conversation-dispatch',
              scope: 'conversation-1',
              identity: 'dispatch-1',
              state: 'claimed',
            ),
            ClientUpdateBlocker(
              owner: ClientUpdateBlockerOwner.acativa,
              kind: 'workflow-run',
              identity: 'run-1',
              state: 'running',
            ),
          ],
        );
      final updates = <ClientUpdateStatusUpdate>[];
      var exited = false;
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: updates.add,
      );
      addTearDown(controller.dispose);

      await controller.checkGithub();
      await controller.downloadGithub();

      expect(controller.status.phase, ClientUpdatePhase.blocked);
      expect(controller.admissionAllowsApply, isFalse);
      expect(controller.admissionBlockers, hasLength(2));
      expect(controller.applyLockReasonCode, 'client_update_admission_blocked');
      expect(controller.canApplyUpdate, isFalse);
      expect(controller.status.errorCode, 'client_update_admission_blocked');

      await controller.applyThenExit(() => exited = true);

      expect(exited, isFalse);
      expect(gateway.calls, isNot(contains('apply')));
      expect(updates.last.errorCode, 'client_update_admission_blocked');
    },
  );

  test('an unreadable host admission fails closed', () async {
    final gateway = _FakeClientUpdateGateway()
      ..admission = const ClientUpdateAdmission.unavailable();
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: (_) {},
    );
    addTearDown(controller.dispose);

    await controller.checkGithub();
    await controller.downloadGithub();

    expect(controller.status.phase, ClientUpdatePhase.blocked);
    expect(controller.admission.observed, isFalse);
    expect(
      controller.applyLockReasonCode,
      'client_update_admission_unavailable',
    );
    expect(controller.canApplyUpdate, isFalse);
    expect(gateway.calls, isNot(contains('apply')));
  });

  test('a new idle admission answer unlocks a verified update', () async {
    final gateway = _FakeClientUpdateGateway()
      ..admission = const ClientUpdateAdmission(
        decision: ClientUpdateAdmissionDecision.blocked,
      );
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: (_) {},
    );
    addTearDown(controller.dispose);

    await controller.checkGithub();
    await controller.downloadGithub();
    expect(controller.canApplyUpdate, isFalse);

    gateway.admission = const ClientUpdateAdmission(
      decision: ClientUpdateAdmissionDecision.idle,
    );
    await controller.refreshAdmission();

    expect(controller.status.phase, ClientUpdatePhase.verified);
    expect(controller.canApplyUpdate, isTrue);
    expect(controller.applyLockReasonCode, isEmpty);
  });

  test('a verify answer without admission refreshes it from status', () async {
    final gateway = _FakeClientUpdateGateway()..omitVerifyAdmission = true;
    final controller = ClientUpdateController(
      gateway: gateway,
      agentService: _NoopAgentCommandRunner(),
      onStatus: (_) {},
    );
    addTearDown(controller.dispose);

    await controller.checkGithub();
    await controller.downloadGithub();

    expect(gateway.calls, ['status', 'check', 'download', 'verify', 'status']);
    expect(controller.status.phase, ClientUpdatePhase.verified);
    expect(controller.admission.observed, isTrue);
    expect(controller.canApplyUpdate, isTrue);
    expect(controller.applyLockReasonCode, isEmpty);
  });

  test(
    'a verify answer without admission fails closed when status has none',
    () async {
      final gateway = _FakeClientUpdateGateway()
        ..omitVerifyAdmission = true
        ..admission = const ClientUpdateAdmission.unavailable();
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);

      await controller.checkGithub();
      await controller.downloadGithub();

      expect(gateway.calls, [
        'status',
        'check',
        'download',
        'verify',
        'status',
      ]);
      expect(controller.status.phase, ClientUpdatePhase.blocked);
      expect(controller.admission.observed, isFalse);
      expect(
        controller.applyLockReasonCode,
        'client_update_admission_unavailable',
      );
      expect(controller.canApplyUpdate, isFalse);
      expect(gateway.calls, isNot(contains('apply')));
    },
  );

  test(
    'a closed host admission states that another switch holds the host',
    () async {
      final gateway = _FakeClientUpdateGateway()
        ..admission = const ClientUpdateAdmission(
          decision: ClientUpdateAdmissionDecision.closed,
        );
      final controller = ClientUpdateController(
        gateway: gateway,
        agentService: _NoopAgentCommandRunner(),
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);

      await controller.checkGithub();
      await controller.downloadGithub();

      expect(controller.applyLockReasonCode, 'client_update_admission_closed');
      expect(controller.canApplyUpdate, isFalse);
    },
  );
}

final class _FakeClientUpdateGateway implements ClientUpdateGateway {
  final List<String> calls = [];
  bool failCheck = false;
  bool mismatchDownloadReceipt = false;
  bool omitVerifyAdmission = false;
  ClientUpdatePhase checkPhase = ClientUpdatePhase.updateAvailable;
  String lastApplyDataRoot = '';
  String lastVerifyDataRoot = '';
  final List<String> statusDataRoots = [];
  String lastStatusTargetReleaseTrack = '';
  String lastCheckTargetReleaseTrack = '';
  late bool lastCheckForce;
  ReleaseTrack runningTrack = ReleaseTrack.nightly;
  ClientUpdateAdmission admission = const ClientUpdateAdmission(
    decision: ClientUpdateAdmissionDecision.idle,
  );

  ClientUpdateStatus _status(ClientUpdatePhase phase) => ClientUpdateStatus(
    phase: phase,
    runningVersion: '1.0.0',
    runningReleaseTrack: runningTrack,
    targetReleaseTrack: ReleaseTrack.parse(lastCheckTargetReleaseTrack),
    availableVersion: '1.1.0',
    updateAvailable: phase == ClientUpdatePhase.updateAvailable,
    artifactSha256: 'sha256:artifact',
    artifactReceiptId: 'sha256:receipt',
    manifestSha256: 'sha256:manifest',
    targetId: 'test-target',
    githubReleaseUrl: 'https://github.com/LicoLand/LicoUp/releases/tag/v1.1.0',
    admission: admission,
  );

  void _record(String call) {
    calls.add(call);
  }

  @override
  Future<ClientUpdateStatus> apply({
    required AgentCommandRunner agentService,
    required bool execute,
    int? guiPid,
    String manifestPath = '',
    String publicKeysPath = '',
    String revocationPath = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stagingRoot = '',
    String stateRoot = '',
    String dataRoot = '',
  }) async {
    _record('apply');
    lastApplyDataRoot = dataRoot;
    return _status(
      execute ? ClientUpdatePhase.applied : ClientUpdatePhase.applyPlanned,
    );
  }

  @override
  Future<ClientUpdateStatus> check({
    required AgentCommandRunner agentService,
    String manifestPath = '',
    String publicKeysPath = '',
    String targetReleaseTrack = '',
    String revocationPath = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stagingRoot = '',
    String stateRoot = '',
    bool force = false,
  }) async {
    _record('check');
    lastCheckTargetReleaseTrack = targetReleaseTrack;
    lastCheckForce = force;
    if (failCheck) throw StateError('check_failed');
    if (checkPhase != ClientUpdatePhase.updateAvailable) {
      return ClientUpdateStatus(
        phase: checkPhase,
        runningVersion: '1.0.0',
        runningReleaseTrack: runningTrack,
        targetReleaseTrack: ReleaseTrack.parse(targetReleaseTrack),
        errorCode: checkPhase == ClientUpdatePhase.unavailable
            ? 'client_update_metadata_unavailable'
            : '',
      );
    }
    return _status(checkPhase);
  }

  @override
  Future<ClientUpdateStatus> download({
    required AgentCommandRunner agentService,
    String manifestPath = '',
    String publicKeysPath = '',
    String sourcePath = '',
    String revocationPath = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stagingRoot = '',
    String stateRoot = '',
  }) async {
    _record('download');
    final status = _status(ClientUpdatePhase.downloaded);
    return mismatchDownloadReceipt
        ? status.copyWith(artifactReceiptId: 'sha256:substituted')
        : status;
  }

  @override
  Future<ClientUpdateStatus> status({
    required AgentCommandRunner agentService,
    String targetReleaseTrack = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stateRoot = '',
    String dataRoot = '',
  }) async {
    _record('status');
    statusDataRoots.add(dataRoot);
    lastStatusTargetReleaseTrack = targetReleaseTrack;
    return ClientUpdateStatus(
      phase: ClientUpdatePhase.idle,
      runningVersion: '1.0.0',
      runningReleaseTrack: runningTrack,
      targetReleaseTrack: targetReleaseTrack.isEmpty
          ? runningTrack
          : ReleaseTrack.parse(targetReleaseTrack),
      admission: admission,
    );
  }

  @override
  Future<ClientUpdateStatus> verify({
    required AgentCommandRunner agentService,
    String manifestPath = '',
    String publicKeysPath = '',
    String revocationPath = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stagingRoot = '',
    String stateRoot = '',
    String dataRoot = '',
  }) async {
    _record('verify');
    lastVerifyDataRoot = dataRoot;
    final status = _status(ClientUpdatePhase.verified);
    // An older CLI or custom gateway may omit admission on verify; the
    // controller must then refresh it from status instead of trusting a
    // fail-open default.
    return omitVerifyAdmission
        ? status.copyWith(admission: const ClientUpdateAdmission.unavailable())
        : status;
  }
}

final class _NoopAgentCommandRunner implements AgentCommandRunner {
  @override
  Future<Map<String, dynamic>> runCli(List<String> args) async => const {};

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
