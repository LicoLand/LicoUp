enum ConversationProtocolMethod {
  cliExecute("cli.execute"),
  rpcPing("rpc.ping"),
  systemPing("system.ping"),
  rpcCancel("rpc.cancel"),
  cancelRequest(r"$/cancelRequest"),
  shutdown("shutdown"),
  catalogStatus("catalog.status"),
  catalogInvalidate("catalog.invalidate"),
  catalogRefresh("catalog.refresh"),
  catalogReceipt("catalog.receipt"),
  catalogPurge("catalog.purge"),
  catalogReconnect("catalog.reconnect"),
  catalogList("catalog.list"),
  catalogObserve("catalog.observe"),
  stateGet("state.get"),
  stateSet("state.set"),
  agentConversationOpen("agent.conversation.open"),
  agentConversationHistory("agent.conversation.history"),
  agentConversationCleanup("agent.conversation.cleanup"),
  agentConversationCapabilities("agent.conversation.capabilities"),
  agentConversationCancel("agent.conversation.cancel"),
  agentConversationStop("agent.conversation.stop"),
  agentConversationForcePreview("agent.conversation.force.preview"),
  agentConversationForceConfirm("agent.conversation.force.confirm"),
  agentConversationSteer("agent.conversation.steer"),
  agentConversationActive("agent.conversation.active"),
  agentConversationDispatch("agent.conversation.dispatch"),
  agentConversationSend("agent.conversation.send"),
  agentConversationAttach("agent.conversation.attach"),
  agentConversationExecution("agent.conversation.execution"),
  agentConversationExecutionDetach("agent.conversation.execution.detach"),
  agentConversationStream("agent.conversation.stream"),
  clientConversationExecute("client.conversation.execute"),
  strategyExecute("strategy.execute"),
  targetsScan("targets.scan"),
  targetsAdd("targets.add"),
  gatewayCredentialsCreate("gateway.credentials.create"),
  gatewayCredentialsUpdate("gateway.credentials.update"),
  dataHomeRelocate("data.home.relocate"),
  dataHomeStatus("data.home.status"),
  dataHomeRecover("data.home.recover"),
  dataHomeCleanup("data.home.cleanup"),
  selectionMatrix("selection.matrix"),
  selectionPolicyGet("selection.policy.get"),
  selectionPolicyAdopt("selection.policy.adopt"),
  selectionPolicySupersede("selection.policy.supersede"),
  selectionPolicyRevoke("selection.policy.revoke");

  const ConversationProtocolMethod(this.wireName);

  final String wireName;

  static ConversationProtocolMethod? fromWire(String value) {
    for (final candidate in ConversationProtocolMethod.values) {
      if (candidate.wireName == value) {
        return candidate;
      }
    }
    return null;
  }
}

final class ConversationProtocolParamAlias {
  const ConversationProtocolParamAlias({
    required this.argvIndex,
    required this.param,
  });

  final int argvIndex;
  final String param;
}

final class ConversationProtocolCliRoute {
  const ConversationProtocolCliRoute({
    required this.method,
    required this.argv,
    required this.positionals,
    required this.flags,
    required this.paramAliases,
  });

  final ConversationProtocolMethod method;
  final List<String> argv;
  final int positionals;
  final List<String> flags;
  final List<ConversationProtocolParamAlias> paramAliases;
}

const List<ConversationProtocolCliRoute> conversationProtocolCliRoutes =
    <ConversationProtocolCliRoute>[
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationOpen,
        argv: ['agent', 'conversation', 'open'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationHistory,
        argv: ['agent', 'conversation', 'history'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationCleanup,
        argv: ['agent', 'conversation', 'cleanup'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationCapabilities,
        argv: ['agent', 'conversation', 'capabilities'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationCancel,
        argv: ['agent', 'conversation', 'cancel'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationSteer,
        argv: ['agent', 'conversation', 'steer'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationActive,
        argv: ['agent', 'conversation', 'active'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationSend,
        argv: ['agent', 'conversation', 'send'],
        positionals: 0,
        flags: ['--stdin-json', 'true', '--stream-events', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.agentConversationAttach,
        argv: ['agent', 'conversation', 'attach'],
        positionals: 0,
        flags: ['--stdin-json', 'true', '--stream-events', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.clientConversationExecute,
        argv: ['conversation', 'execute'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.strategyExecute,
        argv: ['strategy', 'execute'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.targetsScan,
        argv: ['targets', 'scan', '--include-accessible-environments', 'true'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.targetsAdd,
        argv: ['targets', 'add', '--target'],
        positionals: 1,
        flags: ['--stdin-json', 'true'],
        paramAliases: [
          ConversationProtocolParamAlias(argvIndex: 3, param: 'target'),
        ],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.gatewayCredentialsCreate,
        argv: ['llm-gateway', 'credentials', 'create'],
        positionals: 0,
        flags: ['--stdin-json', 'true'],
        paramAliases: [],
      ),
      ConversationProtocolCliRoute(
        method: ConversationProtocolMethod.gatewayCredentialsUpdate,
        argv: ['llm-gateway', 'credentials', 'update'],
        positionals: 1,
        flags: ['--stdin-json', 'true'],
        paramAliases: [
          ConversationProtocolParamAlias(argvIndex: 3, param: 'credentialId'),
        ],
      ),
    ];

final class ConversationProtocolCliRouteMatcher {
  const ConversationProtocolCliRouteMatcher._();

  /// A route matches when the argument list starts with the route argv
  /// prefix, the middle tokens (between the prefix and any trailing flags)
  /// are exactly the declared number of non-empty positionals, and the
  /// trailing flags match positionally. Trailing flags may be omitted:
  /// callers that ship only the command prefix still resolve to the same
  /// registered method.
  static bool _matches(
    List<String> args,
    List<String> argv,
    int positionals,
    List<String> flags,
  ) {
    if (args.length < argv.length) return false;
    for (var index = 0; index < argv.length; index += 1) {
      if (args[index] != argv[index]) return false;
    }
    for (var takeFlags = flags.length; takeFlags >= 0; takeFlags -= 1) {
      final fixed = argv.length + positionals + takeFlags;
      if (args.length != fixed) continue;
      if (takeFlags > 0) {
        final flagOffset = args.length - takeFlags;
        var flagsMatch = true;
        for (var index = 0; index < takeFlags; index += 1) {
          if (args[flagOffset + index] != flags[index]) {
            flagsMatch = false;
            break;
          }
        }
        if (!flagsMatch) continue;
      }
      var middleOk = true;
      final middleStart = argv.length;
      final middleEnd = args.length - takeFlags;
      for (var index = middleStart; index < middleEnd; index += 1) {
        if (args[index].isEmpty) {
          middleOk = false;
          break;
        }
      }
      if (middleOk) return true;
    }
    return false;
  }

  static ConversationProtocolCliRoute? match(List<String> args) {
    for (final route in conversationProtocolCliRoutes) {
      if (_matches(args, route.argv, route.positionals, route.flags)) {
        return route;
      }
    }
    return null;
  }
}

ConversationProtocolCliRoute? conversationProtocolCliRoute(List<String> args) =>
    ConversationProtocolCliRouteMatcher.match(args);

sealed class ConversationDelta {
  const ConversationDelta();
}

final class ConversationDeltaEvent extends ConversationDelta {
  const ConversationDeltaEvent(this.event);

  final Map<String, dynamic> event;
}
