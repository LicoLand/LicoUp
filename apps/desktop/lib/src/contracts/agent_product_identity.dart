/// Canonical product identity for agent targets. The Desktop / CLI / IDE /
/// Plugin distinction is a delivery-channel detail, not a product
/// distinction, so it is stripped from both ids and labels.
String agentProductId(String value) {
  return value.trim().toLowerCase().replaceFirst(
    RegExp(r'-(?:desktop|cli|ide|plugin)$'),
    '',
  );
}

bool isRetiredAgentProduct(String value) =>
    const {'lico-agent', 'cursor', 'kimi'}.contains(agentProductId(value));

/// Canonical display name for a known agent id (for example both Codex CLI
/// and Codex Desktop surface as "Codex"), or null when the id is not a
/// recognized product.
String? agentProductDisplayName(String value) {
  return switch (agentProductId(value)) {
    'antigravity' => 'Antigravity',
    'claude' || 'claude-code' => 'Claude Code',
    'chatgpt' || 'codex' => 'Codex',
    'copilot' || 'github-copilot' => 'GitHub Copilot',
    'devin' => 'Devin',
    'factory' || 'droid' => 'Factory',
    'deepseek-harness' || 'dsh' => 'DeepSeek Harness',
    'hermes' || 'hermes-agent' => 'Hermes Agent',
    'kilo' || 'kilo-code' => 'Kilo Code',
    // Human-readable name is "Kimi Code". Do not shorten to "Kimi"; that
    // label belonged to retired Kimi Desktop (`kimi` / `kimi-desktop`).
    'kimi-code' => 'Kimi Code',
    'grok' || 'xai-grok' => 'Grok',
    'command-code' || 'cmdc' => 'Command Code',
    'codebuddy' => 'CodeBuddy',
    'trae' || 'trae-agent' => 'Trae Agent',
    'trae-work' => 'Trae Work',
    'workbuddy' => 'WorkBuddy',
    'lico-agent' || 'lico' => 'Lico Agent',
    'openclaw' => 'OpenClaw',
    'opencode' => 'OpenCode',
    'pi' || 'pi-agent' || 'pi-coding-agent' => 'Pi Agent',
    _ => null,
  };
}

/// Display label for an agent id or raw label without the delivery-channel
/// suffix. Known products resolve to their canonical product name; unknown
/// values are returned with any trailing channel suffix stripped.
String agentProductLabel(String value) {
  final known = agentProductDisplayName(value);
  if (known != null) {
    return known;
  }
  return value
      .trim()
      .replaceFirst(
        RegExp(
          r'(?:\s*[-–—]\s*|\s+)(?:desktop|cli|ide|plugin|sdk)(?:\s+runtime)?\s*$',
          caseSensitive: false,
        ),
        '',
      )
      .trim();
}

/// Canonical brand-asset key for an agent id or alias, or null when the value
/// matches no known brand. Icon and glow resolution share this normalizer so
/// an alias (`codex-cli`, `claude`, `github-copilot`) can never drift away
/// from its brand assets. Retired product ids deliberately resolve to null.
String? canonicalAgentBrandKey(String value) {
  return switch (agentProductId(value)) {
    'antigravity' => 'antigravity',
    'claude' || 'claude-code' => 'claude-code',
    'chatgpt' || 'codex' => 'codex',
    'copilot' || 'github-copilot' => 'copilot',
    'devin' => 'devin',
    'factory' || 'droid' => 'factory',
    'deepseek' || 'deepseek-harness' || 'dsh' => 'deepseek-harness',
    'hermes' || 'hermes-agent' => 'hermes',
    'kilo' || 'kilo-code' => 'kilo-code',
    'kimi-code' => 'kimi-code',
    'lico' || 'lico-agent' => 'lico-agent',
    'openclaw' => 'openclaw',
    'opencode' => 'opencode',
    'pi' || 'pi-agent' || 'pi-coding-agent' => 'pi',
    'grok' || 'xai-grok' => 'grok',
    'command-code' || 'cmdc' => 'command-code',
    'code' || 'vscode' => 'vscode',
    _ => null,
  };
}
