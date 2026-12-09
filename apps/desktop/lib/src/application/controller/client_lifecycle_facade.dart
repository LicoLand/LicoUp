import 'dart:async';

import 'package:licoup/src/application/controller/client_agent_usage_facade.dart';
import 'package:licoup/src/application/controller/client_appearance_commands.dart';
import 'package:licoup/src/application/controller/client_functional_status_commands.dart';
import 'package:licoup/src/application/controller/client_locale_commands.dart';
import 'package:licoup/src/application/controller/client_lifecycle_coordinator.dart';
import 'package:licoup/src/contracts/presentation/presentation_preferences.dart';

import 'package:licoup/src/application/controller/client_maintenance_facade.dart';
import 'package:licoup/src/application/controller/client_navigation_facade.dart';
import 'package:licoup/src/application/controller/client_routing_facade.dart';
import 'package:licoup/src/application/controller/client_skill_hub_facade.dart';
import 'package:licoup/src/application/controller/client_target_facade.dart';
import 'package:licoup/src/application/features/agents/archive/conversation_archive_controller.dart';
import 'package:licoup/src/application/features/agents/workspace/agent_workspace_coordinator.dart';
import 'package:licoup/src/application/features/catalog_convergence/controller/catalog_convergence_controller.dart';
import 'package:licoup/src/application/features/devices/devices_controller.dart';
import 'package:licoup/src/application/features/models/controller/llm_gateway_lifecycle_controller.dart';
import 'package:licoup/src/application/features/skill_hub/controller/skill_hub_controller.dart';
import 'package:licoup/src/application/features/targets/controller/target_controller.dart';
import 'package:licoup/src/contracts/appearance/appearance_preset_config.dart';
import 'package:licoup/src/contracts/llm_vault_authorization.dart';
import 'package:licoup/src/presentation/environment/locale_preferences.dart';

mixin ClientLifecycleFacade
    on
        AgentWorkspaceCoordinator,
        ConversationArchiveController,
        ClientAppearanceCommands,
        ClientLocaleCommands,
        ClientFunctionalStatusCommands,
        ClientRoutingFacade,
        ClientMaintenanceFacade,
        ClientAgentUsageFacade,
        ClientSkillHubFacade,
        ClientTargetFacade,
        ClientNavigationFacade {
  ClientLifecycleCoordinator get lifecycleController;
  @override
  TargetController get targetController;
  @override
  DevicesController get devicesController;
  @override
  SkillHubController get skillHubController;
  CatalogConvergenceController get catalogConvergenceController;
  @override
  LlmGatewayLifecycleController get llmGatewayLifecycleController;
  LlmVaultAuthorization get llmVaultAuthorization;
  @override
  Future<void> loadConversationSessions(String agentId);

  String portableDataPath = '';
  String portableDataSource = '';
  String portableDataPreviousRootPath = '';
  bool portableDataPreviousRootAvailable = false;
  Future<void> initialize() => initializeWithOptions();

  Future<void> initializeWithOptions({
    bool runBackgroundSteps = true,
    void Function()? startPanelHydration,
  }) {
    if (lastError.startsWith('client_initialize_failed:')) lastError = '';
    return lifecycleController.initialize(
      sequentialSteps: _clientSequentialSteps(startPanelHydration),
      backgroundSteps: _clientBackgroundSteps,
      runBackgroundSteps: runBackgroundSteps,
      finalStep: ClientBootstrapStep(
        id: 'client_finalize',
        action: () => _finalizeClientInitialization(
          awaitEntry: startPanelHydration == null,
        ),
      ),
    );
  }

  List<ClientBootstrapStep> _clientSequentialSteps(
    void Function()? startPanels,
  ) => [
    ClientBootstrapStep(
      id: 'client_storage_root',
      action: _resolveClientStorageRoot,
    ),
    // Local is the highest-priority startup data target; target-cache
    // hydration can itself start Agent history/model reads, so it must
    // follow Local's first page.
    ClientBootstrapStep(
      id: 'client_local_conversation',
      action: startPanels == null
          ? _initializeLocalConversation
          : () async => startPanels(),
    ),
    ClientBootstrapStep(id: 'client_storage', action: _initializeClientStorage),
    ClientBootstrapStep(
      id: 'client_preferences',
      action: _initializeClientPreferences,
    ),
    // The stored preference decides which built-in appearance the plan's
    // declared default renders over, so the plan is read after it, never before.
    ClientBootstrapStep(
      id: 'client_presentation_plan',
      action: loadPresentationMountPlan,
    ),
    ClientBootstrapStep(
      id: 'client_target_order',
      requiredForStartup: false,
      action: targetController.loadTabOrder,
    ),
    ClientBootstrapStep(
      id: 'client_target_cache',
      action: targetController.hydrateCache,
    ),
    ClientBootstrapStep(
      id: 'client_devices_notice',
      requiredForStartup: false,
      action: devicesController.loadNoticeAcknowledgement,
    ),
    ClientBootstrapStep(
      id: 'client_skill_preferences',
      requiredForStartup: false,
      action: _initializeClientSkillPreferences,
    ),
    if (startPanels == null)
      ClientBootstrapStep(
        id: 'client_catalog',
        action: _initializeClientCatalog,
      ),
  ];

  List<ClientBootstrapStep> get _clientBackgroundSteps =>
      mobileClientRuntimePlatform
      ? const []
      : [
          ClientBootstrapStep(
            id: 'previous_root_status',
            action: _loadPreviousRootStatus,
          ),
          ClientBootstrapStep(
            id: 'conversation_snapshot_root',
            action: refreshConversationSnapshotRoot,
          ),
          ClientBootstrapStep(
            id: 'client_update_check',
            action: checkClientUpdateSilently,
          ),
        ];

  /// Starts the desktop Gateway sidecar after the application owns a visible
  /// window. Credential authorization stays on the Models Gateway card so cold
  /// start never opens the protected store or prompts for system approval.
  Future<void> initializeLlmGateway() async {
    if (!mobileClientRuntimePlatform) {
      await llmGatewayLifecycleController.initialize();
    }
  }

  Future<void> _resolveClientStorageRoot() async {
    final selection = await portableData.dataHomeSelection();
    final dataDir = await portableData.dataDirectory();
    portableDataPath = dataDir.path;
    portableDataSource = selection.source.name;
  }

  Future<void> _loadPreviousRootStatus() async {
    try {
      final status = await agentService.dataHomeStatus();
      portableDataPreviousRootPath = status['previousRootPath'] is String
          ? status['previousRootPath'] as String
          : '';
      portableDataPreviousRootAvailable =
          status['previousRootAvailable'] == true &&
          portableDataPreviousRootPath.isNotEmpty;
    } on Object {
      portableDataPreviousRootPath = '';
      portableDataPreviousRootAvailable = false;
    }
    if (!lifecycleProjection.disposed) notifyClientStateChanged();
  }

  Future<void> _initializeClientStorage() async {
    await portableData.loadWorkspaceManifest();
    replaceConversationToolAllowlists(const {});
    await loadConversationToolAllowlists();
    await loadCurrentViewRestore();
    // Unsent composer text is the user's own typing, so it is restored with
    // the other presentation state rather than after it. The owning store
    // decides admission; an unreadable document never blocks startup.
    await loadComposerDrafts();
    final catalog = await appearancePresetCatalogService.loadCatalog(
      portableData,
    );
    applyAppearancePresetCatalog(catalog);
    // Installed language resources render the interface strings. A first launch
    // has none, and the compiled baseline renders instead.
    await loadInstalledLocaleResources();
    await layoutManager.initialize(loadStoredState: true);
  }

  Future<void> _initializeLocalConversation() async {
    if (mobileClientRuntimePlatform || lifecycleProjection.disposed) return;
    await clientConversationController.initialize();
  }

  Future<void> hydrateConversationPanel() async {
    await _initializeLocalConversation();
    if (clientConversationController.failureCode.isNotEmpty) {
      throw StateError('conversation_list_unavailable');
    }
  }

  Future<void> hydrateCatalogPanel() async {
    await _initializeClientCatalog();
    if (catalogConvergenceController.phase == CatalogConvergencePhase.failed) {
      throw StateError('catalog_status_unavailable');
    }
  }

  Future<void> _initializeClientPreferences() async {
    final presentation = layoutManager.preferences;
    final requestedAppearancePresetId =
        presentation?.appearancePresetId ?? AppearancePresetIds.defaultSystem;
    final resolvedAppearancePresetId = requestedAppearancePresetId;
    if (!hasAppearancePresetConfig(
      resolvedAppearancePresetId,
      appearancePresetConfigs,
    )) {
      appearancePresetId = AppearancePresetIds.defaultSystem;
      await layoutManager.setAppearancePreset(appearancePresetId);
    } else {
      appearancePresetId = resolvedAppearancePresetId;
    }
    localePreference = LocalePreference.normalize(
      presentation?.localePreference ?? LocalePreference.system,
    );
    appearancePreferenceOwner.replaceReduceMotion(
      presentation?.reduceMotion ?? ReduceMotionPreference.system,
    );
    appearancePreferenceOwner.replaceLoadingEffect(
      presentation?.loadingEffectId ?? 'spinner',
    );
    // The stored resource requests reach the owner as the user made them. No
    // availability answer is adopted here: the package owner reports that
    // later, and until it does the surface says so instead of guessing.
    appearancePreferenceOwner.adoptResourceSelections(
      presentation?.resourceSelections ?? const {},
    );
  }

  Future<void> _initializeClientSkillPreferences() =>
      skillHubController.loadPreferences();

  Future<void> _initializeClientCatalog() =>
      catalogConvergenceController.bootstrap();

  /// Startup auto-check: silently checks the GitHub release source once.
  /// Failures are non-blocking and never disturb the user; when an update is
  /// found the Settings card naturally shows the update-available state.
  Future<void> checkClientUpdateSilently() async {
    try {
      await hydrateClientUpdateIdentity();
      await checkClientUpdateFromGithub();
    } catch (_) {}
  }

  Future<void> _finalizeClientInitialization({required bool awaitEntry}) async {
    if (lifecycleProjection.disposed) return;
    if (!mobileClientRuntimePlatform) {
      final entry = _hydrateRestoredDestination();
      if (awaitEntry) {
        await entry;
      } else {
        unawaited(entry);
      }
      if (lifecycleProjection.disposed) return;
    }
    if (lastError.isEmpty) {
      setLocalizedStatusMessage(
        appearancePresetLoadErrors.isEmpty
            ? 'LicoUp client 已就绪。'
            : 'LicoUp client 已就绪，部分外观预设配置无效。',
        appearancePresetLoadErrors.isEmpty
            ? 'LicoUp client is ready.'
            : 'LicoUp client is ready, but some appearance preset configurations are invalid.',
        displayChinese: appearancePresetLoadErrors.isEmpty
            ? '客户端已就绪。'
            : '客户端已就绪，但部分外观预设配置无效。',
      );
      statusCaption = 'Ready';
    }
    notifyClientStateChanged();
  }

  Future<void> _hydrateRestoredDestination() async {
    interfaceEntryHookController.requestEntry(currentSection);
    await interfaceEntryHookController.awaitEntry(currentSection);
    if (lifecycleProjection.disposed) return;
    final agentId = selectedConversationAgentId.trim();
    if (agentId.isNotEmpty) await loadConversationSessions(agentId);
  }
}
