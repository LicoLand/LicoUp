import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/features/models/controller/llm_provider_labels.dart';

void main() {
  test('all twenty built-in provider ids resolve to their product names', () {
    expect(llmProviderDisplayName('kimi'), 'Kimi');
    expect(llmProviderDisplayName('deepseek'), 'DeepSeek');
    expect(llmProviderDisplayName('kilo'), 'Kilo');
    expect(llmProviderDisplayName('openai'), 'OpenAI');
    expect(llmProviderDisplayName('anthropic'), 'Anthropic');
    expect(llmProviderDisplayName('google'), 'Google Gemini');
    expect(llmProviderDisplayName('xai'), 'xAI');
    expect(llmProviderDisplayName('zai'), 'Z.ai');
    expect(llmProviderDisplayName('mistral'), 'Mistral');
    expect(llmProviderDisplayName('minimax'), 'MiniMax');
    expect(llmProviderDisplayName('cohere'), 'Cohere');
    expect(llmProviderDisplayName('stepfun'), 'StepFun');
    expect(llmProviderDisplayName('xiaomi'), 'Xiaomi MiMo');
    expect(llmProviderDisplayName('upstage'), 'Upstage');
    expect(llmProviderDisplayName('perplexity'), 'Perplexity');
    expect(llmProviderDisplayName('nova'), 'Amazon Nova');
    expect(llmProviderDisplayName('baidu'), 'Baidu ERNIE');
    expect(llmProviderDisplayName('volcengine'), 'ByteDance Seed');
    expect(llmProviderDisplayName('tencent'), 'Tencent Hunyuan');
    expect(llmProviderDisplayName('qwen'), 'Qwen');
  });

  test('historical alias ids keep resolving to their vendor names', () {
    expect(llmProviderDisplayName('kimi-code'), 'Kimi Code');
    expect(llmProviderDisplayName('moonshot'), 'Moonshot');
    expect(llmProviderDisplayName('gemini'), 'Google Gemini');
    expect(llmProviderDisplayName('glm'), 'Z.ai');
    expect(llmProviderDisplayName('zhipu'), 'Z.ai');
    expect(llmProviderDisplayName('zhipuai'), 'Z.ai');
    expect(llmProviderDisplayName('z.ai'), 'Z.ai');
    expect(llmProviderDisplayName('grok'), 'xAI');
    expect(llmProviderDisplayName('claude'), 'Anthropic');
    expect(llmProviderDisplayName('chatgpt'), 'OpenAI');
    expect(llmProviderDisplayName('nvidia'), 'NVIDIA');
  });

  test('unknown provider ids are title-cased, never defaulted to Kimi', () {
    expect(llmProviderDisplayName('new-vendor'), 'New Vendor');
    expect(llmProviderDisplayName('acme_labs'), 'Acme Labs');
    expect(llmProviderDisplayName(''), '');
  });
}
