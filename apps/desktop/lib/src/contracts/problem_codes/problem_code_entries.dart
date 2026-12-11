import 'client_feature_codes.dart';
import 'native_agent_codes.dart';
import 'package:licoup/src/contracts/problem_codes/problem_code.dart';
import 'package:licoup/src/contracts/problem_codes/problem_code_domain.dart';

/// Legacy wire-code → problem-code map.
///
/// Inventory (surfaced codes mapped here):
/// - LU-RP 1000-1199 Stdio RPC, process IO, request-shape failures (22 assigned)
/// - LU-CV 1200-1499 Canonical Conversation store and group operations (17 assigned)
/// - LU-AG 1500-1899 Agent workspace conversation, dispatch, native session (50 assigned)
/// - LU-ST 1900-2199 Acativa / strategy envelope (28 assigned)
/// - LU-CL 2200-2399 Native CLI admission (16 assigned)
/// - LU-CS 2400-2499 Client state get/set (3 assigned)
/// - LU-SK 2500-2599 Skill Hub (6 assigned)
/// - LU-TG 2600-2699 Target scan and pins (5 assigned)
/// - LU-DV 2700-2899 Devices pairing and messaging (14 assigned)
/// - LU-UP 3200-3299 In-client update (11 assigned)
/// - LU-GW 3300-3499 LLM Gateway and Telegram channel (21 assigned)
/// - LU-PL 3500-3599 Adapter plugins (11 assigned)
/// - LU-AR 3600-3699 Conversation archive / snapshots (3 assigned)
/// - LU-AW 3700-3899 Subagent MCP and Assistant workflow facade (11 assigned)
/// - LU-NA 3900-4699 Native agent driver ProtocolFailure codes (360 assigned)
/// - LU-CB 4700-4799 Catalog convergence (16 assigned)
/// - LU-MC 4800-4899 MCP transfer (6 assigned)
/// - LU-OC 4900-5199 Optional collaboration plugins (64 assigned)
/// - LU-SY 5200-5299 Shell, lifecycle, shared authorization (11 assigned)
/// - LU-US 5300-5399 Agent usage and resource scans (3 assigned)
/// - LU-LY 5400-5499 Layout catalog and presentation contracts (96 assigned)
/// - LU-RL 5500-5599 Release-acceptance UI harness (12 assigned)
///
/// Aliases share one problem code: `native_agent_transport_failed`,
/// `mcp_http_transport_failed`, and `subagent_transport_failed` →
/// `transport_failed`.
/// `native_agent_timeout` → `timeout`.
///
/// Intentionally unmapped (internal-only):
/// - Acativa Graph validator strings (`workflow_state_limit`, …)
///   collapsed at the strategy RPC envelope to `workflow_invalid`.
/// - Strategy store/reducer internals (`strategy_lease_lost`, …) collapsed to
///   StrategyFailureCode / `strategy_operation_failed`.
/// - Canonical Conversation store internals (`runtime_cursor_invalid`, …)
///   collapsed at stdio RPC to `command_failed`.
/// - Native `anyhow` strings that never appear as `error.code` or Dart
///   `failureCode` / `lastError` / `reasonCode`.
const Map<String, ProblemCode> problemCodeEntries = {
  // LU-RP Stdio RPC, process IO, request-shape failures
  'invalid_args': ProblemCode(ProblemDomain.rpc, 1000),
  'mcp_http_transport_failed': ProblemCode(ProblemDomain.rpc, 1001),
  'native_agent_transport_failed': ProblemCode(ProblemDomain.rpc, 1001),
  'subagent_transport_failed': ProblemCode(ProblemDomain.rpc, 1001),
  'transport_failed': ProblemCode(ProblemDomain.rpc, 1001),
  'native_agent_timeout': ProblemCode(ProblemDomain.rpc, 1002),
  'timeout': ProblemCode(ProblemDomain.rpc, 1002),
  'invalid_json': ProblemCode(ProblemDomain.rpc, 1003),
  'invalid_method': ProblemCode(ProblemDomain.rpc, 1004),
  'invalid_params': ProblemCode(ProblemDomain.rpc, 1005),
  'invalid_portable_data_dir': ProblemCode(ProblemDomain.rpc, 1006),
  'invalid_protocol': ProblemCode(ProblemDomain.rpc, 1007),
  'invalid_request': ProblemCode(ProblemDomain.rpc, 1008),
  'invalid_request_id': ProblemCode(ProblemDomain.rpc, 1009),
  'invalid_response': ProblemCode(ProblemDomain.rpc, 1010),
  'invalid_timeout': ProblemCode(ProblemDomain.rpc, 1011),
  'invalid_workflow_id': ProblemCode(ProblemDomain.rpc, 1012),
  'private_input_transport_required': ProblemCode(ProblemDomain.rpc, 1013),
  'process_local_shutdown_failed': ProblemCode(ProblemDomain.rpc, 1014),
  'request_too_large': ProblemCode(ProblemDomain.rpc, 1015),
  'response_too_large': ProblemCode(ProblemDomain.rpc, 1016),
  'service_disposed': ProblemCode(ProblemDomain.rpc, 1017),
  'setup_failed': ProblemCode(ProblemDomain.rpc, 1018),
  'start_failed': ProblemCode(ProblemDomain.rpc, 1019),
  'streaming_command_unsupported': ProblemCode(ProblemDomain.rpc, 1020),
  'workflow_mismatch': ProblemCode(ProblemDomain.rpc, 1021),
  // LU-CV Canonical Conversation store and group operations
  'conversation_capacity_exhausted': ProblemCode(
    ProblemDomain.conversation,
    1200,
  ),
  'conversation_dispatch_failed': ProblemCode(ProblemDomain.conversation, 1201),
  'conversation_location_ambiguous': ProblemCode(
    ProblemDomain.conversation,
    1202,
  ),
  'conversation_location_unavailable': ProblemCode(
    ProblemDomain.conversation,
    1203,
  ),
  'conversation_not_found': ProblemCode(ProblemDomain.conversation, 1204),
  'conversation_persistence_failed': ProblemCode(
    ProblemDomain.conversation,
    1205,
  ),
  'conversation_state_unavailable': ProblemCode(
    ProblemDomain.conversation,
    1206,
  ),
  'invalid_conversation_location': ProblemCode(
    ProblemDomain.conversation,
    1207,
  ),
  'membership_not_runnable': ProblemCode(ProblemDomain.conversation, 1208),
  'persistent_conversation_transport_required': ProblemCode(
    ProblemDomain.conversation,
    1209,
  ),
  'profile_candidate_rejected': ProblemCode(ProblemDomain.conversation, 1210),
  'profile_intent_invalid': ProblemCode(ProblemDomain.conversation, 1211),
  'profile_intent_limit': ProblemCode(ProblemDomain.conversation, 1212),
  'profile_revision_stale': ProblemCode(ProblemDomain.conversation, 1213),
  'conversation_clear_blocked': ProblemCode(ProblemDomain.conversation, 1214),
  'continuity_assistant_turn_invalid': ProblemCode(
    ProblemDomain.conversation,
    1215,
  ),
  'conversation_operation_failed': ProblemCode(
    ProblemDomain.conversation,
    1402,
  ),
  // LU-AG Agent workspace conversation, dispatch, native session
  'agent_conversation_dispatch_failed': ProblemCode(
    ProblemDomain.agentConversation,
    1500,
  ),
  'agent_id_required': ProblemCode(ProblemDomain.agentConversation, 1501),
  'agent_identifier_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1502,
  ),
  'agent_message_input_limit': ProblemCode(
    ProblemDomain.agentConversation,
    1503,
  ),
  'agent_message_missing': ProblemCode(ProblemDomain.agentConversation, 1504),
  'agent_runtime_unsupported': ProblemCode(
    ProblemDomain.agentConversation,
    1505,
  ),
  'attachment_transport_unsupported': ProblemCode(
    ProblemDomain.agentConversation,
    1506,
  ),
  'conversation_turn_duplicate_ignored': ProblemCode(
    ProblemDomain.agentConversation,
    1507,
  ),
  'conversation_turn_queue_full': ProblemCode(
    ProblemDomain.agentConversation,
    1508,
  ),
  'conversation_working_directory_invalid': ProblemCode(
    ProblemDomain.agentConversation,
    1509,
  ),
  'conversation_working_directory_mismatch': ProblemCode(
    ProblemDomain.agentConversation,
    1510,
  ),
  'conversation_working_directory_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1511,
  ),
  'conversation_working_directory_unbounded': ProblemCode(
    ProblemDomain.agentConversation,
    1512,
  ),
  'dispatch_cancel_failed': ProblemCode(ProblemDomain.agentConversation, 1513),
  'dispatch_cancel_scope_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1514,
  ),
  'dispatch_cancel_session_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1515,
  ),
  'dispatch_cancel_unsupported': ProblemCode(
    ProblemDomain.agentConversation,
    1516,
  ),
  'dispatch_cleanup_failed': ProblemCode(ProblemDomain.agentConversation, 1517),
  'dispatch_cleanup_session_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1518,
  ),
  'dispatch_cleanup_unsupported': ProblemCode(
    ProblemDomain.agentConversation,
    1519,
  ),
  'dispatch_reattach_failed': ProblemCode(
    ProblemDomain.agentConversation,
    1520,
  ),
  'dispatch_session_id_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1521,
  ),
  'dispatch_steer_input_required': ProblemCode(
    ProblemDomain.agentConversation,
    1522,
  ),
  'dispatch_steer_outcome_unknown': ProblemCode(
    ProblemDomain.agentConversation,
    1523,
  ),
  'dispatch_steer_transport_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1524,
  ),
  'dispatch_steer_unsupported': ProblemCode(
    ProblemDomain.agentConversation,
    1525,
  ),
  'dispatch_stream_incomplete': ProblemCode(
    ProblemDomain.agentConversation,
    1526,
  ),
  'evidence_incomplete': ProblemCode(ProblemDomain.agentConversation, 1527),
  'evidence_missing': ProblemCode(ProblemDomain.agentConversation, 1528),
  'evidence_stale_or_incomplete': ProblemCode(
    ProblemDomain.agentConversation,
    1529,
  ),
  'exact_session_resume_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1530,
  ),
  'native_agent_executable_not_detected': ProblemCode(
    ProblemDomain.agentConversation,
    1531,
  ),
  'native_agent_executable_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1532,
  ),
  'native_agent_model_not_discovered': ProblemCode(
    ProblemDomain.agentConversation,
    1533,
  ),
  'native_agent_reasoning_effort_not_discovered': ProblemCode(
    ProblemDomain.agentConversation,
    1534,
  ),
  'native_agent_runtime_profile_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1535,
  ),
  'native_effective_settings_mismatch': ProblemCode(
    ProblemDomain.agentConversation,
    1536,
  ),
  'native_history_load_failed': ProblemCode(
    ProblemDomain.agentConversation,
    1537,
  ),
  'native_session_id_mismatch': ProblemCode(
    ProblemDomain.agentConversation,
    1538,
  ),
  'native_session_id_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1539,
  ),
  'native_session_id_missing_from_result': ProblemCode(
    ProblemDomain.agentConversation,
    1540,
  ),
  'native_session_open_failed': ProblemCode(
    ProblemDomain.agentConversation,
    1541,
  ),
  'native_session_unresolved': ProblemCode(
    ProblemDomain.agentConversation,
    1542,
  ),
  'official_native_lane_missing': ProblemCode(
    ProblemDomain.agentConversation,
    1543,
  ),
  'queued_conversation_session_unresolved': ProblemCode(
    ProblemDomain.agentConversation,
    1544,
  ),
  'runtime_evidence_binding_mismatch': ProblemCode(
    ProblemDomain.agentConversation,
    1545,
  ),
  'runtime_message_send_unavailable': ProblemCode(
    ProblemDomain.agentConversation,
    1546,
  ),
  'stream_protocol_failed': ProblemCode(ProblemDomain.agentConversation, 1547),
  'terminal_result_invalid': ProblemCode(ProblemDomain.agentConversation, 1548),
  'virtual_machine_connection_invalid': ProblemCode(
    ProblemDomain.agentConversation,
    1549,
  ),
  // LU-ST Acativa / strategy envelope
  'binding_incomplete': ProblemCode(ProblemDomain.strategy, 1900),
  'callback_conflict': ProblemCode(ProblemDomain.strategy, 1901),
  'callback_stale': ProblemCode(ProblemDomain.strategy, 1902),
  'definition_not_found': ProblemCode(ProblemDomain.strategy, 1903),
  'effect_failed': ProblemCode(ProblemDomain.strategy, 1904),
  'effect_in_doubt': ProblemCode(ProblemDomain.strategy, 1905),
  'effect_outcome_unknown': ProblemCode(ProblemDomain.strategy, 1906),
  'effect_temporarily_unavailable': ProblemCode(ProblemDomain.strategy, 1907),
  'package_duplicate_entry': ProblemCode(ProblemDomain.strategy, 1908),
  'package_entry_invalid': ProblemCode(ProblemDomain.strategy, 1909),
  'package_layout_invalid': ProblemCode(ProblemDomain.strategy, 1910),
  'package_resource_limit': ProblemCode(ProblemDomain.strategy, 1911),
  'package_too_large': ProblemCode(ProblemDomain.strategy, 1912),
  'package_unavailable': ProblemCode(ProblemDomain.strategy, 1913),
  'permit_denied': ProblemCode(ProblemDomain.strategy, 1914),
  'preparation_not_found': ProblemCode(ProblemDomain.strategy, 1915),
  'quota_exhausted': ProblemCode(ProblemDomain.strategy, 1916),
  'revision_conflict': ProblemCode(ProblemDomain.strategy, 1917),
  'run_not_found': ProblemCode(ProblemDomain.strategy, 1918),
  'run_not_retryable': ProblemCode(ProblemDomain.strategy, 1919),
  'runtime_drifted': ProblemCode(ProblemDomain.strategy, 1920),
  'runtime_unavailable': ProblemCode(ProblemDomain.strategy, 1921),
  'sandbox_unavailable': ProblemCode(ProblemDomain.strategy, 1922),
  'strategy_actor_quota_exhausted': ProblemCode(ProblemDomain.strategy, 1923),
  'strategy_operation_failed': ProblemCode(ProblemDomain.strategy, 1924),
  'strategy_run_start_failed': ProblemCode(ProblemDomain.strategy, 1925),
  'unsupported_action': ProblemCode(ProblemDomain.strategy, 1926),
  'workflow_invalid': ProblemCode(ProblemDomain.strategy, 1927),
  'graph_invalid': ProblemCode(ProblemDomain.strategy, 1928),
  'graph_preflight_rejected': ProblemCode(ProblemDomain.strategy, 1929),
  'graph_identity_rejected': ProblemCode(ProblemDomain.strategy, 1930),
  'strategy_idempotency_conflict': ProblemCode(ProblemDomain.strategy, 1931),
  // LU-CL Native CLI admission
  'cli_argument_bytes_exceeded': ProblemCode(ProblemDomain.cli, 2200),
  'cli_argument_count_exceeded': ProblemCode(ProblemDomain.cli, 2201),
  'cli_argument_unexpected': ProblemCode(ProblemDomain.cli, 2202),
  'cli_command_missing': ProblemCode(ProblemDomain.cli, 2203),
  'cli_command_unknown': ProblemCode(ProblemDomain.cli, 2204),
  'cli_json_invalid': ProblemCode(ProblemDomain.cli, 2205),
  'cli_operation_unsupported': ProblemCode(ProblemDomain.cli, 2206),
  'cli_option_constraint_violation': ProblemCode(ProblemDomain.cli, 2207),
  'cli_option_duplicate': ProblemCode(ProblemDomain.cli, 2208),
  'cli_option_unknown': ProblemCode(ProblemDomain.cli, 2209),
  'cli_option_value_missing': ProblemCode(ProblemDomain.cli, 2210),
  'cli_required_argument_missing': ProblemCode(ProblemDomain.cli, 2211),
  'cli_required_option_missing': ProblemCode(ProblemDomain.cli, 2212),
  'command_failed': ProblemCode(ProblemDomain.cli, 2213),
  'command_panicked': ProblemCode(ProblemDomain.cli, 2214),
  'command_usage': ProblemCode(ProblemDomain.cli, 2215),
  // LU-CS Client state get/set
  'invalid_collection': ProblemCode(ProblemDomain.clientState, 2400),
  'invalid_document': ProblemCode(ProblemDomain.clientState, 2401),
  'state_operation_failed': ProblemCode(ProblemDomain.clientState, 2402),
  // LU-SK Skill Hub
  'skill_delete_apply_failed': ProblemCode(ProblemDomain.skillHub, 2500),
  'skill_delete_plan_failed': ProblemCode(ProblemDomain.skillHub, 2501),
  'skill_hub_operation_failed': ProblemCode(ProblemDomain.skillHub, 2502),
  'skill_hub_preferences_save_failed': ProblemCode(
    ProblemDomain.skillHub,
    2503,
  ),
  'skill_usage_report_failed': ProblemCode(ProblemDomain.skillHub, 2504),
  'skill_usage_scan_failed': ProblemCode(ProblemDomain.skillHub, 2505),
  // LU-TG Target scan and pins
  'target_add_failed': ProblemCode(ProblemDomain.targets, 2600),
  'target_inspect_failed': ProblemCode(ProblemDomain.targets, 2601),
  'target_pin_save_failed': ProblemCode(ProblemDomain.targets, 2602),
  'target_scan_failed': ProblemCode(ProblemDomain.targets, 2603),
  'target_tab_order_save_failed': ProblemCode(ProblemDomain.targets, 2604),
  // LU-DV Devices pairing and messaging
  // LU-UP In-client update
  'devices_station_invalid': ProblemCode(ProblemDomain.devices, 2700),
  'devices_invitation_required': ProblemCode(ProblemDomain.devices, 2701),
  'devices_pairing_code_required': ProblemCode(ProblemDomain.devices, 2702),
  'devices_peer_required': ProblemCode(ProblemDomain.devices, 2703),
  'devices_message_agent_required': ProblemCode(ProblemDomain.devices, 2704),
  'devices_message_body_required': ProblemCode(ProblemDomain.devices, 2705),
  'devices_pairing_code_copy_failed': ProblemCode(ProblemDomain.devices, 2706),
  'devices_command_failed': ProblemCode(ProblemDomain.devices, 2707),
  'devices_status_invalid': ProblemCode(ProblemDomain.devices, 2708),
  'devices_payload_invalid': ProblemCode(ProblemDomain.devices, 2709),
  'devices_pair_offer_invalid': ProblemCode(ProblemDomain.devices, 2710),
  'devices_message_send_invalid': ProblemCode(ProblemDomain.devices, 2711),
  'devices_message_results_invalid': ProblemCode(ProblemDomain.devices, 2712),
  'devices_message_result_invalid': ProblemCode(ProblemDomain.devices, 2713),
  'client_update_apply_failed': ProblemCode(ProblemDomain.clientUpdate, 3200),
  'client_update_apply_invalid': ProblemCode(ProblemDomain.clientUpdate, 3201),
  'client_update_check_failed': ProblemCode(ProblemDomain.clientUpdate, 3202),
  'client_update_check_invalid': ProblemCode(ProblemDomain.clientUpdate, 3203),
  'client_update_check_missing_artifact_receipt': ProblemCode(
    ProblemDomain.clientUpdate,
    3204,
  ),
  'client_update_download_failed': ProblemCode(
    ProblemDomain.clientUpdate,
    3205,
  ),
  'client_update_download_invalid': ProblemCode(
    ProblemDomain.clientUpdate,
    3206,
  ),
  'client_update_verify_failed': ProblemCode(ProblemDomain.clientUpdate, 3209),
  'client_update_verify_invalid': ProblemCode(ProblemDomain.clientUpdate, 3210),
  // LU-GW LLM Gateway and Telegram channel
  'llm_api_key_credential_unavailable': ProblemCode(
    ProblemDomain.gateway,
    3300,
  ),
  'llm_api_key_system_keyring_unavailable': ProblemCode(
    ProblemDomain.gateway,
    3301,
  ),
  'llm_gateway_config_invalid': ProblemCode(ProblemDomain.gateway, 3302),
  'llm_gateway_credentials_control_denied': ProblemCode(
    ProblemDomain.gateway,
    3303,
  ),
  'llm_gateway_credentials_control_failed': ProblemCode(
    ProblemDomain.gateway,
    3304,
  ),
  'llm_gateway_credentials_control_unavailable': ProblemCode(
    ProblemDomain.gateway,
    3305,
  ),
  'llm_gateway_port_invalid': ProblemCode(ProblemDomain.gateway, 3306),
  'llm_gateway_session_credentials_unavailable': ProblemCode(
    ProblemDomain.gateway,
    3307,
  ),
  'llm_gateway_sidecar_missing': ProblemCode(ProblemDomain.gateway, 3308),
  'llm_gateway_start_failed': ProblemCode(ProblemDomain.gateway, 3309),
  'llm_gateway_stop_failed': ProblemCode(ProblemDomain.gateway, 3310),
  'service_not_running': ProblemCode(ProblemDomain.gateway, 3311),
  'telegram_gateway_agent_required': ProblemCode(ProblemDomain.gateway, 3312),
  'telegram_gateway_api_failed': ProblemCode(ProblemDomain.gateway, 3313),
  'telegram_gateway_conflict': ProblemCode(ProblemDomain.gateway, 3314),
  'telegram_gateway_failed': ProblemCode(ProblemDomain.gateway, 3315),
  'telegram_gateway_json_invalid': ProblemCode(ProblemDomain.gateway, 3316),
  'telegram_gateway_network_failed': ProblemCode(ProblemDomain.gateway, 3317),
  'telegram_gateway_open_failed': ProblemCode(ProblemDomain.gateway, 3318),
  'telegram_gateway_send_failed': ProblemCode(ProblemDomain.gateway, 3319),
  'telegram_gateway_token_invalid': ProblemCode(ProblemDomain.gateway, 3320),
  // LU-PL Adapter plugins
  'adapter_native_capability_duplicate': ProblemCode(
    ProblemDomain.plugins,
    3500,
  ),
  'adapter_native_capability_kind_invalid': ProblemCode(
    ProblemDomain.plugins,
    3501,
  ),
  'adapter_plugin_action_not_declared': ProblemCode(
    ProblemDomain.plugins,
    3502,
  ),
  'adapter_plugin_agent_duplicate': ProblemCode(ProblemDomain.plugins, 3503),
  'adapter_plugin_builtin_action_invalid': ProblemCode(
    ProblemDomain.plugins,
    3504,
  ),
  'adapter_plugin_catalog_invalid': ProblemCode(ProblemDomain.plugins, 3505),
  'adapter_plugin_catalog_refresh_failed': ProblemCode(
    ProblemDomain.plugins,
    3506,
  ),
  'adapter_plugin_entry_duplicate': ProblemCode(ProblemDomain.plugins, 3507),
  'adapter_plugin_lifecycle_action_invalid': ProblemCode(
    ProblemDomain.plugins,
    3508,
  ),
  'adapter_plugin_management_kind_invalid': ProblemCode(
    ProblemDomain.plugins,
    3509,
  ),
  'adapter_plugin_missing': ProblemCode(ProblemDomain.plugins, 3510),
  // LU-AR Conversation archive / snapshots
  'conversation_archive_destination_required': ProblemCode(
    ProblemDomain.archive,
    3600,
  ),
  'conversation_archive_operation_failed': ProblemCode(
    ProblemDomain.archive,
    3601,
  ),
  'snapshot_restore_failed': ProblemCode(ProblemDomain.archive, 3602),
  // LU-AW Subagent MCP and Assistant workflow facade
  'invalid_working_directory': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3719,
  ),
  'main_agent_unbound': ProblemCode(ProblemDomain.assistantWorkflow, 3720),
  'scan_failed': ProblemCode(ProblemDomain.assistantWorkflow, 3723),
  'server_busy': ProblemCode(ProblemDomain.assistantWorkflow, 3724),
  'subagent_cancel_unavailable': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3725,
  ),
  'subagent_model_required_for_effort': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3726,
  ),
  'subagent_model_unavailable': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3727,
  ),
  'subagent_output_limit': ProblemCode(ProblemDomain.assistantWorkflow, 3728),
  'subagent_reasoning_effort_unavailable': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3729,
  ),
  'subagent_resume_unavailable': ProblemCode(
    ProblemDomain.assistantWorkflow,
    3730,
  ),
  'subagent_unavailable': ProblemCode(ProblemDomain.assistantWorkflow, 3731),
  ...nativeAgentCodes,
  // LU-CB Catalog convergence
  'catalog_disabled': ProblemCode(ProblemDomain.catalog, 4700),
  'catalog_discovery_invalid': ProblemCode(ProblemDomain.catalog, 4701),
  'catalog_invalidation_invalid': ProblemCode(ProblemDomain.catalog, 4702),
  'catalog_invalidation_result_invalid': ProblemCode(
    ProblemDomain.catalog,
    4703,
  ),
  'catalog_not_configured': ProblemCode(ProblemDomain.catalog, 4704),
  'catalog_operation_unsupported': ProblemCode(ProblemDomain.catalog, 4705),
  'catalog_partition_capacity': ProblemCode(ProblemDomain.catalog, 4706),
  'catalog_reconciliation_failed': ProblemCode(ProblemDomain.catalog, 4707),
  'catalog_reconciling': ProblemCode(ProblemDomain.catalog, 4708),
  'catalog_refresh_rejected': ProblemCode(ProblemDomain.catalog, 4709),
  'catalog_snapshot_invalid': ProblemCode(ProblemDomain.catalog, 4710),
  'catalog_status_cohort_invalid': ProblemCode(ProblemDomain.catalog, 4711),
  'catalog_status_count_invalid': ProblemCode(ProblemDomain.catalog, 4712),
  'catalog_status_failed': ProblemCode(ProblemDomain.catalog, 4713),
  'catalog_status_revision_invalid': ProblemCode(ProblemDomain.catalog, 4714),
  'catalog_status_schema_invalid': ProblemCode(ProblemDomain.catalog, 4715),
  // LU-MC MCP transfer
  'mcp_transfer_confirmation_required': ProblemCode(ProblemDomain.mcp, 4800),
  'mcp_transfer_execute_failed': ProblemCode(ProblemDomain.mcp, 4801),
  'mcp_transfer_preview_failed': ProblemCode(ProblemDomain.mcp, 4802),
  'mcp_transfer_preview_invalid': ProblemCode(ProblemDomain.mcp, 4803),
  'mcp_transfer_preview_required': ProblemCode(ProblemDomain.mcp, 4804),
  'mcp_transfer_result_invalid': ProblemCode(ProblemDomain.mcp, 4805),
  ...clientFeatureCodes,
};
