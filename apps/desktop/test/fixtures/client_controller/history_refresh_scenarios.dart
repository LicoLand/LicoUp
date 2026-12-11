import 'package:licoup/src/application/features/agents/conversation/conversation_session_state_controller.dart'
    show conversationSessionReadbackPendingSelectionId;

import 'support/client_controller_scenario_dependencies.dart';
import 'support/client_controller_scenario_json.dart';
import 'support/fake_agent_service.dart';

part 'history_refresh_attention_scenarios.dart';

void registerClientHistoryRefreshScenarios() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loadConversationSessions streams and keeps latest history first',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'native-codex-old',
            agentId: 'codex',
            text: 'Older native Codex history',
            updatedAt: '2026-06-12T00:00:01Z',
          ),
          conversationSessionJson(
            id: 'native-codex-new',
            agentId: 'codex',
            text: 'Newer native Codex history',
            updatedAt: '2026-06-13T00:00:01Z',
          ),
        ];
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');

      expect(service.conversationStreamCalls, 1);
      expect(service.conversationListCalls, 0);
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        ['native-codex-new', 'native-codex-old'],
      );
      expect(controller.selectedConversationSession?.id, 'native-codex-new');
    },
  );

  test(
    'loadConversationSessions deduplicates same native session with different ids',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'codex-projection-old',
            nativeSessionId: 'codex-native-1',
            agentId: 'codex',
            text: 'Older title',
            updatedAt: '2026-06-12T00:00:01Z',
          ),
          conversationSessionJson(
            id: 'codex-projection-new',
            nativeSessionId: 'codex-native-1',
            agentId: 'codex',
            text: 'Newer title',
            updatedAt: '2026-06-13T00:00:01Z',
          ),
        ];
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');

      expect(controller.selectedConversationSessions, hasLength(1));
      expect(
        controller.selectedConversationSessions.single.id,
        'codex-projection-new',
      );
      expect(
        controller.selectedConversationSessions.single.title,
        'Newer title',
      );
    },
  );

  test(
    'provider readback rebinds stale opencode projection ids without losing selection',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['opencode'] = [
          conversationSessionJson(
            id: 'opencode-projection-v1',
            nativeSessionId: 'session-uuid-1',
            agentId: 'opencode',
            text: 'OpenCode first turn',
            updatedAt: '2026-07-10T00:00:01Z',
          ),
        ];
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      controller.selectedConversationAgentId = 'opencode';
      await controller.loadConversationSessions('opencode');
      controller.selectConversationSession('opencode-projection-v1');

      expect(
        controller.selectedConversationSession?.id,
        'opencode-projection-v1',
      );
      expect(controller.preparingNewConversation, isFalse);

      service.conversationSessions['opencode'] = [
        conversationSessionJson(
          id: 'opencode-projection-v2',
          nativeSessionId: 'session-uuid-1',
          agentId: 'opencode',
          text: 'OpenCode first turn updated',
          updatedAt: '2026-07-10T00:00:02Z',
        ),
      ];

      await controller.refreshConversationSessions('opencode');

      expect(
        controller.selectedConversationSession?.id,
        'opencode-projection-v2',
      );
      expect(
        controller.selectedConversationSession?.messages.first.text,
        'OpenCode first turn updated',
      );
      expect(controller.preparingNewConversation, isFalse);
    },
  );

  test(
    'loadConversationSessions grows pages by 10 on every reach to the end',
    () async {
      final pagedSessions = List.generate(220, (index) {
        final updatedAt = DateTime.utc(
          2026,
          6,
          12,
        ).add(Duration(minutes: 120 - index)).toIso8601String();
        return conversationSessionJson(
          id: 'native-codex-${index.toString().padLeft(3, '0')}',
          agentId: 'codex',
          text: 'Paged native Codex history $index',
          updatedAt: updatedAt,
        );
      });
      final service = FakeAgentService()
        ..conversationSessions['codex'] = pagedSessions;
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');

      expect(service.conversationStreamCalls, 1);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '11',
      ]);
      expect(controller.selectedConversationSessions, hasLength(10));
      expect(
        controller.selectedConversationSessions.first.id,
        'native-codex-000',
      );
      expect(
        controller.selectedConversationSessions.last.id,
        'native-codex-009',
      );
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 2);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '11',
        '--offset',
        '10',
      ]);
      expect(controller.selectedConversationSessions, hasLength(20));
      expect(
        controller.selectedConversationSessions.last.id,
        'native-codex-019',
      );
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 3);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '21',
        '--offset',
        '20',
      ]);
      expect(controller.selectedConversationSessions, hasLength(40));
      expect(
        controller.selectedConversationSessions.last.id,
        'native-codex-039',
      );
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 4);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '31',
        '--offset',
        '40',
      ]);
      expect(controller.selectedConversationSessions, hasLength(70));
      expect(
        controller.selectedConversationSessions.last.id,
        'native-codex-069',
      );
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 5);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '41',
        '--offset',
        '70',
      ]);
      expect(controller.selectedConversationSessions, hasLength(110));
      expect(
        controller.selectedConversationSessions.last.id,
        'native-codex-109',
      );
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 6);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '51',
        '--offset',
        '110',
      ]);
      expect(controller.selectedConversationSessions, hasLength(160));
      expect(controller.selectedConversationSessionsHasMore, isTrue);

      await controller.loadMoreConversationSessions('codex');

      expect(service.conversationStreamCalls, 7);
      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '61',
        '--offset',
        '160',
      ]);
      expect(controller.selectedConversationSessions, hasLength(220));
      expect(controller.selectedConversationSessionsHasMore, isFalse);
    },
  );

  test('streamed catalog publishes cumulative 3 and 10 milestones', () async {
    final service = FakeAgentService()
      ..conversationSessions['codex'] = List.generate(
        50,
        (index) => conversationSessionJson(
          id: 'native-codex-$index',
          agentId: 'codex',
          text: 'Native Codex history $index',
          updatedAt: DateTime.utc(
            2026,
            7,
            10,
          ).add(Duration(seconds: index)).toIso8601String(),
        ),
      );
    final controller = ClientController(agentService: service);
    addTearDown(controller.dispose);
    controller.selectedConversationAgentId = 'codex';
    var structureNotifications = 0;
    final publishedLengths = <int>[];
    controller.conversationStructureChanges.listen((_) {
      structureNotifications += 1;
      publishedLengths.add(controller.selectedConversationSessions.length);
    });

    await controller.loadConversationSessions('codex');

    expect(controller.selectedConversationSessions, hasLength(10));
    expect(publishedLengths, [0, 3, 10, 10]);
    expect(structureNotifications, 4);
  });

  test(
    'head refresh preserves every loaded paging row before the next offset',
    () async {
      final sessions = List.generate(
        120,
        (index) => conversationSessionJson(
          id: 'native-codex-$index',
          agentId: 'codex',
          text: 'Native Codex history $index',
          updatedAt: DateTime.utc(
            2026,
            7,
            10,
          ).subtract(Duration(seconds: index)).toIso8601String(),
        ),
      );
      final service = FakeAgentService()
        ..conversationSessions['codex'] = sessions;
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);
      controller.selectedConversationAgentId = 'codex';

      await controller.loadConversationSessions('codex');
      await controller.loadMoreConversationSessions('codex');
      expect(controller.selectedConversationSessions, hasLength(20));

      service.conversationSessions['codex'] = [
        conversationSessionJson(
          id: 'native-codex-new',
          agentId: 'codex',
          text: 'New native Codex history',
          updatedAt: '2026-07-11T00:00:00Z',
        ),
        ...sessions,
      ];
      await controller.refreshConversationSessions('codex');

      expect(controller.selectedConversationSessions, hasLength(21));
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        containsAll([
          'native-codex-new',
          for (var index = 0; index < 20; index += 1) 'native-codex-$index',
        ]),
      );

      await controller.loadMoreConversationSessions('codex');

      expect(service.cliCalls.last, [
        'conversations',
        'stream',
        '--agent',
        'codex',
        '--limit',
        '21',
        '--offset',
        '21',
      ]);
      expect(controller.selectedConversationSessions, hasLength(41));
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        containsAll([
          'native-codex-new',
          for (var index = 0; index < 40; index += 1) 'native-codex-$index',
        ]),
      );
    },
  );

  test(
    'background refresh inserts newer history without stealing selection',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'native-codex-old',
            agentId: 'codex',
            text: 'Older native Codex history',
            updatedAt: '2026-06-12T00:00:01Z',
          ),
        ];
      final controller = ClientController(agentService: service);
      addTearDown(controller.dispose);

      controller.selectedConversationAgentId = 'codex';
      await controller.loadConversationSessions('codex');

      expect(controller.isLoadingConversations, isFalse);
      expect(service.conversationStreamCalls, 1);
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        ['native-codex-old'],
      );

      service.conversationSessions['codex'] = [
        conversationSessionJson(
          id: 'native-codex-new',
          agentId: 'codex',
          text: 'Newer native Codex history',
          updatedAt: '2026-06-14T00:00:01Z',
        ),
        conversationSessionJson(
          id: 'native-codex-old',
          agentId: 'codex',
          text: 'Older native Codex history',
          updatedAt: '2026-06-12T00:00:01Z',
        ),
      ];
      controller.currentSection = ClientSection.agents;
      var structureNotifications = 0;
      var activeNotifications = 0;
      controller.conversationStructureChanges.listen(
        (_) => structureNotifications += 1,
      );
      controller.activeConversationChanges.listen(
        (_) => activeNotifications += 1,
      );

      await controller.refreshConversationSessions('codex');

      expect(controller.isLoadingConversations, isFalse);
      expect(service.conversationStreamCalls, 2);
      expect(
        controller.selectedConversationSessions.map((session) => session.id),
        ['native-codex-new', 'native-codex-old'],
      );
      expect(controller.selectedConversationSession?.id, 'native-codex-old');
      expect(structureNotifications, 1);
      expect(activeNotifications, 0);
    },
  );

  test(
    'Codex runtime facts keep refreshing without a selected direct agent',
    () async {
      final service = FakeAgentService()
        ..conversationSessions['codex'] = [
          conversationSessionJson(
            id: 'native-codex-active',
            agentId: 'codex',
            text: 'External Codex task',
          ),
        ];
      final controller = ClientController(
        agentService: service,
        conversationRefreshPolicy: const ConversationRefreshPolicy(
          activeInterval: Duration(seconds: 1),
          warmInterval: Duration(seconds: 1),
          backgroundInterval: Duration(seconds: 1),
          activeCatalogInterval: Duration(milliseconds: 8),
          warmCatalogInterval: Duration(milliseconds: 20),
          backgroundCatalogInterval: Duration(milliseconds: 40),
        ),
      );
      addTearDown(controller.dispose);
      controller.scannedTargets = [
        TargetCandidate(
          target: 'codex',
          label: 'Codex',
          kind: 'cli',
          status: 'detected',
          configured: true,
          confidence: 1,
          adapterStatus: 'implemented',
        ),
      ];
      await controller.lifecycleController.initialize(
        sequentialSteps: const [],
      );
      controller.currentSection = ClientSection.agents;

      await controller.refreshConversationSessions('codex');
      expect(controller.selectedConversationAgentId, isEmpty);
      expect(
        controller.conversationSessionsByAgent['codex']?.single.running,
        isFalse,
      );

      service.conversationSessions['codex'] = [
        conversationSessionJson(
          id: 'native-codex-active',
          agentId: 'codex',
          text: 'External Codex task',
          running: true,
        ),
      ];
      var structureNotifications = 0;
      controller.conversationStructureChanges.listen(
        (_) => structureNotifications += 1,
      );
      controller.conversationAttentionContextChanged(immediateActive: true);
      await _waitForHistoryRefresh(
        () =>
            controller.conversationSessionsByAgent['codex']?.single.running ==
            true,
      );

      expect(controller.selectedConversationAgentId, isEmpty);
      expect(
        controller.conversationSessionsByAgent['codex']?.single.running,
        isTrue,
      );
      expect(structureNotifications, 1);
    },
  );

  _registerHistoryAttentionScenarios();
}

Future<void> _waitForHistoryRefresh(bool Function() predicate) async {
  final deadline = DateTime.now().add(const Duration(seconds: 2));
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('history refresh did not settle');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}
