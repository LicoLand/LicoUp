import 'dart:convert';
import 'dart:io';

import 'package:licoup/src/application/composition/agent_resource_usage_gateway_adapter.dart';
import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:licoup/src/projections/settings/settings_resource_usage_projection_source.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/features/settings/controller/agent_resource_usage_controller.dart';
import 'package:licoup/src/application/features/settings/contracts/agent_resource_usage_gateway.dart';
import 'package:licoup/src/contracts/agent_resource_usage_models.dart';

final class _SequenceGateway implements AgentResourceUsageGateway {
  _SequenceGateway(this.reports);

  final List<AgentResourceUsageReport> reports;
  int calls = 0;
  bool failing = false;

  @override
  Future<AgentResourceUsageReport> scan({int? clientPid}) async {
    if (failing) {
      throw const FileSystemException('scan failed');
    }
    final report = reports[calls++ % reports.length];
    return report;
  }
}

AgentResourceUsageReport _report({
  required String target,
  required bool running,
  required int rss,
  int? read,
  int? write,
}) {
  return AgentResourceUsageReport(
    schemaVersion: AgentResourceUsageReport.currentSchemaVersion,
    generatedAt: '2026-07-31T12:00:00Z',
    agents: [
      AgentResourceUsageAgent(
        target: target,
        label: target,
        running: running,
        processes: const [],
        totalRssBytes: rss,
        totalDiskReadBytes: read,
        totalDiskWriteBytes: write,
      ),
    ],
    summary: const {},
  );
}

void main() {
  group('AgentResourceUsageController', () {
    test('samples running agents and computes per-agent deltas', () async {
      var now = DateTime(2026, 7, 31, 12, 0, 0);
      final gateway = _SequenceGateway([
        _report(
          target: 'codex',
          running: true,
          rss: 100,
          read: 1000,
          write: 2000,
        ),
        _report(
          target: 'codex',
          running: true,
          rss: 120,
          read: 1600,
          write: 2100,
        ),
        _report(target: 'codex', running: false, rss: 0),
      ]);
      final controller = AgentResourceUsageController(
        gateway: gateway,
        now: () => now,
      );
      addTearDown(controller.dispose);

      await controller.refresh();
      final first = controller.samplesFor('codex').single;
      expect(first.rssBytes, 100);
      expect(first.interval, Duration.zero);
      expect(first.deltaReadBytes, 0);
      expect(first.deltaWriteBytes, 0);

      now = now.add(const Duration(seconds: 5));
      await controller.refresh();
      var samples = controller.samplesFor('codex');
      expect(samples, hasLength(2));
      expect(samples.last.rssBytes, 120);
      expect(samples.last.deltaReadBytes, 600);
      expect(samples.last.deltaWriteBytes, 100);
      expect(samples.last.interval, const Duration(seconds: 5));

      now = now.add(const Duration(seconds: 5));
      await controller.refresh();
      samples = controller.samplesFor('codex');
      expect(samples, hasLength(2));
      expect(controller.latestByAgent['codex']!.rssBytes, 120);
    });

    test('idle agents never appear in the sample history', () async {
      final gateway = _SequenceGateway([
        _report(target: 'opencode', running: false, rss: 0),
      ]);
      final controller = AgentResourceUsageController(gateway: gateway);
      addTearDown(controller.dispose);

      await controller.refresh();
      expect(controller.latestByAgent, isEmpty);
      expect(controller.samplesFor('opencode'), isEmpty);
    });

    test(
      'retains at most the configured number of samples per agent',
      () async {
        var now = DateTime(2026, 7, 31, 12, 0, 0);
        final reports = [
          for (var i = 0; i < 220; i += 1)
            _report(target: 'codex', running: true, rss: 100 + i),
        ];
        final gateway = _SequenceGateway(reports);
        final controller = AgentResourceUsageController(
          gateway: gateway,
          now: () => now,
        );
        addTearDown(controller.dispose);

        await controller.refresh();
        for (var i = 0; i < 200; i += 1) {
          now = now.add(const Duration(seconds: 5));
          await controller.refresh();
        }

        final samples = controller.samplesFor('codex');
        expect(samples.length, agentResourceUsageMaxSamples);
        expect(samples.first.rssBytes, 121);
        expect(samples.last.rssBytes, 300);
      },
    );

    test('scan failures set an error and do not add samples', () async {
      final gateway = _SequenceGateway([
        _report(target: 'codex', running: true, rss: 100),
      ]);
      final controller = AgentResourceUsageController(gateway: gateway);
      addTearDown(controller.dispose);

      await controller.refresh();
      gateway.failing = true;
      await controller.refresh();
      expect(controller.lastError, isNotNull);
      expect(controller.samplesFor('codex'), hasLength(1));
    });

    testWidgets('subscribers share the immediate scan and five-second ticks', (
      tester,
    ) async {
      final gateway = _SequenceGateway([
        AgentResourceUsageReport.fromJson({
          'schemaVersion': 1,
          'client': {'pid': 10, 'rssBytes': 256},
          'host': {'totalMemoryBytes': 8192},
          'agents': [
            {'target': 'codex', 'running': true, 'totalRssBytes': 64},
          ],
        }),
      ]);
      final agents = AgentResourceUsageController(gateway: gateway);
      final source = SettingsResourceUsageProjectionSource(agents: agents);
      addTearDown(source.dispose);
      source.start();
      source.start();
      await tester.pump();
      expect(gateway.calls, 1);
      expect(source.current.clientRssBytes, 256);
      expect(source.current.totalMemoryBytes, 8192);
      expect(source.current.agentRssBytes, {'codex': 64});
      source.stop();
      await tester.pump(const Duration(seconds: 5));
      expect(gateway.calls, 2);
      source.stop();
      await tester.pump(const Duration(seconds: 5));
      expect(gateway.calls, 2);
    });

    test(
      'gateway forwards the GUI pid and only non-empty known targets',
      () async {
        final runner = _ScanRunner();
        final known = <Map<String, Object?>>[];
        final gateway = AgentResourceUsageGatewayAdapter(
          runner: runner,
          readKnownTargets: () => known,
        );
        await gateway.scan();
        expect(runner.args, ['resource-usage', 'scan', '--client-pid', '$pid']);
        known.add({
          'target': 'codex',
          'label': 'Codex',
          'binaryPath': '/fixture/codex',
        });
        await gateway.scan(clientPid: 123);
        expect(runner.args.take(5), [
          'resource-usage',
          'scan',
          '--client-pid',
          '123',
          '--targets-json',
        ]);
        expect(jsonDecode(runner.args.last), known);
      },
    );

    test('start schedules periodic sampling and stop cancels it', () async {
      final gateway = _SequenceGateway([
        _report(target: 'codex', running: true, rss: 100),
      ]);
      final controller = AgentResourceUsageController(gateway: gateway);
      addTearDown(controller.dispose);

      controller.start(interval: const Duration(seconds: 1));
      expect(controller.isSampling, isTrue);
      controller.stop();
      expect(controller.isSampling, isFalse);
    });

    test('notifies listeners after each successful scan', () async {
      final gateway = _SequenceGateway([
        _report(target: 'codex', running: true, rss: 100),
        _report(target: 'codex', running: true, rss: 110),
      ]);
      final controller = AgentResourceUsageController(gateway: gateway);
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.changes.listen((_) => notifications += 1);

      await controller.refresh();
      expect(notifications, 1);
      await controller.refresh();
      expect(notifications, 2);
    });
  });
}

final class _ScanRunner implements AgentCommandRunner {
  late List<String> args;
  @override
  Future<Map<String, dynamic>> runCli(List<String> args) async {
    this.args = args;
    return {'schemaVersion': 1};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
