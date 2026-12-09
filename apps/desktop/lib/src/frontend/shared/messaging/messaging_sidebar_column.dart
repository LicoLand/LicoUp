import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/layout/layout_state_port.dart';
import 'package:licoup/src/contracts/presentation/layout_state_namespace.dart';
import 'package:licoup/src/contracts/presentation/semantic_destination.dart';
import 'package:licoup/src/frontend/layout/layout_scope.dart';
import 'package:licoup/src/frontend/layout/layout_destination_presentation.dart';
import 'package:licoup/src/frontend/shared/messaging/messaging_traffic_light_anchor.dart';
import 'package:licoup/src/frontend/shared/ui/messaging_desktop_tokens.dart';

/// Shell-owned sidebar width. Stays mounted across destination switches so
/// the last drag width does not jump. Persists through the agents sidebar
/// channel, which is the single declared pane-extent for this column.
final class MessagingSidebarGeometry extends StatefulWidget {
  const MessagingSidebarGeometry({
    super.key,
    this.leadingExtent = 0,
    required this.child,
  });

  /// Width of chrome columns that sit left of the workspace (the navigation
  /// rail), so the golden-ratio default can be measured against the window.
  final double leadingExtent;

  final Widget child;

  @override
  State<MessagingSidebarGeometry> createState() =>
      _MessagingSidebarGeometryState();
}

final class _MessagingSidebarGeometryState
    extends State<MessagingSidebarGeometry> {
  /// The persisted drag width; null while the column follows the default.
  double? _explicitWidth;
  LayoutScopedState? _layoutState;
  String? _layoutIdentity;
  bool _hydrated = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = LayoutScope.maybeOf(context);
    final identity = scope == null
        ? null
        : '${scope.profileId.value}/${scope.environment.surface.name}';
    if (_layoutIdentity == identity) {
      _layoutState = scope?.state;
      return;
    }
    _layoutIdentity = identity;
    _layoutState = scope?.state;
    if (_hydrated) {
      return;
    }
    final stored = _layoutState?.readIfDeclaredFor(
      ClientSection.agents,
      LayoutStateChannels.agentsSidebar,
    );
    if (stored is LayoutPaneExtentState) {
      _explicitWidth = stored.extent.clamp(
        MessagingDesktopMetrics.conversationListMinExtent,
        MessagingDesktopMetrics.conversationListMaxExtent,
      );
    }
    _hydrated = true;
  }

  void _resize(double delta, double maxWidth, double currentWidth) {
    final next = ((_explicitWidth ?? currentWidth) + delta)
        .clamp(MessagingDesktopMetrics.conversationListMinExtent, maxWidth)
        .toDouble();
    if (next == _explicitWidth) {
      return;
    }
    setState(() => _explicitWidth = next);
    _layoutState?.writeIfDeclaredFor(
      ClientSection.agents,
      LayoutStateChannels.agentsSidebar,
      LayoutPaneExtentState(next),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MessagingSidebarGeometryScope(
      explicitWidth: _explicitWidth,
      leadingExtent: widget.leadingExtent,
      onResize: _resize,
      child: widget.child,
    );
  }
}

/// Provides the shared sidebar column width to the shell and the agents
/// workspace. Destination lists read this; they do not own the split.
final class MessagingSidebarGeometryScope extends InheritedWidget {
  const MessagingSidebarGeometryScope({
    super.key,
    required this.explicitWidth,
    required this.leadingExtent,
    required this.onResize,
    required super.child,
  });

  /// The persisted drag width, or null while the column follows the default.
  final double? explicitWidth;

  /// Width of chrome columns left of the workspace (the navigation rail).
  final double leadingExtent;

  final void Function(double delta, double maxWidth, double currentWidth)
  onResize;

  static MessagingSidebarGeometryScope? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<MessagingSidebarGeometryScope>();

  @override
  bool updateShouldNotify(MessagingSidebarGeometryScope oldWidget) =>
      oldWidget.explicitWidth != explicitWidth ||
      oldWidget.leadingExtent != leadingExtent;
}

/// One resizable sidebar column: framed list card, persisted width, and the
/// drag handle. Dedicated lists are only the [sidebar] slot.
final class MessagingSidebarColumn extends StatelessWidget {
  const MessagingSidebarColumn({
    super.key,
    required this.sidebar,
    required this.detail,
    this.sidebarCollapsed = false,
    this.presentation,
    this.sidebarOnRight = false,
  });

  final Widget sidebar;
  final Widget detail;
  final bool sidebarCollapsed;
  final LayoutAgentsPresentation? presentation;

  /// When true the sidebar pins to the window's trailing edge: the detail
  /// leads, the resize handle overlays the detail's trailing edge, and the
  /// drag delta inverts so geometry math stays leading-edge oriented.
  final bool sidebarOnRight;

  @override
  Widget build(BuildContext context) {
    final geometry = MessagingSidebarGeometryScope.maybeOf(context);
    final resolvedPresentation =
        presentation ?? layoutAgentsPresentationOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxSidebarWidth = math
            .max(
              MessagingDesktopMetrics.conversationListMinExtent,
              constraints.maxWidth -
                  MessagingDesktopMetrics.conversationListDividerWidth -
                  MessagingDesktopMetrics.conversationDetailMinExtent -
                  resolvedPresentation.sidebarOuterHorizontalExtent -
                  resolvedPresentation.detailOuterHorizontalExtent,
            )
            .clamp(
              MessagingDesktopMetrics.conversationListMinExtent,
              MessagingDesktopMetrics.conversationListMaxExtent,
            )
            .toDouble();
        // Golden-ratio default: the chat detail keeps 61.8% of the window,
        // so the list column owns the 0.382 remainder minus the rail — capped
        // narrow so the conversation always reads as the dominant surface.
        final leading = geometry?.leadingExtent ?? 0;
        final windowWidth = constraints.maxWidth + leading;
        final goldenDefault =
            (windowWidth *
                        (1 -
                            MessagingDesktopMetrics
                                .conversationDetailGoldenShare) -
                    leading -
                    resolvedPresentation.sidebarOuterHorizontalExtent)
                .clamp(
                  MessagingDesktopMetrics.conversationListMinExtent,
                  MessagingDesktopMetrics.conversationListGoldenCapExtent,
                )
                .toDouble();
        final width = (geometry?.explicitWidth ?? goldenDefault)
            .clamp(
              MessagingDesktopMetrics.conversationListMinExtent,
              maxSidebarWidth,
            )
            .toDouble();
        final cardInset = resolvedPresentation.sidebarOuterHorizontalExtent;
        final isCardSplit = cardInset > 0;
        return MessagingSidebarSideScope(
          onRight: sidebarOnRight,
          child: Builder(
            builder: (scopedContext) {
              final sidebarCard = resolvedPresentation.frameSidebar(
                scopedContext,
                key: const Key('messaging-sidebar-column-card'),
                child: SizedBox(
                  key: const Key('messaging-sidebar-column'),
                  width: width,
                  // A right-pinned sidebar never hosts the native traffic lights:
                  // they stay at the window's top-left, anchored inside the
                  // left-most card.
                  child: sidebarOnRight
                      ? MessagingTrafficLightSuppression(
                          reservedExtent: 0,
                          child: sidebar,
                        )
                      : sidebar,
                ),
              );
              final detailWithLights = sidebarOnRight
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        MessagingTrafficLightLeadingClearance(child: detail),
                        Positioned(
                          top: cardInset,
                          left: cardInset,
                          child: const MessagingTrafficLightAnchor(),
                        ),
                      ],
                    )
                  : detail;
              final detailSlab = Expanded(
                child: isCardSplit
                    ? detailWithLights
                    : _MessagingSidebarResizeHandle(
                        width: MessagingDesktopMetrics
                            .conversationListDividerWidth,
                        enabled: !sidebarCollapsed,
                        trailingEdge: sidebarOnRight,
                        onDragDelta: (delta) => geometry?.onResize(
                          sidebarOnRight ? -delta : delta,
                          maxSidebarWidth,
                          width,
                        ),
                        child: detailWithLights,
                      ),
              );
              final gapHandle = isCardSplit && !sidebarCollapsed
                  ? MouseRegion(
                      cursor: SystemMouseCursors.resizeLeftRight,
                      child: GestureDetector(
                        key: const Key('messaging-sidebar-resize-handle'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragUpdate: (details) => geometry?.onResize(
                          sidebarOnRight ? -details.delta.dx : details.delta.dx,
                          maxSidebarWidth,
                          width,
                        ),
                        child: SizedBox(width: cardInset),
                      ),
                    )
                  : null;
              return Row(
                key: const Key('messaging-sidebar-split'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (sidebarOnRight) ...[
                    detailSlab,
                    ?gapHandle,
                    if (!sidebarCollapsed) sidebarCard,
                  ] else ...[
                    if (!sidebarCollapsed) sidebarCard,
                    ?gapHandle,
                    detailSlab,
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }
}

final class _MessagingSidebarResizeHandle extends StatelessWidget {
  const _MessagingSidebarResizeHandle({
    required this.width,
    required this.enabled,
    required this.onDragDelta,
    required this.child,
    this.trailingEdge = false,
  });

  final double width;
  final bool trailingEdge;

  final bool enabled;
  final ValueChanged<double>? onDragDelta;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled || onDragDelta == null) {
      return child;
    }
    return Stack(
      children: [
        child,
        Positioned(
          left: trailingEdge ? null : 0,
          right: trailingEdge ? 0 : null,
          top: 0,
          bottom: 0,
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeLeftRight,
            child: GestureDetector(
              key: const Key('messaging-sidebar-resize-handle'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (details) =>
                  onDragDelta!(details.delta.dx),
              child: SizedBox(width: width),
            ),
          ),
        ),
      ],
    );
  }
}

/// Exposes the column's sidebar placement to presentation frame builders so
/// floating-card padding can mirror to the window edge the sidebar pins to.
final class MessagingSidebarSideScope extends InheritedWidget {
  const MessagingSidebarSideScope({
    super.key,
    required this.onRight,
    required super.child,
  });

  final bool onRight;

  static MessagingSidebarSideScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MessagingSidebarSideScope>();

  @override
  bool updateShouldNotify(MessagingSidebarSideScope oldWidget) =>
      oldWidget.onRight != onRight;
}
