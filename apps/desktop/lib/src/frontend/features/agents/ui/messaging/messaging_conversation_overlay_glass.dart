import 'package:flutter/material.dart';

import 'package:licoup/src/frontend/shared/ui/lico_glass.dart';
import 'package:licoup/src/frontend/shared/ui/messaging_desktop_tokens.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

/// Shared clear-glass chrome for messaging conversation overlays: header
/// identity capsule, header icon buttons, and the floating composer field.
/// Fill / blur / shadow come from [MessagingDesktopMetrics] overlay tokens.
/// The rim is the glass owner's broad specular light field, not a uniform hairline.
class MessagingConversationOverlayGlass extends StatelessWidget {
  const MessagingConversationOverlayGlass({
    super.key,
    required this.child,
    required this.borderRadius,
    this.focused = false,
    this.readabilityVeil = false,
    this.veilFill,
    this.drawRim = true,
    this.frostedPopover = false,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final bool focused;
  final bool drawRim;

  /// When true, layers a black readability veil under the shared overlay-glass
  /// wash. Defaults to
  /// [MessagingDesktopMetrics.conversationOverlayReadabilityVeilFill] unless
  /// [veilFill] is provided.
  final bool readabilityVeil;

  /// Optional override for the black readability veil (e.g. the stronger
  /// group-roster mask). Ignored when [readabilityVeil] is false.
  final Color? veilFill;

  /// Small interactive popovers keep their translucent smoky fill and live
  /// backdrop blur even over an animated ambient ground.
  final bool frostedPopover;

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final isDark = colors.isDark;
    final washFill = MessagingDesktopMetrics.conversationOverlayGlassFill(
      isDark: isDark,
    );
    final content = readabilityVeil
        ? Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(child: ColoredBox(color: washFill)),
              Positioned.fill(
                child: DecoratedBox(
                  key: const Key(
                    'messaging-conversation-overlay-readability-veil',
                  ),
                  decoration: BoxDecoration(
                    color:
                        veilFill ??
                        MessagingDesktopMetrics.conversationOverlayReadabilityVeilFill(
                          isDark: isDark,
                        ),
                    borderRadius: borderRadius,
                  ),
                ),
              ),
              child,
            ],
          )
        : child;
    final effectiveFill = frostedPopover
        ? (isDark ? const Color(0x6B0A0B10) : const Color(0xCCFAF6F0))
        : washFill;
    return LicoGlass(
      borderRadius: borderRadius,
      allowBackdropOverAmbient: frostedPopover,
      fill: readabilityVeil ? Colors.transparent : effectiveFill,
      shadows: focused
          ? [
              BoxShadow(color: colors.accentGlow, blurRadius: 14),
              ...MessagingDesktopMetrics.conversationOverlayGlassShadows(
                isDark: isDark,
              ),
            ]
          : MessagingDesktopMetrics.conversationOverlayGlassShadows(
              isDark: isDark,
            ),
      size: LicoGlassSize.large,
      readBackdrop: true,
      blurSigma: frostedPopover
          ? 18
          : MessagingDesktopMetrics.conversationOverlayGlassBlurSigma,
      drawRim: drawRim,
      trackLight: true,
      gelPress: false,
      focused: focused,
      focusColor: focused ? colors.accent.withValues(alpha: 0.6) : null,
      focusWidth: 1,
      child: content,
    );
  }
}
