import 'dart:convert';

import 'package:licoup/src/application/features/agent_hub/agent_hub_catalog_controller.dart';
import 'package:licoup/src/application/features/agent_hub/agent_hub_engine.dart';
import 'package:licoup/src/contracts/agent_hub.dart';

/// Owns the native Agent Hub engine and its application catalog projection.
/// Feature panels receive the controller and never create their own engine.
final class ClientAgentHubComponentAssembly {
  ClientAgentHubComponentAssembly({required AgentHubNativeInvoke invoke}) {
    engine = NativeAgentHubEngine(
      invoke: invoke,
      readCachedCatalog: () async {
        final raw = await invoke(const ['state', 'get', 'agent-hub-catalog']);
        final document = raw['document'];
        if (document is! Map) return null;
        return Map<String, dynamic>.from(document)
          ..remove('schemaVersion')
          ..remove('collection');
      },
      writeCachedCatalog: (raw) async {
        await invoke(['state', 'set', 'agent-hub-catalog', jsonEncode(raw)]);
      },
    );
    controller = AgentHubCatalogController(engine: engine);
  }

  late final AgentHubEnginePort engine;
  late final AgentHubCatalogController controller;

  void dispose() => controller.dispose();
}
