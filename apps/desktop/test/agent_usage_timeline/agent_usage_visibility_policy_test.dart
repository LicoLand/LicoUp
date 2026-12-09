import 'package:licoup/src/contracts/agent_usage_models.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_usage_timeline/agent_usage_visibility_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'visibility excludes aliases while retaining meaningful local usage',
    () {
      const alias = AgentUsageAgentSummary(
        agentId: 'vscode',
        label: 'VS Code',
        status: 'detected',
        history: {'totalTokens': 20},
        confidence: 'high',
      );
      const pending = AgentUsageAgentSummary(
        agentId: 'cursor',
        label: 'Cursor',
        status: 'pending',
        history: {},
        confidence: '',
      );
      const historical = AgentUsageAgentSummary(
        agentId: 'cursor',
        label: 'Cursor',
        status: 'pending',
        history: {'totalTokens': 12},
        confidence: 'estimated',
      );
      const retired = AgentUsageAgentSummary(
        agentId: 'codex',
        label: 'Codex',
        status: 'not-detected',
        history: {'totalTokens': 100},
        confidence: 'estimated',
      );

      expect(shouldShowAgentUsage(alias, const {'vscode'}), isFalse);
      expect(shouldShowAgentUsage(pending, const {'codex'}), isFalse);
      // Cursor is retired: even real historical token totals never surface
      // the agent as a usage row anywhere in the client.
      expect(shouldShowAgentUsage(historical, const {'codex'}), isFalse);
      expect(shouldShowAgentUsage(historical, const {}), isFalse);
      expect(shouldShowAgentUsage(retired, const {'codex'}), isFalse);
    },
  );

  test('unavailable usage rows stay hidden whether detected or not', () {
    const copilot = AgentUsageAgentSummary(
      agentId: 'copilot',
      label: 'GitHub Copilot',
      status: 'unknown',
      history: {},
      confidence: 'unavailable',
    );
    const unknown = AgentUsageAgentSummary(
      agentId: 'openclaw',
      label: 'OpenClaw',
      status: 'unknown',
      history: {},
      confidence: 'unavailable',
    );
    // An agent whose usage cannot be metered renders nothing rather than a
    // row of placeholders; support for usage tracking is the display bar.
    expect(shouldShowAgentUsage(copilot, const {'github-copilot'}), isFalse);
    expect(shouldShowAgentUsage(unknown, const {}), isFalse);
  });
}
