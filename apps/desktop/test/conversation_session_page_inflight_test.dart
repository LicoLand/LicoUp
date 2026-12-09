import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/application/controller/client_controller.dart';
import 'package:licoup/src/application/features/agents/contracts/agent_conversation_gateway.dart';
import 'package:licoup/src/contracts/agent_conversation_models.dart';
import 'package:licoup/src/contracts/agent_dispatch_lane.dart';

final class _StreamingGateway implements AgentConversationGateway {
  int streamCalls = 0;

  @override
  Stream<AgentConversationSession> streamSessions({
    required String agentId,
    String sessionId = '',
    int? limit,
    int offset = 0,
    String messageBefore = '',
    int? messageLimit,
    AgentDispatchBind bind = const AgentDispatchBind(),
  }) async* {
    streamCalls += 1;
    for (var index = 0; index < 4; index += 1) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      yield AgentConversationSession(
        id: 'session-$index',
        agentId: agentId,
        title: 'Session $index',
        createdAt: '2026-06-15T00:00:0${index}Z',
        updatedAt: '2026-06-15T00:00:0${index}Z',
        nativeSessionId: 'native-$index',
        messages: const [],
      );
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('unexpected gateway call: ${invocation.memberName}');
}

final class _SessionControllerClient extends ClientController {
  _SessionControllerClient(this._gateway);

  final AgentConversationGateway _gateway;

  @override
  AgentConversationGateway get conversationGateway => _gateway;
}

void main() {
  test(
    'concurrent identical session page reads share one native stream',
    () async {
      final gateway = _StreamingGateway();
      final controller = _SessionControllerClient(gateway);
      addTearDown(controller.dispose);
      final progressCounts = List<int>.filled(4, 0);

      final pages = await Future.wait([
        for (var caller = 0; caller < 4; caller += 1)
          controller.readConversationSessionPage(
            'antigravity',
            offset: 0,
            pageSize: 50,
            onProgress: (_) {
              progressCounts[caller] += 1;
            },
          ),
      ]);

      expect(gateway.streamCalls, 1);
      for (final page in pages) {
        expect(page.sessions.map((session) => session.id), [
          'session-3',
          'session-2',
          'session-1',
          'session-0',
        ]);
        expect(page.hasMore, isFalse);
      }
      // The progressive milestone at three sessions fires exactly once per
      // caller, fanned out from the single shared stream.
      expect(progressCounts, everyElement(1));
    },
  );
}
