import 'package:licoup/src/contracts/problem_codes/problem_code.dart';
import 'package:licoup/src/contracts/problem_codes/problem_code_domain.dart';

const clientFeatureCodes = <String, ProblemCode>{
  // LU-OC Optional collaboration plugins
  'optional_collaboration_capability_disabled': ProblemCode(
    ProblemDomain.collaboration,
    4900,
  ),
  'optional_collaboration_digest_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4901,
  ),
  'optional_collaboration_disable_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4902,
  ),
  'optional_collaboration_disable_failed': ProblemCode(
    ProblemDomain.collaboration,
    4903,
  ),
  'optional_collaboration_enable_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4904,
  ),
  'optional_collaboration_enable_failed': ProblemCode(
    ProblemDomain.collaboration,
    4905,
  ),
  'optional_collaboration_git_commit_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4906,
  ),
  'optional_collaboration_github_url_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4907,
  ),
  'optional_collaboration_install_apply_failed': ProblemCode(
    ProblemDomain.collaboration,
    4908,
  ),
  'optional_collaboration_install_cancel_failed': ProblemCode(
    ProblemDomain.collaboration,
    4909,
  ),
  'optional_collaboration_install_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4910,
  ),
  'optional_collaboration_install_plan_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4911,
  ),
  'optional_collaboration_install_plan_failed': ProblemCode(
    ProblemDomain.collaboration,
    4912,
  ),
  'optional_collaboration_install_plan_required': ProblemCode(
    ProblemDomain.collaboration,
    4913,
  ),
  'optional_collaboration_list_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4914,
  ),
  'optional_collaboration_load_policy_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4915,
  ),
  'optional_collaboration_local_apply_failed': ProblemCode(
    ProblemDomain.collaboration,
    4916,
  ),
  'optional_collaboration_local_destination_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4917,
  ),
  'optional_collaboration_local_plan_failed': ProblemCode(
    ProblemDomain.collaboration,
    4918,
  ),
  'optional_collaboration_local_plan_required': ProblemCode(
    ProblemDomain.collaboration,
    4919,
  ),
  'optional_collaboration_local_selection_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4920,
  ),
  'optional_collaboration_local_server_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4921,
  ),
  'optional_collaboration_local_server_start_failed': ProblemCode(
    ProblemDomain.collaboration,
    4922,
  ),
  'optional_collaboration_local_server_start_state_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4923,
  ),
  'optional_collaboration_local_server_status_failed': ProblemCode(
    ProblemDomain.collaboration,
    4924,
  ),
  'optional_collaboration_local_server_stop_failed': ProblemCode(
    ProblemDomain.collaboration,
    4925,
  ),
  'optional_collaboration_local_server_stop_state_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4926,
  ),
  'optional_collaboration_local_server_uninstall_failed': ProblemCode(
    ProblemDomain.collaboration,
    4927,
  ),
  'optional_collaboration_local_server_uninstall_state_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4928,
  ),
  'optional_collaboration_mcp_apply_failed': ProblemCode(
    ProblemDomain.collaboration,
    4929,
  ),
  'optional_collaboration_mcp_catalog_policy_required': ProblemCode(
    ProblemDomain.collaboration,
    4930,
  ),
  'optional_collaboration_mcp_destinations_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4931,
  ),
  'optional_collaboration_mcp_plan_failed': ProblemCode(
    ProblemDomain.collaboration,
    4932,
  ),
  'optional_collaboration_mcp_plan_required': ProblemCode(
    ProblemDomain.collaboration,
    4933,
  ),
  'optional_collaboration_mcp_selection_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4934,
  ),
  'optional_collaboration_plugin_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4935,
  ),
  'optional_collaboration_plugin_required': ProblemCode(
    ProblemDomain.collaboration,
    4936,
  ),
  'optional_collaboration_runner_trust_change_requires_uninstall': ProblemCode(
    ProblemDomain.collaboration,
    4937,
  ),
  'optional_collaboration_runner_trust_changed': ProblemCode(
    ProblemDomain.collaboration,
    4938,
  ),
  'optional_collaboration_runner_trust_import_confirmation_required':
      ProblemCode(ProblemDomain.collaboration, 4939),
  'optional_collaboration_runner_trust_import_failed': ProblemCode(
    ProblemDomain.collaboration,
    4940,
  ),
  'optional_collaboration_runner_trust_input_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4941,
  ),
  'optional_collaboration_runner_trust_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4942,
  ),
  'optional_collaboration_runner_trust_missing': ProblemCode(
    ProblemDomain.collaboration,
    4943,
  ),
  'optional_collaboration_runner_trust_remove_confirmation_required':
      ProblemCode(ProblemDomain.collaboration, 4944),
  'optional_collaboration_runner_trust_remove_failed': ProblemCode(
    ProblemDomain.collaboration,
    4945,
  ),
  'optional_collaboration_runner_trust_remove_requires_uninstall': ProblemCode(
    ProblemDomain.collaboration,
    4946,
  ),
  'optional_collaboration_source_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4947,
  ),
  'optional_collaboration_status_failed': ProblemCode(
    ProblemDomain.collaboration,
    4948,
  ),
  'optional_collaboration_uninstall_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4949,
  ),
  'optional_collaboration_uninstall_digest_required': ProblemCode(
    ProblemDomain.collaboration,
    4950,
  ),
  'optional_collaboration_uninstall_failed': ProblemCode(
    ProblemDomain.collaboration,
    4951,
  ),
  'optional_collaboration_workflow_cancel_failed': ProblemCode(
    ProblemDomain.collaboration,
    4952,
  ),
  'optional_collaboration_workflow_catalog_failed': ProblemCode(
    ProblemDomain.collaboration,
    4953,
  ),
  'optional_collaboration_workflow_catalog_required': ProblemCode(
    ProblemDomain.collaboration,
    4954,
  ),
  'optional_collaboration_workflow_confirmation_required': ProblemCode(
    ProblemDomain.collaboration,
    4955,
  ),
  'optional_collaboration_workflow_kind_mismatch': ProblemCode(
    ProblemDomain.collaboration,
    4956,
  ),
  'optional_collaboration_workflow_plan_required': ProblemCode(
    ProblemDomain.collaboration,
    4957,
  ),
  'optional_local_server_adapter_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4958,
  ),
  'optional_local_server_bind_host_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4959,
  ),
  'optional_local_server_mutation_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4960,
  ),
  'optional_local_server_policy_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4961,
  ),
  'optional_local_server_port_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4962,
  ),
  'optional_local_server_status_invalid': ProblemCode(
    ProblemDomain.collaboration,
    4963,
  ),
  // LU-SY Shell, lifecycle, shared authorization
  'agent_hub_ordinary_capability_incomplete': ProblemCode(
    ProblemDomain.system,
    5200,
  ),
  'appearance_preset_reload_failed': ProblemCode(ProblemDomain.system, 5201),
  'authorization_failed': ProblemCode(ProblemDomain.system, 5202),
  'authorization_required': ProblemCode(ProblemDomain.system, 5203),
  'authorization_stale': ProblemCode(ProblemDomain.system, 5204),
  'client_workspace_manifest_incompatible': ProblemCode(
    ProblemDomain.system,
    5205,
  ),
  'current_view_agent_identity_invalid': ProblemCode(
    ProblemDomain.system,
    5206,
  ),
  'current_view_group_identity_invalid': ProblemCode(
    ProblemDomain.system,
    5207,
  ),
  'current_view_welcome_identity_invalid': ProblemCode(
    ProblemDomain.system,
    5208,
  ),
  'plan_document_invalid': ProblemCode(ProblemDomain.system, 5209),
  'workspace_manifest_not_an_object': ProblemCode(ProblemDomain.system, 5210),
  // LU-US Agent usage and resource scans
  'agent_resource_scan_failed': ProblemCode(ProblemDomain.usage, 5300),
  'agent_usage_reports_failed': ProblemCode(ProblemDomain.usage, 5301),
  'agent_usage_scan_failed': ProblemCode(ProblemDomain.usage, 5302),
  // LU-LY Layout catalog and presentation contracts
  'dashboard_desktop_destination_invalid': ProblemCode(
    ProblemDomain.layout,
    5400,
  ),
  'dashboard_desktop_surface_invalid': ProblemCode(ProblemDomain.layout, 5401),
  'dashboard_mobile_shell_contract_invalid': ProblemCode(
    ProblemDomain.layout,
    5402,
  ),
  'invalid_layout_profile_id': ProblemCode(ProblemDomain.layout, 5403),
  'layout_agents_presentation_missing': ProblemCode(ProblemDomain.layout, 5404),
  'layout_agents_strategy_missing': ProblemCode(ProblemDomain.layout, 5405),
  'layout_catalog_default_invalid': ProblemCode(ProblemDomain.layout, 5406),
  'layout_catalog_profile_duplicate': ProblemCode(ProblemDomain.layout, 5407),
  'layout_catalog_profile_missing': ProblemCode(ProblemDomain.layout, 5408),
  'layout_catalog_revision_invalid': ProblemCode(ProblemDomain.layout, 5409),
  'layout_catalog_variant_duplicate': ProblemCode(ProblemDomain.layout, 5410),
  'layout_catalog_variant_missing': ProblemCode(ProblemDomain.layout, 5411),
  'layout_catalog_variant_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5412,
  ),
  'layout_catalog_variant_profile_unknown': ProblemCode(
    ProblemDomain.layout,
    5413,
  ),
  'layout_catalog_variant_unregistered': ProblemCode(
    ProblemDomain.layout,
    5414,
  ),
  'layout_catalog_viewport_unsupported': ProblemCode(
    ProblemDomain.layout,
    5415,
  ),
  'layout_composition_bundle_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5416,
  ),
  'layout_composition_definition_missing': ProblemCode(
    ProblemDomain.layout,
    5417,
  ),
  'layout_composition_profile_duplicate': ProblemCode(
    ProblemDomain.layout,
    5418,
  ),
  'layout_definition_bundle_missing': ProblemCode(ProblemDomain.layout, 5419),
  'layout_definition_profile_mismatch': ProblemCode(ProblemDomain.layout, 5420),
  'layout_definition_surface_duplicate': ProblemCode(
    ProblemDomain.layout,
    5421,
  ),
  'layout_definition_surface_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5422,
  ),
  'layout_destination_contract_key_mismatch': ProblemCode(
    ProblemDomain.layout,
    5423,
  ),
  'layout_destination_contract_not_found': ProblemCode(
    ProblemDomain.layout,
    5424,
  ),
  'layout_destination_contract_registration_invalid': ProblemCode(
    ProblemDomain.layout,
    5425,
  ),
  'layout_destination_contract_type_mismatch': ProblemCode(
    ProblemDomain.layout,
    5426,
  ),
  'layout_destination_port_lease_foreign': ProblemCode(
    ProblemDomain.layout,
    5427,
  ),
  'layout_destination_port_lease_released': ProblemCode(
    ProblemDomain.layout,
    5428,
  ),
  'layout_destination_port_resolver_active_leases': ProblemCode(
    ProblemDomain.layout,
    5429,
  ),
  'layout_destination_port_resolver_closed': ProblemCode(
    ProblemDomain.layout,
    5430,
  ),
  'layout_environment_insets_invalid': ProblemCode(ProblemDomain.layout, 5431),
  'layout_environment_keyboard_inset_invalid': ProblemCode(
    ProblemDomain.layout,
    5432,
  ),
  'layout_environment_size_invalid': ProblemCode(ProblemDomain.layout, 5433),
  'layout_environment_text_scale_invalid': ProblemCode(
    ProblemDomain.layout,
    5434,
  ),
  'layout_environment_width_invalid': ProblemCode(ProblemDomain.layout, 5435),
  'layout_focus_target_invalid': ProblemCode(ProblemDomain.layout, 5436),
  'layout_host_catalog_mismatch': ProblemCode(ProblemDomain.layout, 5437),
  'layout_host_destination_unregistered': ProblemCode(
    ProblemDomain.layout,
    5438,
  ),
  'layout_manager_disposed': ProblemCode(ProblemDomain.layout, 5439),
  'layout_manager_listener_reentrancy': ProblemCode(ProblemDomain.layout, 5440),
  'layout_manager_not_initialized': ProblemCode(ProblemDomain.layout, 5441),
  'layout_manager_preferred_default_missing': ProblemCode(
    ProblemDomain.layout,
    5442,
  ),
  'layout_palette_scope_missing': ProblemCode(ProblemDomain.layout, 5443),
  'layout_profile_copy_invalid': ProblemCode(ProblemDomain.layout, 5444),
  'layout_profile_revision_invalid': ProblemCode(ProblemDomain.layout, 5445),
  'layout_profile_style_identity_invalid': ProblemCode(
    ProblemDomain.layout,
    5446,
  ),
  'layout_registry_profile_duplicate': ProblemCode(ProblemDomain.layout, 5447),
  'layout_registry_profile_mismatch': ProblemCode(ProblemDomain.layout, 5448),
  'layout_registry_profile_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5449,
  ),
  'layout_registry_profile_unregistered': ProblemCode(
    ProblemDomain.layout,
    5450,
  ),
  'layout_registry_state_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5451,
  ),
  'layout_registry_variant_duplicate': ProblemCode(ProblemDomain.layout, 5452),
  'layout_registry_variant_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5453,
  ),
  'layout_registry_variant_unregistered': ProblemCode(
    ProblemDomain.layout,
    5454,
  ),
  'layout_scope_missing': ProblemCode(ProblemDomain.layout, 5455),
  'layout_selection_candidate_invalid': ProblemCode(ProblemDomain.layout, 5456),
  'layout_selection_epoch_invalid': ProblemCode(ProblemDomain.layout, 5457),
  'layout_selection_error_state_invalid': ProblemCode(
    ProblemDomain.layout,
    5458,
  ),
  'layout_selection_viewport_invalid': ProblemCode(ProblemDomain.layout, 5459),
  'layout_selector_catalog_mismatch': ProblemCode(ProblemDomain.layout, 5460),
  'layout_settings_presentation_missing': ProblemCode(
    ProblemDomain.layout,
    5461,
  ),
  'layout_state_destination_invalid': ProblemCode(ProblemDomain.layout, 5462),
  'layout_state_namespace_duplicate': ProblemCode(ProblemDomain.layout, 5463),
  'layout_state_namespace_unregistered': ProblemCode(
    ProblemDomain.layout,
    5464,
  ),
  'layout_state_pane_extent_invalid': ProblemCode(ProblemDomain.layout, 5465),
  'layout_state_profile_unknown': ProblemCode(ProblemDomain.layout, 5466),
  'layout_state_scroll_invalid': ProblemCode(ProblemDomain.layout, 5467),
  'layout_state_surface_id_invalid': ProblemCode(ProblemDomain.layout, 5468),
  'layout_state_tab_invalid': ProblemCode(ProblemDomain.layout, 5469),
  'layout_state_value_kind_mismatch': ProblemCode(ProblemDomain.layout, 5470),
  'layout_surface_asset_namespace_invalid': ProblemCode(
    ProblemDomain.layout,
    5471,
  ),
  'layout_surface_destinations_missing': ProblemCode(
    ProblemDomain.layout,
    5472,
  ),
  'layout_surface_state_namespace_invalid': ProblemCode(
    ProblemDomain.layout,
    5473,
  ),
  'layout_surface_state_namespace_missing': ProblemCode(
    ProblemDomain.layout,
    5474,
  ),
  'layout_surface_style_identity_mismatch': ProblemCode(
    ProblemDomain.layout,
    5475,
  ),
  'layout_surface_viewport_key_mismatch': ProblemCode(
    ProblemDomain.layout,
    5476,
  ),
  'layout_surface_viewport_product_invalid': ProblemCode(
    ProblemDomain.layout,
    5477,
  ),
  'layout_variant_destinations_missing': ProblemCode(
    ProblemDomain.layout,
    5478,
  ),
  'layout_visual_tokens_invalid': ProblemCode(ProblemDomain.layout, 5479),
  'layout_visual_tokens_missing': ProblemCode(ProblemDomain.layout, 5480),
  'messaging_desktop_destination_mismatch': ProblemCode(
    ProblemDomain.layout,
    5481,
  ),
  'messaging_mobile_agents_destination_mismatch': ProblemCode(
    ProblemDomain.layout,
    5482,
  ),
  'messaging_mobile_text_scale_invalid': ProblemCode(
    ProblemDomain.layout,
    5483,
  ),
  'presentation_appearance_id_missing': ProblemCode(ProblemDomain.layout, 5484),
  'presentation_document_invalid': ProblemCode(ProblemDomain.layout, 5485),
  'presentation_locale_missing': ProblemCode(ProblemDomain.layout, 5486),
  'presentation_schema_unsupported': ProblemCode(ProblemDomain.layout, 5487),
  'semantic_destination_alias_cycle': ProblemCode(ProblemDomain.layout, 5488),
  'semantic_destination_alias_missing': ProblemCode(ProblemDomain.layout, 5489),
  'semantic_destination_duplicate': ProblemCode(ProblemDomain.layout, 5490),
  'semantic_destination_label_key_invalid': ProblemCode(
    ProblemDomain.layout,
    5491,
  ),
  'semantic_destination_product_incomplete': ProblemCode(
    ProblemDomain.layout,
    5492,
  ),
  'semantic_destination_self_alias': ProblemCode(ProblemDomain.layout, 5493),
  'semantic_destination_surface_empty': ProblemCode(ProblemDomain.layout, 5494),
  'semantic_destination_surface_missing': ProblemCode(
    ProblemDomain.layout,
    5495,
  ),
  // LU-RL Release-acceptance UI harness
  'release_ui_acceptance_target_not_enabled': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5500,
  ),
  'release_ui_composer_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5501,
  ),
  'release_ui_environment_invalid': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5502,
  ),
  'release_ui_first_completion_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5503,
  ),
  'release_ui_first_readback_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5504,
  ),
  'release_ui_first_stream_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5505,
  ),
  'release_ui_initialize_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5506,
  ),
  'release_ui_receipt_path_invalid': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5507,
  ),
  'release_ui_receipt_path_missing': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5508,
  ),
  'release_ui_second_completion_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5509,
  ),
  'release_ui_second_stream_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5510,
  ),
  'release_ui_target_scan_timeout': ProblemCode(
    ProblemDomain.releaseAcceptance,
    5511,
  ),
};
