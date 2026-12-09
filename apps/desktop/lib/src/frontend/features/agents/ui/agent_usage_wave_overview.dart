import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/features/agents/ui/agent_usage_chart_controls.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_usage_chart_geometry.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_usage_timeline_data.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_usage_wave_chart_painter.dart';
import 'package:licoup/src/frontend/features/agents/ui/agent_usage_window_control.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/lico_content_spacing.dart';
import 'package:licoup/src/frontend/shared/ui/lico_loading_indicator.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

final class AgentUsageWaveOverview extends StatefulWidget {
  const AgentUsageWaveOverview({
    super.key,
    required this.grouping,
    required this.timeline,
    required this.onGroupingChanged,
    required this.windowDays,
    required this.windowBusy,
    required this.onWindowChanged,
    this.showGroupingControl = true,
    this.tooltipSemanticLabel,
    this.loading = false,
    this.failed = false,
  });

  final AgentUsageChartGrouping grouping;
  final AgentUsageTimelineData timeline;
  final ValueChanged<AgentUsageChartGrouping> onGroupingChanged;
  final int windowDays;
  final bool windowBusy;
  final ValueChanged<int> onWindowChanged;
  final bool showGroupingControl;
  final String Function(DateTime date)? tooltipSemanticLabel;

  /// Frame-first states: the coordinate grid, axes and controls stay painted
  /// while the inline status is layered on top of the chart frame.
  final bool loading;
  final bool failed;

  @override
  State<AgentUsageWaveOverview> createState() => _AgentUsageWaveOverviewState();
}

final class _AgentUsageWaveOverviewState extends State<AgentUsageWaveOverview> {
  int? _hoveredSnapshotIndex;
  Offset? _hoverGlobalPosition;
  OverlayEntry? _tooltipOverlay;

  @override
  void didUpdateWidget(covariant AgentUsageWaveOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.grouping != widget.grouping ||
        oldWidget.timeline != widget.timeline) {
      _clearHover(rebuild: false);
    }
  }

  @override
  void dispose() {
    _removeTooltipOverlay();
    super.dispose();
  }

  void _handleHover(PointerHoverEvent event, Size size) {
    final index = agentUsageSnapshotIndexAt(
      position: event.localPosition,
      size: size,
      snapshotCount: widget.timeline.snapshots.length,
    );
    if (index == null) {
      _clearHover();
      return;
    }
    final indexChanged = _hoveredSnapshotIndex != index;
    _hoverGlobalPosition = event.position;
    if (indexChanged) setState(() => _hoveredSnapshotIndex = index);
    _showOrUpdateTooltipOverlay();
  }

  void _showOrUpdateTooltipOverlay() {
    if (_hoveredSnapshotIndex == null || _hoverGlobalPosition == null) return;
    if (_tooltipOverlay == null) {
      final overlay = Overlay.of(context);
      _tooltipOverlay = OverlayEntry(builder: _buildTooltipOverlay);
      overlay.insert(_tooltipOverlay!);
    } else {
      _tooltipOverlay!.markNeedsBuild();
    }
  }

  Widget _buildTooltipOverlay(BuildContext context) {
    final index = _hoveredSnapshotIndex;
    final pointer = _hoverGlobalPosition;
    if (index == null ||
        pointer == null ||
        index < 0 ||
        index >= widget.timeline.snapshots.length) {
      return const SizedBox.shrink();
    }
    final screenSize = MediaQuery.sizeOf(context);
    final tooltipWidth = math.min(340.0, math.max(0.0, screenSize.width - 16));
    final visibleSeriesCount = widget.timeline.series.where((series) {
      return (widget.timeline.snapshots[index].values[series.label] ?? 0) > 0;
    }).length;
    final estimatedHeight = 75.0 + visibleSeriesCount * 22.0;
    final origin = agentUsageTooltipOrigin(
      pointer: pointer,
      screenSize: screenSize,
      tooltipWidth: tooltipWidth,
      estimatedHeight: estimatedHeight,
    );
    return Positioned(
      left: origin.dx,
      top: origin.dy,
      width: tooltipWidth,
      // The overlay has no Material ancestor of its own; without this the
      // card's text falls back to the framework's error style.
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        child: IgnorePointer(
          child: AgentUsageChartTooltip(
            timeline: widget.timeline,
            snapshot: widget.timeline.snapshots[index],
            semanticLabel: widget.tooltipSemanticLabel?.call(
              widget.timeline.snapshots[index].time,
            ),
          ),
        ),
      ),
    );
  }

  void _clearHover({bool rebuild = true}) {
    final hadHover = _hoveredSnapshotIndex != null;
    _hoveredSnapshotIndex = null;
    _hoverGlobalPosition = null;
    _removeTooltipOverlay();
    if (rebuild && hadHover && mounted) setState(() {});
  }

  void _removeTooltipOverlay() {
    _tooltipOverlay?.remove();
    _tooltipOverlay = null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final strings = LicoStrings.of(context);
    final emptyLabel = !widget.timeline.hasDailyBreakdown
        ? strings.dailyUsageBreakdownUnavailable
        : widget.grouping == AgentUsageChartGrouping.model
        ? strings.noModelUsageInLatestDailyBreakdown
        : strings.noAgentUsageInLatestDailyBreakdown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Right-aligned control row that wraps to a second line when the host
        // pane is narrower than the two controls (e.g. the Desktop left pane);
        // a plain Row overflows there.
        Wrap(
          alignment: WrapAlignment.end,
          spacing: LicoContentSpacing.compact,
          runSpacing: LicoContentSpacing.compact,
          children: [
            if (widget.showGroupingControl)
              AgentUsageGroupingSwitch(
                grouping: widget.grouping,
                onChanged: widget.onGroupingChanged,
              ),
            AgentUsageWindowControl(
              days: widget.windowDays,
              busy: widget.windowBusy,
              onChanged: widget.onWindowChanged,
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.timeline.isEmpty && !widget.loading && !widget.failed)
          SizedBox(
            height: agentUsageChartHeight,
            child: Center(
              child: Text(
                emptyLabel,
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          )
        else ...[
          SizedBox(
            height: agentUsageChartHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, constraints.maxHeight);
                final frame = CustomPaint(
                  size: size,
                  painter: AgentUsageWaveChartPainter(
                    labelStyle: Theme.of(context).textTheme.labelSmall!
                        .copyWith(
                          color: colors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                    timeline: widget.timeline,
                    colors: colors,
                    hoveredSnapshotIndex: _hoveredSnapshotIndex,
                  ),
                );
                final chart = widget.loading || widget.failed
                    ? frame
                    : MouseRegion(
                        key: const ValueKey('usage-wave-chart-interaction'),
                        cursor: SystemMouseCursors.precise,
                        onHover: (event) => _handleHover(event, size),
                        onExit: (_) => _clearHover(),
                        child: frame,
                      );
                if (!widget.loading && !widget.failed) {
                  return chart;
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    chart,
                    Center(
                      child: IgnorePointer(
                        child: widget.loading
                            ? const _AgentUsageInlineLoading()
                            : Text(
                                strings.usageLoadFailed,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          AgentUsageChartLegend(timeline: widget.timeline),
        ],
      ],
    );
  }
}

final class _AgentUsageInlineLoading extends StatelessWidget {
  const _AgentUsageInlineLoading();

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final strings = LicoStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceRaised.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.line.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LicoLoadingIndicator(
            size: 18,
            strokeWidth: 2.2,
            color: colors.primary,
          ),
          const SizedBox(width: 8),
          Text(
            strings.usageLoading,
            style: TextStyle(
              color: colors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
