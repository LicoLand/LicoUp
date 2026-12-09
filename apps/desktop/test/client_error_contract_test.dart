import 'package:licoup/src/application/features/agents/conversation/conversation_runtime_result_policy.dart';
import 'package:licoup/src/application/localization/client_application_strings.dart';
import 'package:licoup/src/contracts/generated/client_error.g.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';
import 'package:flutter_test/flutter_test.dart';

const _wireErrors = <Map<String, Object>>[
  {
    'code': 'invalid_request',
    'stage': 'request/validation',
    'component': 'stdio_rpc',
    'retryable': false,
    'recovery': 'correct_request',
    'presentationArgs': <String, String>{'field': 'method'},
  },
  {
    'code': 'agent_runtime_unsupported',
    'stage': 'discovery/adapter',
    'component': 'runtime_adapter',
    'retryable': false,
    'recovery': 'select_supported_adapter',
    'presentationArgs': <String, String>{'agentLabel': 'Fixture Agent'},
  },
  {
    'code': 'native_agent_executable_unavailable',
    'stage': 'process/launch',
    'component': 'runtime_process',
    'retryable': true,
    'recovery': 'install_or_retry_runtime',
    'presentationArgs': <String, String>{'runtimeLabel': 'Fixture Runtime'},
  },
  {
    'code': 'agent_conversation_dispatch_failed',
    'stage': 'conversation/dispatch',
    'component': 'conversation_runtime',
    'retryable': true,
    'recovery': 'preserve_draft_and_retry',
    'presentationArgs': <String, String>{'agentLabel': 'Fixture Agent'},
  },
  {
    'code': 'stream_protocol_failed',
    'stage': 'conversation/stream_receive',
    'component': 'stdio_rpc',
    'retryable': true,
    'recovery': 'preserve_draft_and_retry',
    'presentationArgs': <String, String>{'sequence': '7'},
  },
  {
    'code': 'terminal_result_invalid',
    'stage': 'conversation/terminal_result',
    'component': 'conversation_runtime',
    'retryable': false,
    'recovery': 'review_terminal_result',
    'presentationArgs': <String, String>{'resultKind': 'terminal'},
  },
];

final _wireError = _wireErrors[3];

void main() {
  test('generated ClientError round trips every bounded field', () {
    final error = ClientError.fromJson(_wireError);

    expect(error.toJson(), _wireError);
    expect(error.presentationArgs, const {'agentLabel': 'Fixture Agent'});
  });

  test('JSON-RPC error data preserves every bounded client error field', () {
    for (final error in _wireErrors) {
      expect(
        LicoClientRpcException.fromData(error).clientError?.toJson(),
        error,
      );
    }
  });

  test(
    'typed recovery preserves the draft and localizes without raw matching',
    () {
      final error = ClientError.fromJson(_wireError);

      expect(ConversationRuntimeResultPolicy.preserveDraft(error), isTrue);
      expect(
        ClientApplicationStrings.forPreference(
          'en',
        ).conversationClientError(error),
        contains('Fixture Agent'),
      );
      expect(
        ClientApplicationStrings.forPreference(
          'zh',
        ).conversationClientError(error),
        contains('Fixture Agent'),
      );
    },
  );

  test('unknown future values fail safe without exposing their raw values', () {
    final futureStage = ['future', 'private', 'stage'].join('/');
    final error = ClientError.fromJson({
      ..._wireError,
      'code': 'future_private_code',
      'stage': futureStage,
      'recovery': 'future_unsafe_recovery',
      'presentationArgs': const <String, String>{
        'agentLabel': 'Fixture Agent',
        'ignoredFutureArgument': 'must-not-render',
      },
    });
    final policy = ConversationRuntimeResultPolicy.preserveDraft(error);
    final message = ClientApplicationStrings.forPreference(
      'en',
    ).conversationClientError(error);

    expect(policy, isTrue);
    expect(message, isNotEmpty);
    expect(message, isNot(contains('future_private_code')));
    expect(message, isNot(contains(futureStage)));
    expect(message, isNot(contains('future_unsafe_recovery')));
    expect(message, isNot(contains('must-not-render')));
  });
}
