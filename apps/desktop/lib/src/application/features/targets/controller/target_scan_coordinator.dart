import 'package:licoup/src/contracts/target_management.dart';

/// Immutable identity for one native target scan.
///
/// Target order is retained for the first execution, while identity uses the
/// normalized target set because native batch results are reduced by target
/// id rather than by response position.
final class TargetScanRequest {
  factory TargetScanRequest({
    required Iterable<String> targetIds,
    bool enableAgentCliModelLookup = false,
  }) {
    final normalized = <String>[];
    final seen = <String>{};
    for (final targetId in targetIds) {
      final id = targetId.trim();
      if (id.isNotEmpty && seen.add(id)) normalized.add(id);
    }
    final identity = List<String>.from(normalized)..sort();
    return TargetScanRequest._(
      targetIds: List.unmodifiable(normalized),
      identityTargetIds: List.unmodifiable(identity),
      enableAgentCliModelLookup: enableAgentCliModelLookup,
    );
  }

  const TargetScanRequest._({
    required this.targetIds,
    required List<String> identityTargetIds,
    required this.enableAgentCliModelLookup,
  }) : _identityTargetIds = identityTargetIds;

  final List<String> targetIds;
  final List<String> _identityTargetIds;
  final bool enableAgentCliModelLookup;

  bool get isEmpty => targetIds.isEmpty;

  @override
  bool operator ==(Object other) {
    return other is TargetScanRequest &&
        enableAgentCliModelLookup == other.enableAgentCliModelLookup &&
        _sameIds(_identityTargetIds, other._identityTargetIds);
  }

  @override
  int get hashCode => Object.hash(
    enableAgentCliModelLookup,
    Object.hashAll(_identityTargetIds),
  );
}

/// SingleFlight coordinator for native target discovery.
///
/// Only equivalent requests coalesce. Completed results are never cached, and
/// distinct target sets or scan options remain independently concurrent.
final class TargetScanCoordinator {
  /// How many single-target scan requests stay in flight at once. The native
  /// host executes each scan request on its own worker thread and multiplexes
  /// the replies, so this window is the real probe parallelism; it stays
  /// below the host's worker capacity so conversation turns keep headroom.
  static const int incrementalScanConcurrency = 8;

  TargetScanCoordinator(this._gateway);

  final TargetManagementGateway _gateway;
  final Map<TargetScanRequest, Future<TargetScanBatch>> _inFlight = {};

  Future<TargetScanBatch> scan(TargetScanRequest request) {
    if (request.isEmpty) return Future.value(const TargetScanBatch([]));
    final active = _inFlight[request];
    if (active != null) return active;

    late final Future<TargetScanBatch> flight;
    flight =
        Future.sync(
          () => _gateway.scanTargetsBatch(
            request.targetIds,
            enableAgentCliModelLookup: request.enableAgentCliModelLookup,
          ),
        ).whenComplete(() {
          if (identical(_inFlight[request], flight)) {
            _inFlight.remove(request);
          }
        });
    _inFlight[request] = flight;
    return flight;
  }

  /// Scans every target in [request] as its own independent leaf request so
  /// each result can be committed the moment its probe lands, instead of
  /// waiting for the slowest target in one batch.
  ///
  /// Leaf requests reuse [scan], so an identical single-target probe issued
  /// elsewhere still coalesces. Every completed leaf reaches [onPartial] as a
  /// one-slot batch in completion order; the returned batch holds one slot
  /// per requested target in the request's original order.
  Future<TargetScanBatch> scanIncremental(
    TargetScanRequest request, {
    required void Function(TargetScanBatch partial) onPartial,
    int concurrency = incrementalScanConcurrency,
  }) async {
    if (request.isEmpty) return const TargetScanBatch([]);
    final slots = List<TargetScanSlot?>.filled(request.targetIds.length, null);
    var nextIndex = 0;
    Future<void> worker() async {
      while (true) {
        final index = nextIndex++;
        if (index >= request.targetIds.length) return;
        final targetId = request.targetIds[index];
        TargetScanSlot slot;
        try {
          final batch = await scan(
            TargetScanRequest(
              targetIds: [targetId],
              enableAgentCliModelLookup: request.enableAgentCliModelLookup,
            ),
          );
          slot = batch.slots.firstWhere(
            (TargetScanSlot entry) => entry.targetId.trim() == targetId,
            orElse: () => TargetScanSlot(targetId: targetId, failed: true),
          );
        } on Object {
          slot = TargetScanSlot(targetId: targetId, failed: true);
        }
        slots[index] = slot;
        onPartial(TargetScanBatch([slot]));
      }
    }

    final workerCount = concurrency.clamp(1, request.targetIds.length);
    await Future.wait<void>([
      for (var index = 0; index < workerCount; index += 1) worker(),
    ]);
    return TargetScanBatch(
      List.unmodifiable([
        for (var index = 0; index < slots.length; index += 1)
          slots[index] ??
              TargetScanSlot(targetId: request.targetIds[index], failed: true),
      ]),
    );
  }
}

bool _sameIds(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index += 1) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
