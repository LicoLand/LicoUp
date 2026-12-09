import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/features/agents/controller/agent_usage_daily_cache.dart';
import 'package:licoup/src/contracts/agent_usage_models.dart';

void main() {
  test('reuses a viewport until its native report or calendar day changes', () {
    final cache = AgentUsageDailyCache();
    final source = AgentUsageReport.fromAgents(
      generatedAt: '2026-04-01',
      agents: const [
        AgentUsageAgentSummary(
          agentId: 'codex',
          label: 'Codex',
          status: 'detected',
          history: {
            'dailyUsage': [
              {'date': '2026-04-01', 'totalTokens': 25},
            ],
          },
          confidence: 'high',
        ),
      ],
    );
    final day = DateTime(2026, 4, 1);
    final one = cache.read(source, 1, anchor: day);
    expect(one!.totalTokens, 25);
    cache.read(source, 7, anchor: day);
    expect(cache.read(source, 1, anchor: DateTime(2026, 4, 1, 23)), same(one));
    expect(cache.read(source, 1, anchor: DateTime(2026, 4, 2))!.totalTokens, 0);
    final fresh = source.copyWith(agents: []);
    expect(cache.read(fresh, 1, anchor: day)!.totalTokens, 0);
    expect(cache.read(null, 1, anchor: day), isNull);
  });
}
