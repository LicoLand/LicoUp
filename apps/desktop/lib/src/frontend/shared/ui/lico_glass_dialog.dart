import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/shared/ui/lico_radius.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

/// The unified dark-glass dialog card shared by configuration surfaces
/// (Assistant 配置, Acativa 策略配置): the same smoky translucent fill, crisp
/// specular hairline rim and soft elevation the Desktop pane cards carry,
/// tuned one step more opaque because a dialog floats above every pane.
///
/// The live `BackdropFilter` is skipped whenever the window ground animates
/// its ambient layer — the nearly-opaque smoky fill already carries the
/// frosted read, so dropping the per-frame framebuffer readback keeps the
/// starfield and hover glow at full frame rate.
class LicoGlassDialog extends StatelessWidget {
  const LicoGlassDialog({
    super.key,
    required this.child,
    this.insetPadding = const EdgeInsets.symmetric(
      horizontal: 48,
      vertical: 36,
    ),
  });

  final Widget child;
  final EdgeInsets insetPadding;

  /// The dark smoky fill: translucent enough for the blurred starfield and
  /// workspace behind the dialog to read cleanly through the glass.
  static const Color darkFill = Color(0x6E0C0C14);

  /// The light smoky fill.
  static const Color lightFill = Color(0xC2FAF6F0);

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final radius = BorderRadius.circular(LicoRadius.floating);
    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.isDark ? darkFill : lightFill,
        borderRadius: radius,
        border: Border.all(
          color: colors.isDark
              ? Colors.white.withValues(alpha: 0.14)
              : colors.line,
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: colors.isDark ? 0.45 : 0.18),
            blurRadius: 36,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          textStyle: DefaultTextStyle.of(context).style,
          child: child,
        ),
      ),
    );
    // A modal dialog blocks the scene behind it, so the frosted blur is
    // cheap enough to keep in every layout — this is what makes the glass
    // read as glass over the starfield instead of a flat dark panel.
    card = ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: card,
      ),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: insetPadding,
      shape: RoundedRectangleBorder(borderRadius: radius),
      child: card,
    );
  }
}
