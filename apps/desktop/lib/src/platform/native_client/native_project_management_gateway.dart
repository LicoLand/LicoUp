import 'dart:convert';

import 'package:licoup/src/contracts/project_management.dart';
import 'package:licoup/src/contracts/project_plan_document.dart';
import 'package:licoup/src/platform/native_client/agent_service.dart';

/// Production project-management gateway over the real `licoup` CLI.
///
/// Every operation is one JSON-envelope CLI call on the shared native
/// executable; decoding belongs to the contract layer, and transport refusals
/// surface as [ProjectGatewayFailure] with the owner's stable fields instead
/// of leaking process exceptions.
final class NativeProjectManagementGateway implements ProjectManagementGateway {
  const NativeProjectManagementGateway({required AgentService agentService})
    : _agentService = agentService;

  final AgentService _agentService;

  Future<Map<String, dynamic>> _run(String operation, List<String> args) async {
    try {
      return await _agentService.runCli(args);
    } on LicoClientRpcException catch (error) {
      throw _translate(operation, error);
    }
  }

  Future<Map<String, dynamic>> _runWithStdin(
    String operation,
    List<String> args,
    String stdinText,
  ) async {
    try {
      return await _agentService.runCliWithStdin(args, stdinText);
    } on LicoClientRpcException catch (error) {
      throw _translate(operation, error);
    }
  }

  ProjectGatewayFailure _translate(
    String operation,
    LicoClientRpcException error,
  ) {
    final clientError = error.clientError;
    return ProjectGatewayFailure(
      operation: operation,
      code: clientError?.code.wireName ?? error.code,
      stage: clientError?.stage.wireName ?? '',
      retryable: clientError?.retryable ?? false,
      recovery: clientError?.recovery.wireName ?? '',
    );
  }

  @override
  Future<List<ProjectIdentityFacts>> listProjects() async {
    final output = await _run(ProjectOperations.list, const [
      'project',
      'list',
    ]);
    return ProjectIdentityFacts.listFromEnvelope(output);
  }

  @override
  Future<ProjectIdentityFacts?> readProject(String projectId) async {
    final output = await _run(ProjectOperations.read, [
      'project',
      'read',
      projectId,
    ]);
    return ProjectIdentityFacts.readFromEnvelope(output, projectId: projectId);
  }

  @override
  Future<ProjectImportChangeFacts> previewPlanImport(
    ProjectPlanDocument document,
  ) async {
    final output = await _runWithStdin(ProjectOperations.importPreview, const [
      'project',
      'import-preview',
      '--stdin-json',
      'true',
    ], jsonEncode(document.toWire()));
    return ProjectImportChangeFacts.previewFromEnvelope(output);
  }

  @override
  Future<ProjectPlanImportOutcomeFacts> applyPlanImport(
    ProjectPlanDocument document, {
    required int expectedRevision,
  }) async {
    final output = await _runWithStdin(ProjectOperations.importApply, [
      'project',
      'import-apply',
      '--expected-revision',
      '$expectedRevision',
      '--stdin-json',
      'true',
    ], jsonEncode(document.toWire()));
    return ProjectImportChangeFacts.appliedFromEnvelope(output);
  }

  @override
  Future<List<ProjectDependencyFacts>> listDependencies(
    String projectId,
  ) async {
    final output = await _run(ProjectOperations.dependencies, [
      'project',
      'dependency',
      'list',
      projectId,
    ]);
    return ProjectDependencyFacts.listFromEnvelope(output);
  }

  @override
  Future<List<ProjectDependencyFacts>> listUnresolvedArtifacts(
    String projectId,
  ) async {
    final output = await _run(ProjectOperations.unresolvedArtifacts, [
      'project',
      'dependency',
      'unresolved',
      projectId,
    ]);
    return ProjectDependencyFacts.unresolvedFromEnvelope(output);
  }

  @override
  Future<ProjectBlockedConsumersFacts> listBlockedConsumers({
    required String projectId,
    required String workItemId,
  }) async {
    final output = await _run(ProjectOperations.blockedConsumers, [
      'project',
      'dependency',
      'blocked',
      projectId,
      workItemId,
    ]);
    return ProjectBlockedConsumersFacts.fromEnvelope(output);
  }
}
