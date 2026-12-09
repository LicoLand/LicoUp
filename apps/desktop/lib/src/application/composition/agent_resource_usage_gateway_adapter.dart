import 'dart:convert';
import 'dart:io';

import 'package:licoup/src/application/features/settings/contracts/agent_resource_usage_gateway.dart';
import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:licoup/src/contracts/agent_resource_usage_models.dart';

final class AgentResourceUsageGatewayAdapter
    implements AgentResourceUsageGateway {
  const AgentResourceUsageGatewayAdapter({
    required this.runner,
    this.readKnownTargets,
  });

  final AgentCommandRunner runner;

  final List<Map<String, Object?>> Function()? readKnownTargets;

  @override
  Future<AgentResourceUsageReport> scan({int? clientPid}) async {
    final targets = readKnownTargets?.call();
    final output = await runner.runCli([
      'resource-usage',
      'scan',
      '--client-pid',
      '${clientPid ?? pid}',
      if (targets != null && targets.isNotEmpty) ...[
        '--targets-json',
        jsonEncode(targets),
      ],
    ]);
    final report = AgentResourceUsageReport.fromJson(output);
    if (report.schemaVersion != AgentResourceUsageReport.currentSchemaVersion) {
      throw const FormatException('Unsupported agent resource usage envelope.');
    }
    return report;
  }
}
