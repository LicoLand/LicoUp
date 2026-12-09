import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:licoup/src/contracts/agent_product_identity.dart';
import 'package:licoup/src/contracts/target_candidate.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

const _agentIconAssets = <String, String>{
  'lico-agent': 'assets/mascot/expressions/png/neutral.png',
  'openclaw': 'assets/agent-icons/openclaw.svg',
  'claude-code': 'assets/agent-icons/claude-code.svg',
  // ChatGPT blossom mark (no app-icon background).
  'codex': 'assets/agent-icons/codex-light.svg',
  'code': 'assets/agent-icons/vscode.png',
  'vscode': 'assets/agent-icons/vscode.png',
  // Official Antigravity mark extracted from the local app icon (no squircle).
  'antigravity': 'assets/agent-icons/antigravity.png',
  'opencode': 'assets/agent-icons/opencode.svg',
  'copilot': 'assets/agent-icons/copilot.svg',
  'kilo-code': 'assets/agent-icons/kilo-code.svg',
  'cursor': 'assets/agent-icons/cursor.svg',
  'deepseek-harness': 'assets/agent-icons/deepseek-harness.svg',
  'hermes': 'assets/agent-icons/hermes.png',
  'kimi-code': 'assets/agent-icons/kimi-light.svg',
  'pi': 'assets/agent-icons/pi.svg',
  'grok': 'assets/agent-icons/grok.svg',
  'command-code': 'assets/agent-icons/command-code.svg',
  'devin': 'assets/agent-icons/devin.svg',
  'factory': 'assets/agent-icons/factory.svg',
};

const _agentIconDarkAssets = <String, String>{
  'codex': 'assets/agent-icons/codex-dark.svg',
  'kimi-code': 'assets/agent-icons/kimi-dark.svg',
  'opencode': 'assets/agent-icons/opencode-dark.svg',
};

class AgentBrandIcon extends StatelessWidget {
  const AgentBrandIcon({
    super.key,
    required this.target,
    this.size = 30,
    this.iconSize = 20,
    this.selected = false,
    this.detected = true,
  });

  final TargetCandidate target;
  final double size;
  final double iconSize;
  final bool selected;
  final bool detected;

  @override
  Widget build(BuildContext context) {
    final colors = context.licoColors;
    final brightness = Theme.of(context).brightness;
    final key =
        canonicalAgentBrandKey(target.target) ??
        canonicalAgentBrandKey(target.id) ??
        (_agentIconAssets.containsKey(target.target) ? target.target : null) ??
        (_agentIconAssets.containsKey(target.id) ? target.id : null);
    final asset = key == null
        ? null
        : (brightness == Brightness.dark
              ? (_agentIconDarkAssets[key] ?? _agentIconAssets[key])
              : _agentIconAssets[key]);
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: asset == null
            ? Icon(
                target.manual
                    ? Icons.edit_location_alt_outlined
                    : Icons.extension_outlined,
                size: iconSize,
                color: selected
                    ? colors.primary
                    : detected
                    ? colors.text
                    : colors.textMuted,
              )
            : asset.endsWith('.svg')
            ? SvgPicture.asset(
                asset,
                width: iconSize,
                height: iconSize,
                fit: BoxFit.contain,
                semanticsLabel:
                    agentProductDisplayName(target.target) ?? target.label,
                // The GitHub Copilot mark ships monochrome currentColor so it
                // recolors with the theme; other marks keep brand colors.
                theme: key == 'copilot' || key == 'devin' || key == 'factory'
                    ? SvgTheme(currentColor: colors.text)
                    : null,
              )
            : Image.asset(
                asset,
                width: iconSize,
                height: iconSize,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
      ),
    );
  }
}
