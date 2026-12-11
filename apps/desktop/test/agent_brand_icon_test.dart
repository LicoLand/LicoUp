import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/contracts/agent_product_identity.dart';
import 'package:licoup/src/contracts/target_candidate.dart';
import 'package:licoup/src/contracts/agent_conversation_models.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_conversation_timeline.dart';
import 'package:licoup/src/frontend/shared/ui/agent_brand_icon.dart';

import 'messaging/support/participant_flow_test_support.dart';

void main() {
  group('canonicalAgentBrandKey', () {
    test('resolves canonical ids and aliases to their brand key', () {
      final expectations = {
        'antigravity': 'antigravity',
        'claude': 'claude-code',
        'claude-code': 'claude-code',
        'chatgpt': 'codex',
        'codex': 'codex',
        'codex-cli': 'codex',
        'copilot': 'copilot',
        'github-copilot': 'copilot',
        'deepseek': 'deepseek-harness',
        'deepseek-harness': 'deepseek-harness',
        'dsh': 'deepseek-harness',
        'hermes': 'hermes',
        'hermes-agent': 'hermes',
        'kilo': 'kilo-code',
        'kilo-code': 'kilo-code',
        'kimi-code': 'kimi-code',
        'lico': 'lico-agent',
        'lico-agent': 'lico-agent',
        'openclaw': 'openclaw',
        'opencode': 'opencode',
        'pi': 'pi',
        'pi-agent': 'pi',
        'pi-coding-agent': 'pi',
        'grok': 'grok',
        'xai-grok': 'grok',
        'command-code': 'command-code',
        'cmdc': 'command-code',
        'code': 'vscode',
        'vscode': 'vscode',
        'devin': 'devin',
        'factory': 'factory',
        'droid': 'factory',
      };
      for (final entry in expectations.entries) {
        expect(
          canonicalAgentBrandKey(entry.key),
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('retired and unknown agents resolve to null', () {
      expect(agentProductDisplayName('cursor'), isNull);
      expect(canonicalAgentBrandKey('cursor'), isNull);
      expect(canonicalAgentBrandKey('kimi'), isNull);
      expect(canonicalAgentBrandKey('kimi-desktop'), isNull);
      expect(canonicalAgentBrandKey('unknown-custom-agent'), isNull);
      expect(canonicalAgentBrandKey(''), isNull);
    });
  });

  group('participant brand icons', () {
    TargetCandidate kimiTarget() => TargetCandidate(
      target: 'kimi-code',
      label: 'Kimi Code',
      kind: 'cli',
      status: 'detected',
      configured: true,
      confidence: 1,
      adapterStatus: 'implemented',
    );

    ConversationMessageTimelineItem participantMessage(
      String participantAgentId,
      String participantLabel,
    ) {
      return ConversationMessageTimelineItem(
        'm1',
        AgentConversationMessage(
          id: 'm1',
          role: 'assistant',
          text: 'participant reply',
          createdAt: participantFlowAt(10, 0),
          participantAgentId: participantAgentId,
          participantLabel: participantLabel,
          participantRole: participantAgentId,
        ),
      );
    }

    testWidgets('devin participant renders the Devin brand, never Kimi', (
      tester,
    ) async {
      await pumpParticipantFlowTest(
        tester,
        [participantMessage('devin', 'Devin')],
        target: kimiTarget(),
        participantTargets: [kimiTarget()],
      );
      final icons = tester
          .widgetList<AgentBrandIcon>(find.byType(AgentBrandIcon))
          .toList();
      expect(icons, isNotEmpty);
      expect(
        icons.any(
          (icon) => canonicalAgentBrandKey(icon.target.target) == 'devin',
        ),
        isTrue,
        reason: 'devin participant renders the Devin brand',
      );
      expect(
        icons.any(
          (icon) => canonicalAgentBrandKey(icon.target.target) == 'kimi-code',
        ),
        isFalse,
        reason: 'devin must never render the Kimi brand',
      );
    });

    testWidgets('factory and droid participants render the Factory brand', (
      tester,
    ) async {
      await pumpParticipantFlowTest(
        tester,
        [participantMessage('droid', 'Factory')],
        target: kimiTarget(),
        participantTargets: [kimiTarget()],
      );
      final icons = tester
          .widgetList<AgentBrandIcon>(find.byType(AgentBrandIcon))
          .toList();
      expect(icons, isNotEmpty);
      expect(
        icons.any(
          (icon) => canonicalAgentBrandKey(icon.target.target) == 'factory',
        ),
        isTrue,
        reason: 'droid participant resolves the Factory brand',
      );
      expect(
        icons.any(
          (icon) => canonicalAgentBrandKey(icon.target.target) == 'kimi-code',
        ),
        isFalse,
      );
    });

    testWidgets('unknown custom participant uses the generic fallback', (
      tester,
    ) async {
      await pumpParticipantFlowTest(
        tester,
        [participantMessage('unknown-custom-agent', 'Custom Agent')],
        target: kimiTarget(),
        participantTargets: [kimiTarget()],
      );
      final icons = tester
          .widgetList<AgentBrandIcon>(find.byType(AgentBrandIcon))
          .toList();
      expect(icons, isNotEmpty);
      for (final icon in icons) {
        expect(
          canonicalAgentBrandKey(icon.target.target),
          isNot('kimi-code'),
          reason: 'unknown participants must never steal the Kimi brand',
        );
      }
    });

    testWidgets(
      'aliased participant resolves its own brand instead of the target brand',
      (tester) async {
        await pumpParticipantFlowTest(
          tester,
          [participantMessage('claude', 'Claude')],
          target: kimiTarget(),
          participantTargets: [kimiTarget()],
        );
        final icons = tester
            .widgetList<AgentBrandIcon>(find.byType(AgentBrandIcon))
            .toList();
        expect(icons, isNotEmpty);
        expect(
          icons.any(
            (icon) =>
                canonicalAgentBrandKey(icon.target.target) == 'claude-code',
          ),
          isTrue,
          reason: 'claude participant renders the Claude brand',
        );
        expect(
          icons.any(
            (icon) => canonicalAgentBrandKey(icon.target.target) == 'kimi-code',
          ),
          isFalse,
          reason: 'no participant bubble may steal the Kimi brand',
        );
      },
    );
  });
}
