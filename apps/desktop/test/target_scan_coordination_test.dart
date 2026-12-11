import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/features/agents/acativa/acativa_target_catalog.dart';
import 'package:licoup/src/application/features/targets/controller/target_controller.dart';
import 'package:licoup/src/application/features/targets/controller/target_scan_coordinator.dart';
import 'package:licoup/src/application/features/targets/policy/target_policy.dart';
import 'package:licoup/src/application/features/targets/policy/target_scan_reducer.dart';
import 'package:licoup/src/contracts/target_candidate.dart';
import 'package:licoup/src/contracts/target_management.dart';

void main() {
  test(
    'equivalent target scan requests share one in-flight execution',
    () async {
      final gateway = _ControlledGateway();
      final coordinator = TargetScanCoordinator(gateway);

      final first = coordinator.scan(
        TargetScanRequest(targetIds: const ['codex', 'claude-code']),
      );
      final joined = coordinator.scan(
        TargetScanRequest(targetIds: const [' claude-code ', 'codex', 'codex']),
      );

      expect(identical(first, joined), isTrue);
      expect(gateway.calls, hasLength(1));
      gateway.calls.single.complete(
        TargetScanBatch([_slot('codex'), _slot('claude-code')]),
      );
      await Future.wait([first, joined]);

      final next = coordinator.scan(
        TargetScanRequest(targetIds: const ['codex', 'claude-code']),
      );
      expect(gateway.calls, hasLength(2));
      gateway.calls.last.complete(const TargetScanBatch([]));
      await next;
    },
  );

  test(
    'different target scan requests remain independently concurrent',
    () async {
      final gateway = _ControlledGateway();
      final coordinator = TargetScanCoordinator(gateway);

      final discovery = coordinator.scan(
        TargetScanRequest(targetIds: const ['codex']),
      );
      final catalog = coordinator.scan(
        TargetScanRequest(
          targetIds: const ['codex'],
          enableAgentCliModelLookup: true,
        ),
      );
      final otherTarget = coordinator.scan(
        TargetScanRequest(targetIds: const ['claude-code']),
      );

      expect(gateway.calls, hasLength(3));
      expect(gateway.calls[0].enableAgentCliModelLookup, isFalse);
      expect(gateway.calls[1].enableAgentCliModelLookup, isTrue);
      for (final call in gateway.calls) {
        call.complete(const TargetScanBatch([]));
      }
      await Future.wait([discovery, catalog, otherTarget]);
    },
  );

  test('scan reducer preserves agents absent from a partial response', () {
    final codex = _target('codex').withModelCatalog({
      'sources': ['config'],
      'models': [
        {'name': 'stale'},
      ],
    });
    final claude = _target('claude-code');
    final refreshedCodex = _target('codex').withModelCatalog({
      'sources': ['codex-app-server'],
      'models': [
        {'name': 'gpt-5'},
      ],
    });

    final reduction = TargetScanReducer.reduce(
      currentTargets: [codex, claude],
      requestedTargetIds: const ['codex', 'claude-code', 'opencode'],
      batch: TargetScanBatch([
        TargetScanSlot(targetId: 'codex', candidate: refreshedCodex),
        const TargetScanSlot(targetId: 'opencode', failed: true),
      ]),
      replaceModelCatalog: true,
    );

    expect(reduction.targets.map((target) => target.target), [
      'codex',
      'claude-code',
    ]);
    expect(reduction.targets.first.modelCatalog['sources'], [
      'codex-app-server',
    ]);
    expect(reduction.failedTargetIds, ['claude-code', 'opencode']);
    expect(reduction.successfulSlots.single.targetId, 'codex');
    expect(
      TargetPolicy.orderedConversationTargets(
        targets: reduction.targets,
        persistedOrder: const [],
      ).map((target) => target.target),
      ['codex', 'claude-code'],
      reason: 'the Messaging sidebar must retain the complete target list',
    );
    expect(
      agentOrchestrationCommanderTargets(
        reduction.targets,
      ).map((target) => target.target),
      ['claude-code', 'codex'],
      reason: 'Acativa must consume the same complete projection',
    );
  });

  test('only a successful empty slot removes its own target', () {
    final reduction = TargetScanReducer.reduce(
      currentTargets: [_target('codex'), _target('claude-code')],
      requestedTargetIds: const ['codex', 'claude-code'],
      batch: const TargetScanBatch([
        TargetScanSlot(targetId: 'codex'),
        TargetScanSlot(targetId: 'claude-code', failed: true),
      ]),
      replaceModelCatalog: false,
    );

    expect(reduction.targets.map((target) => target.target), ['claude-code']);
    expect(reduction.failedTargetIds, ['claude-code']);
  });

  test(
    'overlapping discovery and catalog scans publish one complete projection',
    () async {
      final gateway = _ControlledGateway();
      final controller = TargetController(
        gateway: gateway,
        snapshotRepository: _SnapshotRepository(),
        tabOrderRepository: _TabOrderRepository(),
        portableData: Object(),
        packagedTargetIds: const ['codex', 'claude-code'],
        isMobileRuntime: () => false,
        onTargetsSettled: () {},
        loadSelectedConversation: () async {},
        shouldLoadSelectedConversation: () => false,
        onStatus: (_) {},
      );
      addTearDown(controller.dispose);

      final discovery = controller.scan(
        showProgress: false,
        forceRescanKnown: true,
      );
      await Future<void>.delayed(Duration.zero);
      final catalog = controller.refreshAgentModelCatalogs(const ['codex']);
      expect(gateway.calls, hasLength(2));

      gateway.calls[1].complete(
        TargetScanBatch([
          TargetScanSlot(
            targetId: 'codex',
            candidate: _target('codex').withModelCatalog({
              'sources': ['codex-app-server'],
              'models': [
                {'name': 'gpt-5'},
              ],
            }),
          ),
        ]),
      );
      await catalog;
      gateway.calls[0].complete(
        TargetScanBatch([_slot('codex'), _slot('claude-code')]),
      );
      await discovery;

      expect(controller.targets.map((target) => target.target), [
        'codex',
        'claude-code',
      ]);
      expect(controller.targets.first.modelCatalog['sources'], [
        'codex-app-server',
      ]);
      expect(
        controller
            .orderedConversationTargets(controller.targets)
            .map((target) => target.target),
        ['codex', 'claude-code'],
      );
      expect(
        agentOrchestrationCommanderTargets(
          controller.targets,
        ).map((target) => target.target),
        ['claude-code', 'codex'],
      );
    },
  );
  test(
    'scanIncremental scans each target as its own leaf and preserves order',
    () async {
      final gateway = _ControlledGateway();
      final coordinator = TargetScanCoordinator(gateway);
      final partials = <TargetScanBatch>[];

      final future = coordinator.scanIncremental(
        TargetScanRequest(targetIds: const ['codex', 'claude-code', 'kimi']),
        onPartial: partials.add,
      );
      // Leaves start with bounded concurrency; every leaf is its own batch.
      expect(gateway.calls, isNotEmpty);
      for (final call in gateway.calls) {
        expect(call.targetIds, hasLength(1));
      }
      // Complete out of order: partials arrive in completion order while the
      // final batch keeps the request order.
      gateway.calls[1].complete(TargetScanBatch([_slot('claude-code')]));
      await Future<void>.delayed(Duration.zero);
      gateway.calls[0].complete(TargetScanBatch([_slot('codex')]));
      gateway.calls[2].complete(TargetScanBatch([_slot('kimi')]));
      final batch = await future;

      expect(partials, isNotEmpty);
      expect(partials.first.slots.single.targetId, 'claude-code');
      expect(batch.slots.map((slot) => slot.targetId), [
        'codex',
        'claude-code',
        'kimi',
      ]);
      expect(batch.slots.every((slot) => !slot.failed), isTrue);
    },
  );

  test(
    'scanIncremental isolates one failing leaf without failing siblings',
    () async {
      final gateway = _ControlledGateway();
      final coordinator = TargetScanCoordinator(gateway);

      final future = coordinator.scanIncremental(
        TargetScanRequest(targetIds: const ['codex', 'claude-code']),
        onPartial: (_) {},
      );
      gateway.calls[0].completeError(StateError('probe crashed'));
      gateway.calls[1].complete(TargetScanBatch([_slot('claude-code')]));
      final batch = await future;

      expect(batch.slots, hasLength(2));
      expect(batch.slots[0].targetId, 'codex');
      expect(batch.slots[0].failed, isTrue);
      expect(batch.slots[1].failed, isFalse);
    },
  );

  test(
    'scanIncremental leaf probes coalesce with a concurrent identical scan',
    () async {
      final gateway = _ControlledGateway();
      final coordinator = TargetScanCoordinator(gateway);

      final direct = coordinator.scan(
        TargetScanRequest(targetIds: const ['codex']),
      );
      final incremental = coordinator.scanIncremental(
        TargetScanRequest(targetIds: const ['codex', 'claude-code']),
        onPartial: (_) {},
      );
      // The codex leaf coalesces with the in-flight direct scan instead of
      // issuing a second probe.
      expect(gateway.calls, hasLength(2));
      for (final call in gateway.calls) {
        call.complete(
          TargetScanBatch([for (final id in call.targetIds) _slot(id)]),
        );
      }
      final batch = await incremental;
      await direct;
      expect(batch.slots.every((slot) => !slot.failed), isTrue);
    },
  );
}

TargetScanSlot _slot(String targetId) =>
    TargetScanSlot(targetId: targetId, candidate: _target(targetId));

TargetCandidate _target(String targetId) => TargetCandidate(
  target: targetId,
  label: targetId,
  kind: 'cli',
  status: 'detected',
  configured: true,
  confidence: 1,
  binaryPath: '/synthetic/bin/$targetId',
  adapterStatus: 'implemented',
  adapterCapabilities: const {'conversationDriver': 'implemented'},
);

final class _ControlledGateway implements TargetManagementGateway {
  @override
  Future<Set<String>> targetCatalogIds() async => const {};

  final List<_ScanCall> calls = [];

  @override
  Future<TargetScanBatch> scanTargetsBatch(
    List<String> targetIds, {
    bool enableAgentCliModelLookup = false,
  }) {
    final call = _ScanCall(
      targetIds: List.unmodifiable(targetIds),
      enableAgentCliModelLookup: enableAgentCliModelLookup,
    );
    calls.add(call);
    return call.future;
  }

  @override
  Future<Map<String, dynamic>> addTarget({
    required String target,
    String configPath = '',
    String binaryPath = '',
    String historyRoot = '',
    String location = 'local',
    Map<String, dynamic> runtimeConnection = const <String, dynamic>{},
  }) => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> inspectTarget(String target) =>
      throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> restoreSnapshot(String snapshotId) =>
      throw UnimplementedError();
}

final class _ScanCall {
  _ScanCall({required this.targetIds, required this.enableAgentCliModelLookup});

  final List<String> targetIds;
  final bool enableAgentCliModelLookup;
  final Completer<TargetScanBatch> _completer = Completer<TargetScanBatch>();

  Future<TargetScanBatch> get future => _completer.future;

  void complete(TargetScanBatch batch) => _completer.complete(batch);

  void completeError(Object error) => _completer.completeError(error);
}

final class _SnapshotRepository implements TargetSnapshotRepository {
  @override
  Future<List<TargetCandidate>> load(Object portableData) async => const [];

  @override
  Future<void> save(Object portableData, List<TargetCandidate> targets) async {}
}

final class _TabOrderRepository implements TargetTabOrderRepository {
  @override
  Future<bool> hasCustomPinnedIds(Object portableData) async => false;

  @override
  Future<List<String>> load(Object portableData) async => const [];

  @override
  Future<List<String>> loadPinned(Object portableData) async => const [];

  @override
  Future<void> save(Object portableData, List<String> order) async {}

  @override
  Future<void> savePinned(Object portableData, List<String> pinned) async {}
}
