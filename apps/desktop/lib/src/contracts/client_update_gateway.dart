import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:licoup/src/contracts/client_update_models.dart';

abstract interface class ClientUpdateTrackPreference {
  Future<ReleaseTrack?> load();
  Future<void> save(ReleaseTrack track);
}

abstract interface class ClientUpdateGateway {
  Future<ClientUpdateStatus> status({
    required AgentCommandRunner agentService,
    String targetReleaseTrack = '',
    String source = 'local',
    String repo = kClientUpdateGithubRepo,
    String stateRoot = '',
    String dataRoot = '',
  });

  /// Checks a signed update manifest from a local file pair (local source) or
  /// from the latest GitHub release of `repo` (github source). For the github
  /// source the bundled public keys are used and `manifestPath` is ignored.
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
  });

  /// Stages the update artifact. Local source copies `sourcePath`; github
  /// source streams the signed artifact url from the cached manifest.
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
  });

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
  });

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
  });
}
