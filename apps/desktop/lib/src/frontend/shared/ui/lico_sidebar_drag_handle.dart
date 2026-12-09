import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:licoup/src/contracts/presentation/layout_state_namespace.dart';
import 'package:licoup/src/contracts/presentation/semantic_destination.dart';
import 'package:licoup/src/frontend/layout/layout_scope.dart';
import 'package:licoup/src/frontend/layout/layout_state_port.dart';
import 'package:licoup/src/frontend/shared/ui/lico_motion.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

/// Shared live placement bus: writing the sidebar side through either the
/// settings segmented control or the drag grip notifies every mounted shell
/// in the same frame instead of waiting for the next layout-state hydration.
final class LicoSidebarSideNotifier extends ChangeNotifier {
  LicoSidebarSideNotifier._();

  static final LicoSidebarSideNotifier instance = LicoSidebarSideNotifier._();

  final Map<String, bool> _overrides = {};

  bool? overrideFor(String key) => _overrides[key];

  void set(String key, bool onRight) {
    if (_overrides[key] == onRight) return;
    _overrides[key] = onRight;
    notifyListeners();
  }
}

/// Reads the persisted conversation-sidebar placement; absent state falls
/// back to the profile's default (`桌面` ships right, `卡片` ships left).
bool readSidebarOnRight(
  LayoutScopedState? state, {
  required bool defaultRight,
  String? profileKey,
}) {
  final key = profileKey ?? state?.profileId.value;
  if (key != null) {
    final override = LicoSidebarSideNotifier.instance.overrideFor(key);
    if (override != null) return override;
  }
  final stored = state?.readIfDeclaredFor(
    ClientSection.agents,
    LayoutStateChannels.agentsSidebarSide,
  );
  if (stored is LayoutTabState) {
    return stored.index == 1;
  }
  return defaultRight;
}

/// Persists the conversation-sidebar placement through the retained
/// presentation channel; undeclared profiles simply ignore the write.
void writeSidebarOnRight(
  LayoutScopedState? state,
  bool onRight, {
  String? profileKey,
}) {
  state?.writeIfDeclaredFor(
    ClientSection.agents,
    LayoutStateChannels.agentsSidebarSide,
    LayoutTabState(onRight ? 1 : 0),
  );
  final key = profileKey ?? state?.profileId.value;
  if (key != null) {
    LicoSidebarSideNotifier.instance.set(key, onRight);
  }
}

/// Hover-revealed three-dot grip centered on the conversation sidebar's top
/// edge. Dragging it horizontally across the window midline previews the
/// opposite side and, on release past the midline, flips the persisted
/// sidebar placement; tapping toggles directly.
class LicoSidebarDragHandle extends StatefulWidget {
  const LicoSidebarDragHandle({
    super.key,
    required this.sidebarOnRight,
    required this.onFlip,
  });

  final bool sidebarOnRight;
  final ValueChanged<bool> onFlip;

  @override
  State<LicoSidebarDragHandle> createState() => LicoSidebarDragHandleState();
}

class LicoSidebarDragHandleState extends State<LicoSidebarDragHandle> {
  bool _hovered = false;
  bool _dragging = false;
  double _dragDx = 0;
  Offset _dragGlobal = Offset.zero;
  OverlayEntry? _overlay;
  OverlayEntry? _popover;
  Timer? _dismissTimer;

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _removeOverlay();
    _removePopover();
    super.dispose();
  }

  void _removeOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  void _removePopover() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _popover?.remove();
    _popover = null;
  }

  bool _crossedMidline(double width) {
    return widget.sidebarOnRight ? _dragDx < -width / 2 : _dragDx > width / 2;
  }

  void _syncOverlay() {
    final width = MediaQuery.maybeOf(context)?.size.width ?? 0;
    final targetOnRight = widget.sidebarOnRight ? _dragDx < 0 : _dragDx > 0;
    final crossed = width > 0 && _crossedMidline(width);
    _overlay?.remove();
    _overlay = OverlayEntry(
      builder: (context) => _SidebarDragOverlay(
        pointer: _dragGlobal,
        targetOnRight: targetOnRight,
        active: crossed,
      ),
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _startDrag(DragStartDetails details) {
    _removePopover();
    setState(() {
      _dragging = true;
      _dragDx = 0;
      _dragGlobal = details.globalPosition;
    });
    _syncOverlay();
  }

  void _updateDrag(DragUpdateDetails details) {
    _dragDx += details.delta.dx;
    _dragGlobal = details.globalPosition;
    _syncOverlay();
  }

  void _endDrag(DragEndDetails details) {
    final width = MediaQuery.maybeOf(context)?.size.width ?? 0;
    final crossed = width > 0 && _crossedMidline(width);
    _removeOverlay();
    setState(() {
      _dragging = false;
      _dragDx = 0;
    });
    if (crossed) {
      widget.onFlip(!widget.sidebarOnRight);
    }
  }

  void _cancelDrag() {
    _removeOverlay();
    setState(() {
      _dragging = false;
      _dragDx = 0;
    });
  }

  /// Hovering the grip (or tapping it) opens the arrowed macOS-style placement
  /// popover directly centered below the `•••` pill using exact global overlay
  /// coordinates (immune to overlay tight constraints on both left & right).
  void _openPopover() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (_popover != null) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final triggerBox = context.findRenderObject() as RenderBox?;
    if (triggerBox == null || !triggerBox.hasSize) return;
    final triggerTopLeft = triggerBox.localToGlobal(
      Offset.zero,
      ancestor: overlayBox,
    );
    final triggerRect = triggerTopLeft & triggerBox.size;
    const popoverWidth = 118.0;
    const popoverHeight = 56.0;
    final overlayWidth =
        overlayBox?.size.width ?? MediaQuery.sizeOf(context).width;
    final maxLeft = math.max(10.0, overlayWidth - popoverWidth - 10.0);
    final left = (triggerRect.center.dx - popoverWidth / 2).clamp(
      10.0,
      maxLeft,
    );
    final arrowCenterX = (triggerRect.center.dx - left).clamp(
      20.0,
      popoverWidth - 20.0,
    );
    final top = triggerRect.bottom + 3.0;
    _popover = OverlayEntry(
      builder: (context) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            width: popoverWidth,
            height: popoverHeight,
            child: MouseRegion(
              onEnter: (_) {
                _dismissTimer?.cancel();
                _dismissTimer = null;
              },
              onExit: (_) => _scheduleDismiss(),
              child: _SidebarPlacementPopover(
                sidebarOnRight: widget.sidebarOnRight,
                arrowCenterX: arrowCenterX,
                onSelect: (onRight) {
                  if (onRight != widget.sidebarOnRight) {
                    widget.onFlip(onRight);
                  }
                  _removePopover();
                },
              ),
            ),
          ),
        ],
      ),
    );
    overlay.insert(_popover!);
  }

  void _scheduleDismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(milliseconds: 180), _removePopover);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final visible = _hovered || _dragging || _popover != null;
    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        _openPopover();
      },
      onExit: (_) {
        setState(() => _hovered = false);
        _scheduleDismiss();
      },
      cursor: _dragging
          ? SystemMouseCursors.grabbing
          : SystemMouseCursors.click,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openPopover,
          onPanStart: _startDrag,
          onPanUpdate: _updateDrag,
          onPanEnd: _endDrag,
          onPanCancel: _cancelDrag,
          child: SizedBox(
            width: 56,
            height: 22,
            child: Center(
              child: AnimatedOpacity(
                opacity: visible ? 1 : 0,
                duration: LicoMotion.micro,
                child: Container(
                  width: 40,
                  height: 16,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: colors.textMuted.withValues(alpha: 0.14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 3),
                        Container(
                          width: 3.5,
                          height: 3.5,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.textMuted.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact macOS Sequoia-style arrowed placement popover: smooth upward curved
/// pointer aimed squarely at the `•••` trigger, continuous 0.75px rim, soft
/// shadow, and two crisp text-free left/right tiling schematic buttons.
class _SidebarPlacementPopover extends StatelessWidget {
  const _SidebarPlacementPopover({
    required this.sidebarOnRight,
    required this.arrowCenterX,
    required this.onSelect,
  });

  final bool sidebarOnRight;
  final double arrowCenterX;
  final ValueChanged<bool> onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      type: MaterialType.transparency,
      child: CustomPaint(
        painter: _SequoiaArrowPopoverPainter(
          isDark: isDark,
          arrowCenterX: arrowCenterX,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 13, 9, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PlacementSchematic(
                key: const Key('sidebar-placement-schematic-left'),
                sidebarOnLeft: true,
                active: !sidebarOnRight,
                onTap: () => onSelect(false),
              ),
              const SizedBox(width: 6),
              _PlacementSchematic(
                key: const Key('sidebar-placement-schematic-right'),
                sidebarOnLeft: false,
                active: sidebarOnRight,
                onTap: () => onSelect(true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Smooth macOS Sequoia arrowed popover silhouette with shadow, smoky fill,
/// and continuous hairline stroke wrapping both the rounded card and arrow.
class _SequoiaArrowPopoverPainter extends CustomPainter {
  const _SequoiaArrowPopoverPainter({
    required this.isDark,
    required this.arrowCenterX,
  });

  final bool isDark;
  final double arrowCenterX;

  Path _buildPath(Size size) {
    const arrowHalfW = 9.0;
    const arrowH = 7.0;
    const r = 12.0;
    final cx = arrowCenterX.clamp(r + arrowHalfW, size.width - r - arrowHalfW);
    final top = arrowH;
    return Path()
      ..moveTo(r, top)
      ..lineTo(cx - arrowHalfW, top)
      ..cubicTo(cx - arrowHalfW * 0.45, top, cx - 2.2, 0.8, cx, 0.5)
      ..cubicTo(
        cx + 2.2,
        0.8,
        cx + arrowHalfW * 0.45,
        top,
        cx + arrowHalfW,
        top,
      )
      ..lineTo(size.width - r, top)
      ..arcToPoint(
        Offset(size.width, top + r),
        radius: const Radius.circular(r),
      )
      ..lineTo(size.width, size.height - r)
      ..arcToPoint(
        Offset(size.width - r, size.height),
        radius: const Radius.circular(r),
      )
      ..lineTo(r, size.height)
      ..arcToPoint(Offset(0, size.height - r), radius: const Radius.circular(r))
      ..lineTo(0, top + r)
      ..arcToPoint(Offset(r, top), radius: const Radius.circular(r))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildPath(size);
    canvas.drawShadow(
      path.shift(const Offset(0, 3)),
      const Color(0x66000000),
      12,
      false,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = isDark ? const Color(0xF0222226) : const Color(0xF6FAF6F0)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.black.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );
  }

  @override
  bool shouldRepaint(covariant _SequoiaArrowPopoverPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.arrowCenterX != arrowCenterX;
}

/// Crisp macOS Sequoia-style tiling schematic button (no text): a refined
/// 30x20 rounded window outline with a clean inner gap and solid sidebar block
/// inside a subtle hover/active tile.
class _PlacementSchematic extends StatefulWidget {
  const _PlacementSchematic({
    super.key,
    required this.sidebarOnLeft,
    required this.active,
    required this.onTap,
  });

  final bool sidebarOnLeft;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_PlacementSchematic> createState() => _PlacementSchematicState();
}

class _PlacementSchematicState extends State<_PlacementSchematic> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileFill = widget.active
        ? (isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.black.withValues(alpha: 0.09))
        : _hovered
        ? (isDark
              ? Colors.white.withValues(alpha: 0.09)
              : Colors.black.withValues(alpha: 0.05))
        : Colors.transparent;
    final ink = widget.active || _hovered
        ? (isDark ? const Color(0xFFF2F2F7) : const Color(0xFF1F1A16))
        : (isDark ? const Color(0xB8EBEBF5) : const Color(0x993B2A1F));
    final dimPane = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : Colors.black.withValues(alpha: 0.07);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: LicoMotion.micro,
          width: 46,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tileFill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: CustomPaint(
            size: const Size(30, 20),
            painter: _PlacementSchematicPainter(
              sidebarOnLeft: widget.sidebarOnLeft,
              ink: ink,
              dimPane: dimPane,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlacementSchematicPainter extends CustomPainter {
  const _PlacementSchematicPainter({
    required this.sidebarOnLeft,
    required this.ink,
    required this.dimPane,
  });

  final bool sidebarOnLeft;
  final Color ink;
  final Color dimPane;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 1.6;
    const inset = 3.2;
    const gap = 1.6;
    final outer = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(stroke / 2),
      const Radius.circular(4.5),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = ink,
    );
    final innerH = size.height - inset * 2;
    final innerW = size.width - inset * 2;
    final sideW = (innerW - gap) * 0.42;
    final mainW = innerW - gap - sideW;
    final sideRect = Rect.fromLTWH(
      sidebarOnLeft ? inset : inset + mainW + gap,
      inset,
      sideW,
      innerH,
    );
    final mainRect = Rect.fromLTWH(
      sidebarOnLeft ? inset + sideW + gap : inset,
      inset,
      mainW,
      innerH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(mainRect, const Radius.circular(1.8)),
      Paint()..color = dimPane,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(sideRect, const Radius.circular(1.8)),
      Paint()..color = ink,
    );
  }

  @override
  bool shouldRepaint(covariant _PlacementSchematicPainter oldDelegate) =>
      oldDelegate.sidebarOnLeft != sidebarOnLeft ||
      oldDelegate.ink != ink ||
      oldDelegate.dimPane != dimPane;
}

/// The live drag overlay: a floating ghost pill tracking the pointer plus a
/// glowing violet drop-zone outline on the side the sidebar would move to,
/// brightening once the drag crosses the window midline.
class _SidebarDragOverlay extends StatelessWidget {
  const _SidebarDragOverlay({
    required this.pointer,
    required this.targetOnRight,
    required this.active,
  });

  final Offset pointer;
  final bool targetOnRight;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.maybeOf(context)?.size ?? Size.zero;
    const inset = 12.0;
    const zoneWidth = 300.0;
    final zone = Rect.fromLTWH(
      targetOnRight ? size.width - zoneWidth - inset : inset,
      inset,
      zoneWidth,
      size.height - inset * 2,
    );
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: zone,
            child: AnimatedOpacity(
              opacity: active ? 1 : 0.35,
              duration: const Duration(milliseconds: 120),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: const Color(0x227B5CC9),
                  border: Border.all(
                    color: const Color(0xAA8B6CE0),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: pointer.dx - 22,
            top: pointer.dy - 12,
            child: Transform.scale(
              scale: 0.97,
              child: Container(
                width: 44,
                height: 18,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: const Color(0x442A2438),
                  border: Border.all(
                    color: const Color(0x668B6CE0),
                    width: 0.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 3),
                      Container(
                        width: 3.5,
                        height: 3.5,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xCCB9AEE0),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
