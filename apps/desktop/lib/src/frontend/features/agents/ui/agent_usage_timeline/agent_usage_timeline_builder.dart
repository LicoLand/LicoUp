import 'package:licoup/src/contracts/agent_usage_models.dart';

import 'agent_usage_display_names.dart';
import 'agent_usage_source_parser.dart';
import 'agent_usage_timeline_models.dart';
import 'agent_usage_token_breakdown.dart';
import 'agent_usage_visibility_policy.dart';

const int agentUsageTimelineDayCount = 30;

AgentUsageTimelineData buildAgentUsageTimelineData(
  AgentUsageReport report,
  AgentUsageChartGrouping grouping,
  Set<String> detectedAgentIds, {
  DateTime? anchor,
  int? displayDayCount,
}) {
  final dayCount = displayDayCount ?? report.windowDays;
  final bucketDates = _recentDayBuckets(anchor: anchor, dayCount: dayCount);
  final bucketKeys = bucketDates.map(agentUsageDateKey).toSet();
  final valuesByDay = {for (final key in bucketKeys) key: <String, double>{}};
  final modelShareTotals = <String, double>{};
  final modelRequestTotals = <String, int>{};
  final modelSources = <String, Map<String, AgentUsageModelSource>>{};
  final displayNames = <String, String>{};

  void addModelShare(
    String model,
    AgentUsageModelTokens usage, [
    AgentUsageAgentSummary? agent,
  ]) {
    final label = model;
    if (!displayNames.containsKey(label) || usage.displayName != model) {
      displayNames[label] = usage.displayName.isEmpty
          ? model
          : usage.displayName;
    }
    if (agent != null) {
      final sources = modelSources.putIfAbsent(label, () => {});
      sources[agent.agentId] = AgentUsageModelSource(
        agentId: agent.agentId,
        label: agentUsageAgentDisplayName(agent),
        usage: sources[agent.agentId]?.usage.merge(usage) ?? usage,
      );
    }
    if (usage.totalTokens > 0) {
      _addUsageValue(modelShareTotals, label, usage.totalTokens);
    }
    // Hosted ledgers report requests that carry no token fields (Included
    // Auto calls). They stay request counts and never become a token total.
    if (usage.requestCount > 0) {
      modelRequestTotals.update(
        label,
        (value) => value + usage.requestCount,
        ifAbsent: () => usage.requestCount,
      );
    }
  }

  var hasDailyBreakdown = false;
  for (final agent in report.agents) {
    if (!shouldShowAgentUsage(agent, detectedAgentIds)) {
      continue;
    }
    final dailyUsage = agent.history['dailyUsage'];
    final dailyEntries = _dailyUsageEntries(dailyUsage);
    hasDailyBreakdown = hasDailyBreakdown || dailyEntries.isNotEmpty;
    if (dailyEntries.isEmpty) {
      if (grouping == AgentUsageChartGrouping.model) {
        for (final model in agentUsageModelUsageMap(agent.history).entries) {
          addModelShare(model.key, model.value, agent);
        }
      }
      continue;
    }
    for (final entry in dailyEntries) {
      final date = entry.date;
      if (!bucketKeys.contains(date)) {
        continue;
      }
      switch (grouping) {
        case AgentUsageChartGrouping.agent:
          final label = agentUsageAgentDisplayName(agent);
          _addUsageValue(valuesByDay[date]!, label, entry.totalTokens);
        case AgentUsageChartGrouping.model:
          for (final model in entry.modelUsage.entries) {
            final label = model.key;
            _addUsageValue(valuesByDay[date]!, label, model.value.totalTokens);
            addModelShare(model.key, model.value, agent);
          }
        case AgentUsageChartGrouping.workflow:
          // Workflow is a peer hierarchy view, not a daily agent/model
          // series. AgentUsageCharts routes it to the native workflow rows.
          break;
      }
    }
  }

  if (grouping == AgentUsageChartGrouping.model && modelShareTotals.isEmpty) {
    for (final model in agentUsageModelUsageMap(report.summary).entries) {
      addModelShare(model.key, model.value);
    }
  }

  final rawSnapshots = [
    for (final day in bucketDates)
      AgentUsageSnapshot(
        time: day,
        values: valuesByDay[agentUsageDateKey(day)] ?? const {},
      ),
  ];
  final totals = <String, double>{};
  for (final snapshot in rawSnapshots) {
    for (final entry in snapshot.values.entries) {
      totals.update(
        entry.key,
        (value) => value + entry.value,
        ifAbsent: () => entry.value,
      );
    }
  }
  final shareTotals = grouping == AgentUsageChartGrouping.model
      ? modelShareTotals
      : totals;
  final seriesLabels = shareTotals.entries.toList()
    ..sort((a, b) {
      final byTokens = b.value.compareTo(a.value);
      return byTokens != 0 ? byTokens : a.key.compareTo(b.key);
    });
  final visibleLabels = [
    for (final entry in seriesLabels.take(agentUsageWaveSeriesLimit)) entry.key,
  ];
  final shareLabels = agentUsageRankedShareLabels(shareTotals);
  final requestOnlyLabels = [
    for (final label in modelRequestTotals.keys)
      if ((shareTotals[label] ?? 0) <= 0) label,
  ]..sort();
  final visibleLabelSet = visibleLabels.toSet();
  final snapshots = [
    for (final snapshot in rawSnapshots)
      AgentUsageSnapshot(
        time: snapshot.time,
        values: {
          for (final entry in snapshot.values.entries)
            if (visibleLabelSet.contains(entry.key)) entry.key: entry.value,
        },
      ),
  ];
  return AgentUsageTimelineData(
    grouping: grouping,
    displayNames: Map.unmodifiable(displayNames),
    modelSources: Map.unmodifiable({
      for (final entry in modelSources.entries)
        entry.key: List<AgentUsageModelSource>.unmodifiable(
          entry.value.values.toList()..sort((a, b) {
            final tokens = b.usage.totalTokens.compareTo(a.usage.totalTokens);
            return tokens != 0 ? tokens : a.agentId.compareTo(b.agentId);
          }),
        ),
    }),
    snapshots: snapshots,
    series: [
      for (final label in visibleLabels)
        AgentUsageSeries(label: label, displayName: displayNames[label]),
    ],
    seriesTotals: Map.unmodifiable(shareTotals),
    requestCounts: Map.unmodifiable(modelRequestTotals),
    requestOnlyShareLabels: List.unmodifiable(requestOnlyLabels),
    shareSeriesLabels: List.unmodifiable(shareLabels),
    groupTotal: shareTotals.values.fold<double>(0, (sum, value) => sum + value),
    hasDailyBreakdown: hasDailyBreakdown,
  );
}

class _DailyUsageEntry {
  const _DailyUsageEntry({
    required this.date,
    required this.totalTokens,
    required this.modelUsage,
    required this.breakdown,
  });

  final String date;
  final double totalTokens;
  final Map<String, AgentUsageModelTokens> modelUsage;
  final AgentUsageTokenBreakdown breakdown;
}

List<DateTime> _recentDayBuckets({
  DateTime? anchor,
  int dayCount = agentUsageTimelineDayCount,
}) {
  final value = (anchor ?? DateTime.now()).toLocal();
  final today = DateTime(value.year, value.month, value.day);
  return [
    for (var offset = dayCount - 1; offset >= 0; offset -= 1)
      DateTime(today.year, today.month, today.day - offset),
  ];
}

void _addUsageValue(Map<String, double> values, String label, num tokens) {
  if (label.isEmpty || tokens <= 0) {
    return;
  }
  values.update(
    label,
    (value) => value + tokens.toDouble(),
    ifAbsent: () => tokens.toDouble(),
  );
}

List<_DailyUsageEntry> _dailyUsageEntries(Object? source) {
  return mapAgentUsageDailySource(source, _dailyUsageEntryFromValue);
}

_DailyUsageEntry? _dailyUsageEntryFromValue(String date, Object? value) {
  final modelUsage = agentUsageModelUsageMap(value);
  var totalTokens = agentUsageTokensFromSource(value);
  if (totalTokens <= 0 && modelUsage.isNotEmpty) {
    totalTokens = modelUsage.values.fold<double>(
      0,
      (sum, item) => sum + item.totalTokens,
    );
  }
  if (totalTokens <= 0 && modelUsage.isEmpty) {
    return null;
  }
  final breakdown = agentUsageTokenBreakdown(value, totalTokens: totalTokens);
  if (modelUsage.length == 1 && breakdown.isExact) {
    final entry = modelUsage.entries.single;
    if (!entry.value.breakdown.isExact &&
        (entry.value.totalTokens - totalTokens).abs() <= 0.5) {
      modelUsage[entry.key] = entry.value.withBreakdown(breakdown);
    }
  }
  return _DailyUsageEntry(
    date: date,
    totalTokens: totalTokens,
    modelUsage: Map.unmodifiable(modelUsage),
    breakdown: breakdown,
  );
}

/// Frame-first placeholder: the full day grid with zero values and no series,
/// so the wave chart paints its coordinate gridlines, Y baseline and date
/// axis before any usage data arrives. `hasDailyBreakdown` stays true because
/// the frame itself is never a breakdown-unavailable state.
AgentUsageTimelineData buildAgentUsagePlaceholderTimelineData({
  required int displayDayCount,
  DateTime? now,
}) {
  final end = now ?? DateTime.now();
  final snapshots = [
    for (var index = displayDayCount - 1; index >= 0; index--)
      AgentUsageSnapshot(
        time: DateTime(end.year, end.month, end.day - index),
        values: const {},
      ),
  ];
  return AgentUsageTimelineData(
    snapshots: snapshots,
    series: const [],
    seriesTotals: const {},
    shareSeriesLabels: const [],
    groupTotal: 0,
    hasDailyBreakdown: true,
  );
}
