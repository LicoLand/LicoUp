import 'dart:async';

import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/shared/client_platform_ports.dart';
import 'package:licoup/src/frontend/shared/ui/lico_sidebar_drag_handle.dart';
import 'package:licoup/src/frontend/shared/ui/messaging_desktop_tokens.dart';

/// Invisible anchor that reserves the native traffic-light cluster zone at a
/// sidebar card's top-left and reports its rect through the window-chrome
/// channel so macOS moves the lights into it. The report fires after layout
/// whenever the rect changes; the native side keeps the last rect, so
/// destination switches that swap one anchor for another at the same
/// position never move the lights.
final class MessagingTrafficLightAnchor extends StatefulWidget {
  const MessagingTrafficLightAnchor({
    super.key,
    this.width = MessagingDesktopMetrics.trafficLightAnchorExtent,
    this.height = MessagingDesktopMetrics.trafficLightRowExtent,
    this.onEdges,
  });
  final double width;
  final double height;

  /// Called with the measured cluster edges whenever the native reply
  /// carries them — lets shells size layout to the real cluster width.
  final void Function(TrafficLightClusterEdges edges)? onEdges;

  @override
  State<MessagingTrafficLightAnchor> createState() =>
      _MessagingTrafficLightAnchorState();
}

final class _MessagingTrafficLightAnchorState
    extends State<MessagingTrafficLightAnchor> {
  Rect? _reported;

  void _report() {
    if (!mounted) {
      return;
    }
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return;
    }
    final rect = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    if (rect == _reported) {
      return;
    }
    _reported = rect;
    unawaited(_reportAndNotify(rect));
  }

  Future<void> _reportAndNotify(Rect rect) async {
    final edges = await ClientPlatformPorts.reportTrafficLightAnchor(rect);
    if (mounted && edges != null) {
      widget.onEdges?.call(edges);
    }
  }

  void _scheduleReport() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  void _onSidebarSideChanged() {
    // Flipping the sidebar remounts or moves the anchor in the same frame;
    // re-report so the native cluster never lingers at the stale position.
    _reported = null;
    _scheduleReport();
  }

  @override
  void initState() {
    super.initState();
    LicoSidebarSideNotifier.instance.addListener(_onSidebarSideChanged);
    _scheduleReport();
  }

  @override
  void dispose() {
    LicoSidebarSideNotifier.instance.removeListener(_onSidebarSideChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MessagingTrafficLightAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleReport();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scheduleReport();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _scheduleReport();
          return SizedBox(
            key: const Key('messaging-traffic-light-anchor'),
            width: widget.width,
            height: widget.height,
          );
        },
      ),
    );
  }
}

/// Opt-in suppression for shells that mount their own traffic-light anchor
/// over the sidebar's top row (the Desktop split workspace). While
/// suppressed, the sidebar foundation renders no [MessagingTrafficLightAnchor]
/// — so exactly one reporter feeds the window chrome and the two anchors can
/// never fight over the native cluster — and reserves [reservedExtent] so the
/// row's actions never slide under the shell's overlay.
final class MessagingTrafficLightSuppression extends InheritedWidget {
  const MessagingTrafficLightSuppression({
    super.key,
    this.reservedExtent = MessagingDesktopMetrics.trafficLightAnchorExtent,
    required super.child,
  });

  final double reservedExtent;

  static MessagingTrafficLightSuppression? maybeOf(
    BuildContext context,
  ) => context
      .dependOnInheritedWidgetOfExactType<MessagingTrafficLightSuppression>();

  @override
  bool updateShouldNotify(MessagingTrafficLightSuppression oldWidget) =>
      oldWidget.reservedExtent != reservedExtent;
}

/// Leading clearance scope published while the traffic-light cluster sits at
/// the detail card's top-left (Card layout with the sidebar pinned right).
/// Header rows inside the detail read [maybeOf] and pad their leading edge
/// so titles never slide under the native lights.
final class MessagingTrafficLightLeadingClearance extends InheritedWidget {
  const MessagingTrafficLightLeadingClearance({
    super.key,
    this.leadingExtent = MessagingDesktopMetrics.trafficLightAnchorExtent,
    required super.child,
  });

  final double leadingExtent;

  static MessagingTrafficLightLeadingClearance? maybeOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<
            MessagingTrafficLightLeadingClearance
          >();

  @override
  bool updateShouldNotify(MessagingTrafficLightLeadingClearance oldWidget) =>
      oldWidget.leadingExtent != leadingExtent;
}
