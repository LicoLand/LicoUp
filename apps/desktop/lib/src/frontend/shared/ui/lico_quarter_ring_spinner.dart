import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Crisp quarter-ring crescent spinner: a 90-degree arc with rounded caps
/// rotating once every 750ms. The ticker is driven through [TickerMode], so
/// reduced motion renders the static crescent without scheduling frames.
class LicoQuarterRingSpinner extends StatefulWidget {
  const LicoQuarterRingSpinner({
    super.key,
    this.size = 24,
    this.strokeWidth = 2,
    this.color,
    this.value,
  });

  final double size;
  final double strokeWidth;
  final Color? color;
  final double? value;

  @override
  State<LicoQuarterRingSpinner> createState() => _LicoQuarterRingSpinnerState();
}

class _LicoQuarterRingSpinnerState extends State<LicoQuarterRingSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    if (widget.value == null) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(LicoQuarterRingSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == null && oldWidget.value != null) {
      _controller.repeat();
    } else if (widget.value != null && oldWidget.value == null) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? DefaultTextStyle.of(context).style.color;
    return CustomPaint(
      size: Size.square(widget.size),
      painter: _QuarterRingPainter(
        color: color ?? const Color(0xFF8E8E93),
        strokeWidth: widget.strokeWidth,
        progress: _controller,
        value: widget.value,
      ),
    );
  }
}

class _QuarterRingPainter extends CustomPainter {
  _QuarterRingPainter({
    required this.color,
    required this.strokeWidth,
    required this.progress,
    required this.value,
  }) : super(repaint: progress);

  final Color color;
  final double strokeWidth;
  final Animation<double> progress;
  final double? value;

  static const double _quarterSweep = math.pi / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final inset = strokeWidth / 2;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final determinate = value != null;
    final sweep = determinate
        ? (value!.clamp(0.0, 1.0)) * math.pi * 2
        : _quarterSweep;
    if (sweep <= 0) {
      return;
    }
    final start =
        -math.pi / 2 + (determinate ? 0.0 : progress.value * math.pi * 2);
    canvas.drawArc(rect, start, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_QuarterRingPainter oldPainter) =>
      oldPainter.color != color ||
      oldPainter.strokeWidth != strokeWidth ||
      oldPainter.value != value;
}
