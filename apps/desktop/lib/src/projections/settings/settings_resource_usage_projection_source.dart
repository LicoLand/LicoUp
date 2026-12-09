import 'dart:async';

import 'package:presentation_contract/presentation_contract.dart';

import 'package:licoup/src/application/features/settings/controller/agent_resource_usage_controller.dart';
import 'package:licoup/src/application/state/application_signal.dart';
import 'package:licoup/src/presentation/settings/settings_projection.dart';
import 'package:licoup/src/projections/close_broadcast_controller.dart';

final class SettingsResourceUsageProjectionSource
    implements ProjectionSource<SettingsResourceUsageProjection> {
  SettingsResourceUsageProjectionSource({
    required AgentResourceUsageController agents,
  }) : _agents = agents,
       _current = _read(agents) {
    _subscription = _agents.changes.listen(_onChange);
  }

  final AgentResourceUsageController _agents;
  final StreamController<ProjectionUpdate<SettingsResourceUsageProjection>>
  _changes =
      StreamController<
        ProjectionUpdate<SettingsResourceUsageProjection>
      >.broadcast(sync: true);
  late final StreamSubscription<ApplicationChange> _subscription;
  SettingsResourceUsageProjection _current;
  int _consumers = 0;
  bool _disposed = false;

  @override
  SettingsResourceUsageProjection get current => _current;

  @override
  Stream<ProjectionUpdate<SettingsResourceUsageProjection>> get changes =>
      _changes.stream;

  void start() {
    if (_disposed) return;
    // A replacement renderer mounts before the previous one is disposed.
    // Keep the shared samplers alive until the last visible consumer leaves.
    _consumers += 1;
    if (_consumers != 1) return;
    _agents.start();
  }

  void stop() {
    if (_consumers == 0) return;
    _consumers -= 1;
    if (_consumers != 0) return;
    _agents.stop();
  }

  void _onChange(ApplicationChange change) {
    if (_disposed) return;
    final next = _read(_agents);
    if (next == _current) return;
    _current = next;
    _changes.add(
      ProjectionUpdate(
        next,
        trace: change.cause?.traceId == null
            ? null
            : TraceContext(traceId: change.cause!.traceId),
      ),
    );
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _consumers = 0;
    _agents.stop();
    await _subscription.cancel();
    _agents.dispose();
    await closeBroadcastController(_changes);
  }

  static SettingsResourceUsageProjection _read(
    AgentResourceUsageController agents,
  ) => SettingsResourceUsageProjection(
    supported: agents.client.supported,
    clientRssBytes: agents.client.latest?.rssBytes ?? 0,
    totalMemoryBytes: agents.client.totalMemoryBytes,
    agentRssBytes: {
      for (final entry in agents.latestByAgent.entries)
        entry.key: entry.value.rssBytes,
    },
  );
}
