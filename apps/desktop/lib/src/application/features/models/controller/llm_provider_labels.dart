/// Canonical display label for one native LLM provider id.
///
/// The native catalog emits `providerLabel`/`provider` fields for known
/// vendors; this resolver covers ids that arrive without a label so new
/// vendors resolve to their own product name instead of a hardcoded
/// historical fallback. Unknown ids are title-cased, never guessed.
String llmProviderDisplayName(String providerId) {
  final id = providerId.trim();
  if (id.isEmpty) {
    return '';
  }
  return switch (id.toLowerCase()) {
    'anthropic' || 'claude' => 'Anthropic',
    'chatgpt' || 'openai' => 'OpenAI',
    'deepseek' => 'DeepSeek',
    'gemini' || 'google' => 'Google Gemini',
    'glm' || 'zai' || 'z.ai' || 'zhipu' || 'zhipuai' => 'Z.ai',
    'grok' || 'xai' => 'xAI',
    'kilo' => 'Kilo',
    'kimi' => 'Kimi',
    'kimi-code' => 'Kimi Code',
    'moonshot' => 'Moonshot',
    'mistral' => 'Mistral',
    'minimax' => 'MiniMax',
    'cohere' => 'Cohere',
    'stepfun' => 'StepFun',
    'xiaomi' || 'xiaomimimo' || 'mimo' => 'Xiaomi MiMo',
    'upstage' => 'Upstage',
    'perplexity' => 'Perplexity',
    'nova' => 'Amazon Nova',
    'baidu' || 'ernie' => 'Baidu ERNIE',
    'volcengine' || 'ark' || 'seed' => 'ByteDance Seed',
    'tencent' || 'hunyuan' => 'Tencent Hunyuan',
    'nvidia' => 'NVIDIA',
    'qwen' => 'Qwen',
    _ => _titleCaseProviderId(id),
  };
}

String _titleCaseProviderId(String id) => id
    .split(RegExp(r'[-_]+'))
    .where((part) => part.isNotEmpty)
    .map(
      (part) =>
          '${part[0].toUpperCase()}${part.length > 1 ? part.substring(1) : ''}',
    )
    .join(' ');
