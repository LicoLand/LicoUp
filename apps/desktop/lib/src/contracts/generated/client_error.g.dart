enum ClientErrorCode {
  invalidRequest("invalid_request"),
  agentIdentifierMissing("agent_identifier_missing"),
  agentMessageMissing("agent_message_missing"),
  agentMessageInputLimit("agent_message_input_limit"),
  agentRuntimeUnsupported("agent_runtime_unsupported"),
  nativeAgentRuntimeProfileUnavailable(
    "native_agent_runtime_profile_unavailable",
  ),
  nativeAgentExecutableUnavailable("native_agent_executable_unavailable"),
  agentConversationDispatchFailed("agent_conversation_dispatch_failed"),
  streamProtocolFailed("stream_protocol_failed"),
  terminalResultInvalid("terminal_result_invalid"),
  commandFailed("command_failed"),
  dataHomeOperationFailed("data_home_operation_failed"),
  dataHomeOperationRequiresDedicatedProcess(
    "data_home_operation_requires_dedicated_process",
  ),
  dataHomeConfirmationRequired("data_home_confirmation_required"),
  dataHomeCopyFailed("data_home_copy_failed"),
  dataHomeCopyUnsupportedEntry("data_home_copy_unsupported_entry"),
  dataHomeDestinationExists("data_home_destination_exists"),
  dataHomeDestinationInvalid("data_home_destination_invalid"),
  dataHomeDestinationNested("data_home_destination_nested"),
  dataHomeDestinationUnavailable("data_home_destination_unavailable"),
  dataHomeEnvironmentSelected("data_home_environment_selected"),
  dataHomePreviousRootCleanupFailed("data_home_previous_root_cleanup_failed"),
  dataHomePreviousRootMarkerCleanupFailed(
    "data_home_previous_root_marker_cleanup_failed",
  ),
  dataHomePreviousRootInvalid("data_home_previous_root_invalid"),
  dataHomePreviousRootUnavailable("data_home_previous_root_unavailable"),
  dataHomeRecoveryAutostartFailed("data_home_recovery_autostart_failed"),
  dataHomeRecoveryCleanupFailed("data_home_recovery_cleanup_failed"),
  dataHomeRecoveryNotAvailable("data_home_recovery_not_available"),
  dataHomeRecoveryNotRequired("data_home_recovery_not_required"),
  dataHomeRelocationRecoveryRequired("data_home_relocation_recovery_required"),
  dataHomeSelectionChanged("data_home_selection_changed"),
  dataHomeSourceUnavailable("data_home_source_unavailable"),
  commandPanicked("command_panicked"),
  responseTooLarge("response_too_large"),
  requestTooLarge("request_too_large"),
  invalidJson("invalid_json"),
  invalidProtocol("invalid_protocol"),
  invalidRequestId("invalid_request_id"),
  invalidWorkflowId("invalid_workflow_id"),
  invalidMethod("invalid_method"),
  invalidArgs("invalid_args"),
  invalidPortableDataDir("invalid_portable_data_dir"),
  invalidParams("invalid_params"),
  invalidCollection("invalid_collection"),
  invalidDocument("invalid_document"),
  stateOperationFailed("state_operation_failed"),
  selectionMatrixUnavailable("selection_matrix_unavailable"),
  selectionPolicyUnavailable("selection_policy_unavailable"),
  selectionPolicyInvalidRevision("selection_policy_invalid_revision"),
  selectionPolicyAlreadyAdopted("selection_policy_already_adopted"),
  selectionPolicyPredecessorUnexpected(
    "selection_policy_predecessor_unexpected",
  ),
  selectionPolicyRevisionConflict("selection_policy_revision_conflict"),
  selectionPolicyNotAdopted("selection_policy_not_adopted"),
  selectionPolicySupersedeStale("selection_policy_supersede_stale"),
  selectionPolicyNotInForce("selection_policy_not_in_force"),
  selectionPolicyPredecessorUnknown("selection_policy_predecessor_unknown"),
  workflowMismatch("workflow_mismatch"),
  commandUsage("command_usage"),
  streamingCommandUnsupported("streaming_command_unsupported"),
  authorizationRequired("authorization_required"),
  authorizationFailed("authorization_failed"),
  processLocalShutdownFailed("process_local_shutdown_failed"),
  privateInputTransportRequired("private_input_transport_required"),
  cliCommandMissing("cli_command_missing"),
  cliCommandUnknown("cli_command_unknown"),
  cliOperationUnsupported("cli_operation_unsupported"),
  cliRequiredArgumentMissing("cli_required_argument_missing"),
  cliArgumentUnexpected("cli_argument_unexpected"),
  cliOptionUnknown("cli_option_unknown"),
  cliRequiredOptionMissing("cli_required_option_missing"),
  cliOptionValueMissing("cli_option_value_missing"),
  cliOptionDuplicate("cli_option_duplicate"),
  cliOptionConstraintViolation("cli_option_constraint_violation"),
  cliJsonInvalid("cli_json_invalid"),
  cliArgumentCountExceeded("cli_argument_count_exceeded"),
  cliArgumentBytesExceeded("cli_argument_bytes_exceeded"),
  unknown('');

  const ClientErrorCode(this.wireName);
  final String wireName;

  static ClientErrorCode fromWire(Object? value) {
    if (value is! String) return ClientErrorCode.unknown;
    for (final candidate in ClientErrorCode.values) {
      if (candidate != ClientErrorCode.unknown && candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientErrorCode.unknown;
  }
}

enum ClientErrorStage {
  requestValidation("request/validation"),
  cliAdmission("cli/admission"),
  discoveryAdapter("discovery/adapter"),
  discoveryDriver("discovery/driver"),
  processLaunch("process/launch"),
  conversationDispatch("conversation/dispatch"),
  conversationStreamReceive("conversation/stream_receive"),
  conversationTerminalResult("conversation/terminal_result"),
  stdioRpcResponse("stdio_rpc/response"),
  unknown('');

  const ClientErrorStage(this.wireName);
  final String wireName;

  static ClientErrorStage fromWire(Object? value) {
    if (value is! String) return ClientErrorStage.unknown;
    for (final candidate in ClientErrorStage.values) {
      if (candidate != ClientErrorStage.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientErrorStage.unknown;
  }
}

enum ClientErrorComponent {
  stdioRpc("stdio_rpc"),
  runtimeAdapter("runtime_adapter"),
  runtimeProcess("runtime_process"),
  conversationRuntime("conversation_runtime"),
  nativeCli("native_cli"),
  unknown('');

  const ClientErrorComponent(this.wireName);
  final String wireName;

  static ClientErrorComponent fromWire(Object? value) {
    if (value is! String) return ClientErrorComponent.unknown;
    for (final candidate in ClientErrorComponent.values) {
      if (candidate != ClientErrorComponent.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientErrorComponent.unknown;
  }
}

enum ClientErrorRecovery {
  correctRequest("correct_request"),
  useCliHelp("use_cli_help"),
  correctCommandArguments("correct_command_arguments"),
  provideValidJson("provide_valid_json"),
  reduceCommandArguments("reduce_command_arguments"),
  selectSupportedAdapter("select_supported_adapter"),
  installOrRetryRuntime("install_or_retry_runtime"),
  preserveDraftAndRetry("preserve_draft_and_retry"),
  reviewTerminalResult("review_terminal_result"),
  retryOrReviewRequest("retry_or_review_request"),
  unknown('');

  const ClientErrorRecovery(this.wireName);
  final String wireName;

  static ClientErrorRecovery fromWire(Object? value) {
    if (value is! String) return ClientErrorRecovery.unknown;
    for (final candidate in ClientErrorRecovery.values) {
      if (candidate != ClientErrorRecovery.unknown &&
          candidate.wireName == value) {
        return candidate;
      }
    }
    return ClientErrorRecovery.unknown;
  }
}

final class ClientError {
  const ClientError({
    required this.code,
    required this.stage,
    required this.component,
    required this.retryable,
    required this.recovery,
    this.presentationArgs = const <String, String>{},
  });

  factory ClientError.fromJson(Map<String, Object?> json) {
    final rawArgs = json['presentationArgs'];
    final args = <String, String>{};
    if (rawArgs is Map) {
      for (final entry in rawArgs.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is String &&
            value is String &&
            _allowedPresentationKeys.contains(key) &&
            key.length <= 32 &&
            value.length <= 96 &&
            args.length < 4) {
          args[key] = value;
        }
      }
    }
    return ClientError(
      code: ClientErrorCode.fromWire(json['code']),
      stage: ClientErrorStage.fromWire(json['stage']),
      component: ClientErrorComponent.fromWire(json['component']),
      retryable: json['retryable'] == true,
      recovery: ClientErrorRecovery.fromWire(json['recovery']),
      presentationArgs: Map.unmodifiable(args),
    );
  }

  final ClientErrorCode code;
  final ClientErrorStage stage;
  final ClientErrorComponent component;
  final bool retryable;
  final ClientErrorRecovery recovery;
  final Map<String, String> presentationArgs;

  bool get isUnknown =>
      code == ClientErrorCode.unknown ||
      stage == ClientErrorStage.unknown ||
      component == ClientErrorComponent.unknown ||
      recovery == ClientErrorRecovery.unknown;

  Map<String, Object> toJson() => <String, Object>{
    'code': code.wireName,
    'stage': stage.wireName,
    'component': component.wireName,
    'retryable': retryable,
    'recovery': recovery.wireName,
    'presentationArgs': presentationArgs,
  };

  static const _allowedPresentationKeys = <String>{
    "agentLabel",
    "field",
    "resultKind",
    "runtimeLabel",
    "sequence",
  };
}
