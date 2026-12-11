part of 'history_refresh_scenarios.dart';

void _registerHistoryAttentionScenarios() {
  test('conversation refresh priority follows view attention', () {
    final controller = ClientController(agentService: FakeAgentService());
    addTearDown(controller.dispose);
    controller.currentSection = ClientSection.agents;

    expect(
      controller.conversationRefreshPriority,
      ConversationRefreshPriority.active,
    );

    controller.updateConversationAttention(viewFocused: false);
    expect(
      controller.conversationRefreshPriority,
      ConversationRefreshPriority.warm,
    );

    controller.currentSection = ClientSection.settings;
    controller.updateConversationAttention(viewFocused: true);
    expect(
      controller.conversationRefreshPriority,
      ConversationRefreshPriority.background,
    );

    controller.updateConversationAttention(
      lifecycleState: ConversationLifecyclePhase.hidden,
    );
    expect(
      controller.conversationRefreshPriority,
      ConversationRefreshPriority.suspended,
    );
  });

  test(
    'focused scheduler uses exact-session refresh and hidden state suspends it',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'native-codex-active',
            agentId: 'codex',
            text: 'Focused native history',
          ),
        ];
      final controller = ClientController(
        agentService: service,
        conversationRefreshPolicy: const ConversationRefreshPolicy(
          activeInterval: Duration(milliseconds: 8),
          warmInterval: Duration(milliseconds: 40),
          backgroundInterval: Duration(milliseconds: 80),
          activeCatalogInterval: Duration(seconds: 1),
          warmCatalogInterval: Duration(seconds: 1),
          backgroundCatalogInterval: Duration(seconds: 1),
        ),
      );
      addTearDown(controller.dispose);
      await controller.lifecycleController.initialize(
        sequentialSteps: const [],
      );
      controller.currentSection = ClientSection.agents;
      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');
      service.conversationStreamCalls = 0;
      service.cliCalls = const [];
      service.conversationStdinRequests = const [];
      var activeNotifications = 0;
      var structureNotifications = 0;
      var globalNotifications = 0;
      controller.activeConversationChanges.listen(
        (_) => activeNotifications += 1,
      );
      controller.conversationStructureChanges.listen(
        (_) => structureNotifications += 1,
      );

      await _waitForHistoryRefresh(() => service.conversationStreamCalls >= 1);

      expect(service.conversationStreamCalls, greaterThanOrEqualTo(1));
      expect(
        service.conversationStdinRequests.any(
          (request) =>
              request['sessionId'] == 'native-codex-active' &&
              request['limit'] == 1 &&
              request['messageLimit'] == 20,
        ),
        isTrue,
      );
      expect(activeNotifications, 0);
      expect(structureNotifications, 0);
      expect(globalNotifications, 0);

      service.conversationSessions['codex'] = [
        conversationSessionJson(
          id: 'native-codex-active',
          agentId: 'codex',
          text: 'Updated focused native history',
          updatedAt: '2026-07-10T00:00:03Z',
        ),
      ];
      await _waitForHistoryRefresh(() => activeNotifications == 1);

      expect(activeNotifications, 1);
      expect(structureNotifications, 0);
      expect(globalNotifications, 0);
      expect(
        controller.selectedConversationSession?.messages.first.text,
        'Updated focused native history',
      );

      controller.updateConversationAttention(
        lifecycleState: ConversationLifecyclePhase.hidden,
      );
      await Future<void>.delayed(const Duration(milliseconds: 15));
      final callsWhileHidden = service.conversationStreamCalls;
      await Future<void>.delayed(const Duration(milliseconds: 35));
      expect(service.conversationStreamCalls, callsWhileHidden);

      controller.updateConversationAttention(
        lifecycleState: ConversationLifecyclePhase.resumed,
        viewFocused: true,
      );
      await _waitForHistoryRefresh(
        () => service.conversationStreamCalls > callsWhileHidden,
      );
      expect(service.conversationStreamCalls, greaterThan(callsWhileHidden));
    },
  );

  test(
    'open native-history session live-echoes appended turns without forking identities',
    () async {
      const uuidA = '7bb7b109-f089-4529-a6c9-2c019a71c106';
      const uuidB = '2f7230ca-e675-4846-a922-1104cf0a1854';
      final service = FakeAgentService()
        ..conversationSessions['antigravity'] = [
          conversationSessionJson(
            id: 'ag-transcript',
            nativeSessionId: uuidA,
            agentId: 'antigravity',
            text: 'IDE conversation turn one',
            updatedAt: '2026-07-31T08:18:32Z',
          ),
          conversationSessionJson(
            id: 'ag-cli',
            nativeSessionId: uuidB,
            agentId: 'antigravity',
            text: 'CLI conversation turn one',
            updatedAt: '2026-07-31T08:04:37Z',
          ),
        ];
      final controller = ClientController(
        agentService: service,
        conversationRefreshPolicy: const ConversationRefreshPolicy(
          activeInterval: Duration(milliseconds: 8),
          warmInterval: Duration(milliseconds: 40),
          backgroundInterval: Duration(milliseconds: 60),
          activeCatalogInterval: Duration(milliseconds: 60),
          warmCatalogInterval: Duration(milliseconds: 60),
          backgroundCatalogInterval: Duration(milliseconds: 60),
        ),
      );
      addTearDown(controller.dispose);
      await controller.lifecycleController.initialize(
        sequentialSteps: const [],
      );
      controller.currentSection = ClientSection.agents;
      controller.selectedConversationAgentId = 'antigravity';
      await controller.loadConversationSessions('antigravity');

      // Distinct native identities keep both conversations visible.
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        ['ag-transcript', 'ag-cli'],
      );
      controller.selectConversationSession('ag-transcript');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // The native store gains a turn: the open transcript appends in place,
      // and a duplicate projection of the same conversation appears.
      service.conversationSessions['antigravity'] = [
        conversationSessionJson(
          id: 'ag-transcript',
          nativeSessionId: uuidA,
          agentId: 'antigravity',
          text: 'IDE conversation turn two',
          updatedAt: '2026-07-31T08:24:32Z',
        ),
        conversationSessionJson(
          id: 'ag-transcript-full',
          nativeSessionId: uuidA,
          agentId: 'antigravity',
          text: 'IDE conversation turn two',
          updatedAt: '2026-07-31T08:24:32Z',
        ),
        conversationSessionJson(
          id: 'ag-cli',
          nativeSessionId: uuidB,
          agentId: 'antigravity',
          text: 'CLI conversation turn one',
          updatedAt: '2026-07-31T08:04:37Z',
        ),
      ];
      Future<void> until(bool Function() condition) async {
        for (var attempt = 0; attempt < 100; attempt += 1) {
          if (condition()) {
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(condition(), isTrue);
      }

      // The open conversation live-echoes the appended turn.
      await until(
        () =>
            controller.selectedConversationSession?.messages
                .map((message) => message.text)
                .join(' ')
                .contains('IDE conversation turn two') ??
            false,
      );
      // The duplicate projection of the same native conversation collapses
      // instead of forking the list; the other conversation stays distinct.
      await until(
        () =>
            controller.selectedConversationSessions
                .where((session) => session.nativeSessionId == uuidA)
                .length ==
            1,
      );
      expect(
        controller.selectedConversationSessions.where(
          (session) => session.nativeSessionId == uuidB,
        ),
        hasLength(1),
      );

      // Leaving the agents destination drops the live echo to the bounded
      // background cadence instead of the focused one.
      controller.currentSection = ClientSection.settings;
      expect(
        controller.conversationRefreshPriority,
        ConversationRefreshPriority.background,
      );
      controller.updateConversationAttention(
        lifecycleState: ConversationLifecyclePhase.hidden,
      );
      expect(
        controller.conversationRefreshPriority,
        ConversationRefreshPriority.suspended,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final callsBeforeSuspend = service.conversationStreamCalls;
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(service.conversationStreamCalls, callsBeforeSuspend);
    },
  );

  test(
    'new foreground agent load is not blocked by an older agent request',
    () async {
      final codexGate = Completer<void>();
      final service = FakeAgentService()
        ..conversationStreamGates['codex'] = codexGate
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'codex-session',
            agentId: 'codex',
            text: 'Codex history',
          ),
        ]
        ..conversationSessions['opencode'] = [
          conversationSessionJson(
            id: 'opencode-session',
            agentId: 'opencode',
            text: 'OpenCode history',
          ),
        ];
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      final codexLoad = controller.selectConversationAgent('codex');
      await Future<void>.delayed(Duration.zero);
      await controller.selectConversationAgent('opencode');

      expect(controller.selectedConversationAgentId, 'opencode');
      expect(controller.selectedConversationSession, isNull);
      expect(controller.isLoadingConversations, isFalse);

      codexGate.complete();
      await codexLoad;

      expect(controller.selectedConversationAgentId, 'opencode');
      expect(controller.selectedConversationSession, isNull);
      expect(controller.conversationSessionsByAgent['codex'], hasLength(1));
    },
  );

  test('an empty session selection never starts an active-lane read', () async {
    // An agent with no selected session must not re-list history on the
    // 2 s active lane: only the catalog lane runs, on its own cadence.
    final service = FakeAgentService();
    final controller = ClientController(
      agentService: service,
      conversationRefreshPolicy: const ConversationRefreshPolicy(
        activeInterval: Duration(milliseconds: 8),
        warmInterval: Duration(milliseconds: 8),
        backgroundInterval: Duration(milliseconds: 8),
        activeCatalogInterval: Duration(milliseconds: 60),
        warmCatalogInterval: Duration(milliseconds: 60),
        backgroundCatalogInterval: Duration(milliseconds: 60),
      ),
    );
    addTearDown(controller.dispose);
    await controller.lifecycleController.initialize(sequentialSteps: const []);
    controller.currentSection = ClientSection.agents;
    controller.selectedConversationAgentId = 'codex';
    service.conversationStreamCalls = 0;
    service.conversationStdinRequests = const [];

    controller.conversationAttentionContextChanged(immediateActive: true);
    // ~200 ms covers ~25 would-be active reads but only ~3 catalog reads.
    await _waitForHistoryRefresh(() => service.conversationStreamCalls >= 2);
    await Future<void>.delayed(const Duration(milliseconds: 140));

    expect(
      controller.selectedConversationSessionId.trim(),
      isEmpty,
      reason: 'the fixture keeps no selection for an agent without history',
    );
    expect(
      service.conversationStdinRequests,
      isEmpty,
      reason: 'no selected session may ever trigger an exact-session read',
    );
    expect(
      service.conversationStreamCalls,
      lessThan(10),
      reason:
          'active-lane catalog fallbacks would add one read every 8 ms; '
          'only the 60 ms catalog lane may run',
    );
  });

  test(
    'an unchanged selected session backs the active lane off exponentially',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'native-codex-quiet',
            agentId: 'codex',
            text: 'Quiet native history',
          ),
        ];
      final controller = ClientController(
        agentService: service,
        conversationRefreshPolicy: const ConversationRefreshPolicy(
          activeInterval: Duration(milliseconds: 8),
          warmInterval: Duration(milliseconds: 8),
          backgroundInterval: Duration(milliseconds: 8),
          activeCatalogInterval: Duration(milliseconds: 40),
          warmCatalogInterval: Duration(milliseconds: 40),
          backgroundCatalogInterval: Duration(milliseconds: 40),
        ),
      );
      addTearDown(controller.dispose);
      await controller.lifecycleController.initialize(
        sequentialSteps: const [],
      );
      controller.currentSection = ClientSection.agents;
      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');
      expect(controller.selectedConversationSessionId.trim(), isNotEmpty);
      service.conversationStreamCalls = 0;
      service.conversationStdinRequests = const [];
      service.cliCalls = const [];

      controller.conversationAttentionContextChanged(immediateActive: true);
      // Reads land at ~8, 24, 56, 96, 136, 176 … (8,16,32 then capped at the
      // 40 ms catalog interval). In 200 ms that is ~6 reads, versus ~25 at
      // the unbounded cadence.
      await _waitForHistoryRefresh(
        () => service.conversationStdinRequests.length >= 3,
      );
      await Future<void>.delayed(const Duration(milliseconds: 170));
      final quietReads = service.conversationStdinRequests.length;
      expect(
        quietReads,
        inInclusiveRange(3, 12),
        reason:
            'exact-session reads must decay toward the catalog cadence '
            '(found $quietReads in the window)',
      );

      // A change resets the lane to the active interval: an updated session
      // must be picked up roughly immediately, not after the capped delay.
      service.conversationSessions['codex'] = [
        conversationSessionJson(
          id: 'native-codex-quiet',
          agentId: 'codex',
          text: 'Quiet native history — new turn arrived',
          updatedAt: '2026-07-10T00:00:03Z',
        ),
      ];
      await _waitForHistoryRefresh(
        () => service.conversationStdinRequests.length > quietReads,
      );
      final readsAfterChange = service.conversationStdinRequests.length;
      await _waitForHistoryRefresh(
        () => service.conversationStdinRequests.length > readsAfterChange,
      );
      // The first post-change read is scheduled at the active interval; a
      // second read arrives within roughly another active interval.
      await _waitForHistoryRefresh(
        () => service.conversationStdinRequests.length > readsAfterChange + 1,
      );
    },
  );

  test(
    'a pending selection backs off and never overlaps the catalog lane',
    () async {
      final service = FakeAgentService();
      final controller = ClientController(
        agentService: service,
        conversationRefreshPolicy: const ConversationRefreshPolicy(
          activeInterval: Duration(milliseconds: 8),
          warmInterval: Duration(milliseconds: 8),
          backgroundInterval: Duration(milliseconds: 8),
          activeCatalogInterval: Duration(milliseconds: 40),
          warmCatalogInterval: Duration(milliseconds: 40),
          backgroundCatalogInterval: Duration(milliseconds: 40),
        ),
      );
      addTearDown(controller.dispose);
      await controller.lifecycleController.initialize(
        sequentialSteps: const [],
      );
      controller.currentSection = ClientSection.agents;
      controller.selectedConversationAgentId = 'codex';
      controller.selectedConversationSessionId =
          conversationSessionReadbackPendingSelectionId;

      // Park a catalog read in flight through the same in-flight
      // registration the background lane uses; the active fallback must
      // not overlap it.
      service.conversationStreamGates['codex'] = Completer<void>();
      unawaited(
        controller.refreshConversationCatalogInternal(
          'codex',
          foreground: false,
        ),
      );
      await _waitForHistoryRefresh(() => service.conversationStreamCalls >= 1);
      controller.conversationAttentionContextChanged(immediateActive: true);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        service.conversationStreamCalls,
        1,
        reason:
            'the in-flight catalog read owns the lane; the active lane may '
            'not overlap another catalog read for the same agent',
      );

      // Once the lane drains, the fallback may read again — but decayed by
      // the same backoff as session reads, not every 8 ms forever.
      service.conversationStreamGates['codex']?.complete();
      await _waitForHistoryRefresh(() => service.conversationStreamCalls >= 2);
      await Future<void>.delayed(const Duration(milliseconds: 170));
      expect(
        service.conversationStreamCalls,
        lessThan(15),
        reason:
            'catalog fallbacks must decay toward the catalog cadence '
            '(found ${service.conversationStreamCalls})',
      );
    },
  );
}
