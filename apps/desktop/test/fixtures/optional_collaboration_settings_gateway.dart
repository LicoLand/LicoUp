part of '../optional_collaboration_settings_test.dart';

final class _WidgetGateway implements OptionalCollaborationGateway {
  _WidgetGateway({required this.statusState});

  final OptionalCollaborationRuntimeState statusState;
  final List<String> calls = [];
  String appliedDigest = '';
  String importedSourceRepository = '';
  String importedRunnerIdentity = '';
  OptionalLocalServerState? localServer;

  @override
  Future<OptionalCollaborationRuntimeState> status() async {
    calls.add('status');
    return statusState;
  }

  @override
  Future<OptionalCollaborationMutation> enable({
    required bool confirmed,
  }) async {
    calls.add('enable');
    return const OptionalCollaborationMutation(
      status: 'enabled',
      capabilityEnabled: true,
      pluginInstalled: false,
      pluginLoaded: false,
      loadPolicy: 'explicit-command-only',
    );
  }

  @override
  Future<OptionalCollaborationRunnerTrustMutation> importRunnerTrust({
    required String keyId,
    required String publicKeyBase64url,
    required String sourceRepositoryUrl,
    required String runnerIdentity,
    required String expectedFingerprintSha256,
    required bool confirmed,
  }) async {
    calls.add('trust-import:$confirmed');
    importedSourceRepository = sourceRepositoryUrl;
    importedRunnerIdentity = runnerIdentity;
    return OptionalCollaborationRunnerTrustMutation(
      status: 'runner-trust-imported',
      fingerprintSha256: expectedFingerprintSha256,
      keyId: keyId,
      idempotent: false,
      sourceRepositoryUrl: sourceRepositoryUrl,
      runnerIdentity: runnerIdentity,
    );
  }

  @override
  Future<OptionalCollaborationRunnerTrustMutation> removeRunnerTrust({
    required String expectedFingerprintSha256,
    required String expectedSourceRepositoryUrl,
    required String expectedRunnerIdentity,
    required bool confirmed,
  }) async {
    calls.add('trust-remove:$confirmed');
    return OptionalCollaborationRunnerTrustMutation(
      status: 'runner-trust-removed',
      fingerprintSha256: expectedFingerprintSha256,
      keyId: '',
      idempotent: false,
      sourceRepositoryUrl: expectedSourceRepositoryUrl,
      runnerIdentity: expectedRunnerIdentity,
    );
  }

  @override
  Future<OptionalCollaborationInstallPlan> planInstall({
    required String githubUrl,
    String gitRef = '',
    String pluginPath = '',
    required bool confirmed,
  }) async {
    calls.add(confirmed ? 'plan' : 'plan-unconfirmed');
    return _plan;
  }

  @override
  Future<OptionalCollaborationMutation> applyInstall({
    required String planId,
    required String expectedDigestSha256,
    required bool confirmed,
  }) async {
    calls.add('apply');
    appliedDigest = expectedDigestSha256;
    return const OptionalCollaborationMutation(
      status: 'installed',
      capabilityEnabled: true,
      pluginInstalled: true,
      pluginLoaded: false,
      loadPolicy: 'explicit-command-only',
      plugin: _plugin,
    );
  }

  @override
  Future<OptionalCollaborationInstallCancellation> cancelInstall({
    required OptionalCollaborationInstallPlan plan,
    required bool confirmed,
  }) async {
    calls.add('install-cancel:$confirmed');
    return OptionalCollaborationInstallCancellation(
      planId: plan.planId,
      cleanupPending: false,
      idempotentReplay: false,
    );
  }

  @override
  Future<OptionalCollaborationWorkflowCatalog> loadWorkflowCatalog() async {
    calls.add('catalog');
    return _catalog;
  }

  @override
  Future<OptionalCollaborationWorkflowApplyResult> applyLocalDeployment({
    required OptionalCollaborationWorkflowPlan plan,
    required bool confirmed,
  }) async {
    calls.add('local-apply:$confirmed');
    return OptionalCollaborationWorkflowApplyResult.fromJson(
      _workflowApplyJson(plan),
      expectedPlan: plan,
    );
  }

  @override
  Future<OptionalCollaborationWorkflowApplyResult> applyMcpInstall({
    required OptionalCollaborationWorkflowPlan plan,
    required bool confirmed,
  }) async {
    calls.add('mcp-apply:$confirmed');
    return OptionalCollaborationWorkflowApplyResult.fromJson(
      _workflowApplyJson(plan),
      expectedPlan: plan,
    );
  }

  @override
  Future<OptionalCollaborationWorkflowCancellation> cancelWorkflow({
    required OptionalCollaborationWorkflowPlan plan,
    required bool confirmed,
  }) async {
    calls.add('cancel:$confirmed');
    return OptionalCollaborationWorkflowCancellation.fromJson({
      'ok': true,
      'status': 'cancelled',
      'workflowKind': plan.kind.wireName,
      'planId': plan.planId,
      'planDigestSha256': plan.planDigestSha256,
      'packageDigestSha256': plan.packageDigestSha256,
      'pluginId': plan.pluginId,
      'planConsumed': true,
    }, expectedPlan: plan);
  }

  @override
  Future<OptionalCollaborationWorkflowPlan> planLocalDeployment({
    required List<String> selectedFeatureIds,
    required String destination,
  }) async {
    calls.add('local-plan');
    return OptionalCollaborationWorkflowPlan.fromJson(
      _localWorkflowPlanJson(selectedFeatureIds, destination),
    );
  }

  @override
  Future<OptionalCollaborationWorkflowPlan> planMcpInstall({
    required List<String> selectedPluginIds,
    required List<OptionalCollaborationAgentDestination> agentDestinations,
  }) async {
    calls.add('mcp-plan');
    return OptionalCollaborationWorkflowPlan.fromJson(
      _mcpWorkflowPlanJson(selectedPluginIds, agentDestinations),
    );
  }

  @override
  Future<List<OptionalLocalServerState>> loadLocalServerStatus() async {
    calls.add('server-status');
    return localServer == null ? const [] : [localServer!];
  }

  @override
  Future<OptionalLocalServerState> startLocalServer({
    required String deploymentId,
    required bool confirmed,
  }) async {
    calls.add('server-start');
    localServer = OptionalLocalServerState.fromJson(
      _localServer('/test-data/licoup-local', const [
        'server-core',
      ], status: 'running'),
    );
    return localServer!;
  }

  @override
  Future<OptionalLocalServerState> stopLocalServer({
    required String deploymentId,
    required bool confirmed,
  }) async {
    calls.add('server-stop');
    localServer = OptionalLocalServerState.fromJson(
      _localServer('/test-data/licoup-local', const ['server-core']),
    );
    return localServer!;
  }

  @override
  Future<OptionalLocalServerUninstallResult> uninstallLocalServer({
    required String deploymentId,
    required String expectedAssemblyManifestDigestSha256,
    required bool confirmed,
  }) async {
    calls.add('server-uninstall');
    localServer = null;
    return const OptionalLocalServerUninstallResult(
      deploymentId: _deploymentId,
      assemblyManifestDigestSha256: _workflowRegistrationDigest,
      cleanupPending: false,
    );
  }

  @override
  Future<OptionalCollaborationMutation> disable({
    required bool confirmed,
  }) async {
    calls.add('disable');
    return const OptionalCollaborationMutation(
      status: 'disabled',
      capabilityEnabled: false,
      pluginInstalled: true,
      pluginLoaded: false,
      loadPolicy: 'explicit-command-only',
    );
  }

  @override
  Future<OptionalCollaborationMutation> uninstall({
    required String expectedDigestSha256,
    required bool confirmed,
  }) async {
    calls.add('uninstall');
    return const OptionalCollaborationMutation(
      status: 'uninstalled',
      capabilityEnabled: false,
      pluginInstalled: false,
      pluginLoaded: false,
      loadPolicy: 'explicit-command-only',
    );
  }
}

Map<String, dynamic> _localWorkflowPlanJson(
  List<String> selectedIds,
  String destination,
) => {
  ..._workflowPlanEnvelope('local-deployment'),
  'planId': '00000000-0000-4000-8000-000000000001',
  'selectedFeatureIds': selectedIds,
  'selectedPluginIds': null,
  'destination': destination,
  'agents': <dynamic>[],
  'fileChanges': [
    {
      'selectionId': selectedIds.single,
      'sourceRelativePath': 'payload/server-core/server',
      'destination': '$destination/server',
      'destinationRelativePath': 'server',
      'digestSha256': _workflowFileDigest,
      'bytes': 128,
    },
  ],
  'agentRegistrations': <dynamic>[],
  'assemblyPlan': _assemblyPlan(destination, selectedIds),
  'requiresPerFileApproval': false,
};

Map<String, dynamic> _mcpWorkflowPlanJson(
  List<String> selectedIds,
  List<OptionalCollaborationAgentDestination> destinations,
) => {
  ..._workflowPlanEnvelope('mcp-install'),
  'planId': '00000000-0000-4000-8000-000000000002',
  'selectedFeatureIds': null,
  'selectedPluginIds': selectedIds,
  'destination': null,
  'agents': [
    for (final destination in destinations)
      {
        'agentId': destination.agentId,
        'installDestination': destination.installDestination,
      },
  ],
  'fileChanges': [
    for (final destination in destinations)
      {
        'agentId': destination.agentId,
        'selectionId': selectedIds.single,
        'sourceRelativePath': 'payload/mcp-selected/server',
        'destination': '${destination.installDestination}/selected-mcp/server',
        'destinationRelativePath': 'selected-mcp/server',
        'digestSha256': _workflowFileDigest,
        'bytes': 128,
      },
  ],
  'agentRegistrations': [
    for (var index = 0; index < destinations.length; index += 1)
      _workflowRegistrationPlan(destinations[index], selectedIds, index),
  ],
  'assemblyPlan': null,
  'requiresPerFileApproval': true,
};

Map<String, dynamic> _workflowPlanEnvelope(String kind) => {
  'ok': true,
  'status': 'planned',
  'workflowKind': kind,
  'planDigestSha256': _workflowPlanDigest,
  'packageDigestSha256': _digest,
  'pluginId': 'licoup-collaboration',
  'expiresAtEpochSeconds': 2000000000,
  'oneTime': true,
  'cancellable': true,
  'requiresDirectConfirmation': true,
  'pluginExecuted': false,
  'pluginCodeWillExecute': false,
  'assemblyAdapterWillExecute': kind == 'local-deployment',
  'vendorConfigurationModified': false,
  'agentRegistrationModified': false,
  'externalFileTransferAuthorized': false,
  'outboundPolicy': kind == 'mcp-install'
      ? 'direct-user-exact-scope-one-shot'
      : null,
};

Map<String, dynamic> _workflowApplyJson(
  OptionalCollaborationWorkflowPlan plan,
) => {
  'ok': true,
  'status': plan.kind == OptionalCollaborationWorkflowKind.localDeployment
      ? 'assembled'
      : 'applied',
  'workflowKind': plan.kind.wireName,
  'planId': plan.planId,
  'planConsumed': true,
  'packageDigestSha256': plan.packageDigestSha256,
  'pluginId': plan.pluginId,
  'selectedFeatureIds':
      plan.kind == OptionalCollaborationWorkflowKind.localDeployment
      ? plan.selectedIds
      : null,
  'selectedPluginIds': plan.kind == OptionalCollaborationWorkflowKind.mcpInstall
      ? plan.selectedIds
      : null,
  'destination': plan.destination.isEmpty ? null : plan.destination,
  'agents': [
    for (final agent in plan.agents)
      {
        'agentId': agent.agentId,
        'installDestination': agent.installDestination,
      },
  ],
  'fileChanges': [
    for (final change in plan.fileChanges)
      {
        if (change.agentId.isNotEmpty) 'agentId': change.agentId,
        'selectionId': change.selectionId,
        'sourceRelativePath': change.sourceRelativePath,
        'destination': change.destination,
        'destinationRelativePath': change.destinationRelativePath,
        'digestSha256': change.digestSha256,
        'bytes': change.bytes,
      },
  ],
  'agentRegistrations': [
    for (final registration in plan.agentRegistrations)
      {
        'agentId': registration.agentId,
        'registrationId': registration.registrationId,
        'destination': registration.destination,
        'digestSha256': registration.digestSha256,
        'registered': true,
      },
  ],
  'localServer': plan.kind == OptionalCollaborationWorkflowKind.localDeployment
      ? _localServer(plan.destination, plan.selectedIds)
      : null,
  'pluginExecuted': false,
  'pluginCodeExecuted': false,
  'assemblyAdapterExecuted':
      plan.kind == OptionalCollaborationWorkflowKind.localDeployment,
  'vendorConfigurationModified': false,
  'agentRegistrationModified':
      plan.kind == OptionalCollaborationWorkflowKind.mcpInstall,
  'externalFileTransferAuthorized': false,
  'outboundPolicy': plan.kind == OptionalCollaborationWorkflowKind.mcpInstall
      ? 'direct-user-exact-scope-one-shot'
      : null,
  'requiresPerFileApproval':
      plan.kind == OptionalCollaborationWorkflowKind.mcpInstall,
  'cleanupPending': false,
};

Map<String, dynamic> _assemblyPlan(
  String destination,
  List<String> selectedIds,
) => {
  'deploymentId': _deploymentId,
  'pluginId': 'licoup-collaboration',
  'sourceUrl': 'https://github.com/example/licoup-bundle.git',
  'serverVersion': '1.0.0',
  'packageDigestSha256': _digest,
  'selectedComponentIds': selectedIds,
  'destination': destination,
  'assemblyAdapterId': 'licoup-builtin-local-http-v1',
  'assemblyManifestDigestSha256': _workflowRegistrationDigest,
  'assemblyManifestBytes': 512,
  'bindHost': '127.0.0.1',
  'port': 43121,
  ...optionalCollaborationTestRunnerBindings(
    digest: _digest,
    planned: true,
    signedInventoryDigest: _workflowRegistrationDigest,
  ),
  'loopbackOnly': true,
  'preflightPassed': true,
  'pluginCodeWillExecute': false,
  'externalFileTransferAuthorized': false,
};

Map<String, dynamic> _localServer(
  String destination,
  List<String> selectedIds, {
  String status = 'assembled-awaiting-deployment',
}) => {
  'deploymentId': _deploymentId,
  'status': status,
  'sourceUrl': 'https://github.com/example/licoup-bundle.git',
  'serverVersion': '1.0.0',
  'packageDigestSha256': _digest,
  'selectedComponentIds': selectedIds,
  'destination': destination,
  'assemblyAdapterId': 'licoup-builtin-local-http-v1',
  'assemblyManifestDigestSha256': _workflowRegistrationDigest,
  'bindHost': '127.0.0.1',
  'port': 43121,
  ...optionalCollaborationTestRunnerBindings(
    digest: _digest,
    planned: false,
    status: status,
    signedInventoryDigest: _workflowRegistrationDigest,
  ),
  'loopbackOnly': true,
  'pluginCodeExecuted': false,
  'externalFileTransferAuthorized': false,
};

Map<String, dynamic> _workflowRegistrationPlan(
  OptionalCollaborationAgentDestination destination,
  List<String> selectedIds,
  int index,
) {
  final registrationId =
      '00000000-0000-4000-8000-${(index + 10).toString().padLeft(12, '0')}';
  return {
    'agentId': destination.agentId,
    'registrationId': registrationId,
    'destination':
        '/test-data/licoup-private/${destination.agentId}/$registrationId.json',
    'digestSha256': _workflowRegistrationDigest,
    'registration': {
      'schemaVersion': 'licoup.mcp-agent-registration.v2',
      'registrationId': registrationId,
      'registrationDigestSha256': _workflowRegistrationDigest,
      'agentId': destination.agentId,
      'collaborationPluginId': 'licoup-collaboration',
      'packageDigestSha256': _digest,
      'selectedPluginIds': selectedIds,
      'payloadRoots': [
        for (final selectedId in selectedIds)
          {
            'pluginId': selectedId,
            'path': '${destination.installDestination}/$selectedId',
          },
      ],
      'payloadFiles': <dynamic>[],
      'servers': <dynamic>[],
      'bridgeKind': 'licoup-stdio-mcp-gate',
      'activationPolicy': 'disabled-authenticated-broker-unavailable',
      'automaticTriggersAllowed': false,
      'pluginExecutedDuringInstall': false,
      'externalFileTransferAuthorized': false,
      'outboundPolicy': 'direct-user-exact-scope-one-shot',
      'requiresDirectUserConfirmation': true,
    },
  };
}

const _plugin = OptionalCollaborationPlugin(
  id: 'licoup-collaboration',
  displayName: 'LicoUp Collaboration',
  version: '1.0.0',
  packageDigestSha256: _digest,
  capabilities: ['local-deployment', 'mcp-install'],
  sourceUrl: 'https://github.com/example/collaboration-plugin.git',
  sourceCommitOid: optionalCollaborationTestCommit,
  signedPackageInventoryDigestSha256: _workflowRegistrationDigest,
  runnerTrustKeyId: optionalCollaborationTestRunnerKeyId,
  runnerTrustFingerprintSha256: optionalCollaborationTestRunnerFingerprint,
);

const _enabledState = OptionalCollaborationRuntimeState(
  capabilityEnabled: true,
  pluginInstalled: false,
  pluginLoaded: false,
  loadPolicy: 'explicit-command-only',
  runnerTrust: optionalCollaborationTestRunnerTrust,
);

const _enabledWithoutTrustState = OptionalCollaborationRuntimeState(
  capabilityEnabled: true,
  pluginInstalled: false,
  pluginLoaded: false,
  loadPolicy: 'explicit-command-only',
);

const _installedState = OptionalCollaborationRuntimeState(
  capabilityEnabled: true,
  pluginInstalled: true,
  pluginLoaded: false,
  loadPolicy: 'explicit-command-only',
  plugin: _plugin,
  runnerTrust: optionalCollaborationTestRunnerTrust,
);

const _plan = OptionalCollaborationInstallPlan(
  planId: '00000000-0000-4000-8000-000000000000',
  sourceUrl: 'https://github.com/example/collaboration-plugin.git',
  sourceRef: optionalCollaborationTestCommit,
  pluginPath: '',
  plugin: OptionalCollaborationPluginSummary(
    id: 'licoup-collaboration',
    displayName: 'LicoUp Collaboration',
    version: '1.0.0',
    capabilities: ['local-deployment', 'mcp-install'],
  ),
  packageDigestSha256: _digest,
  fileCount: 4,
  totalBytes: 2048,
  expiresAtEpochSeconds: 2000000000,
  requiresDirectConfirmation: true,
  runnerTrust: optionalCollaborationTestRunnerTrust,
);

const _catalog = OptionalCollaborationWorkflowCatalog(
  plugin: _plugin,
  localDeploymentChoices: [
    OptionalCollaborationWorkflowChoice(
      id: 'server-core',
      label: 'Server Core',
      description: 'Local server component',
      packagePath: 'payload/server-core',
    ),
  ],
  mcpInstallChoices: [
    OptionalCollaborationWorkflowChoice(
      id: 'selected-mcp',
      label: 'Selected MCP',
      description: 'Agent-specific MCP package',
      packagePath: 'payload/mcp-selected',
    ),
  ],
  requiresPerFileApproval: true,
  externalTransferPolicy: 'direct-exact-operation-approval-required',
);
