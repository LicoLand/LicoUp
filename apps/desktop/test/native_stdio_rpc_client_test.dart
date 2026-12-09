import 'dart:async';
import 'dart:io';

import 'package:licoup/src/platform/native_client/agent_service_stdio_rpc.dart';
import 'package:licoup/src/platform/native_client/native_cli_ports.dart';
import 'package:licoup/src/contracts/conversation_execution.dart';
import 'package:licoup/src/platform/native_client/native_conversation_port.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stdio_transport_flow_control/transport_fixture.dart';

void main() {
  test(
    'stdio RPC rejects invalid arguments before resolving a process',
    () async {
      final context = _FakeProcessContext();
      final client = NativeStdioRpcClient(processContext: context);
      addTearDown(client.dispose);

      await expectLater(
        client.execute(const []),
        throwsA(
          isA<LicoClientRpcException>().having(
            (error) => error.code,
            'code',
            'invalid_request',
          ),
        ),
      );
      expect(context.resolveCount, 0);
      expect(context.startCount, 0);
    },
  );

  test(
    'large JSON replies decode without capturing the live process',
    () async {
      final value = 'x' * (512 * 1024);
      final client = NativeStdioRpcClient(
        processContext: SyntheticProcessContext(
          (request) => request.reply({'fixture': value}),
        ),
      );
      addTearDown(client.dispose);
      expect(await client.executeStructured('state.get', {}), {
        'fixture': value,
      });
    },
  );

  test('stdio RPC redacts process setup failures', () async {
    final context = _FakeProcessContext(failSetup: true);
    final client = NativeStdioRpcClient(processContext: context);
    addTearDown(client.dispose);

    Object? caught;
    try {
      await client.execute(const ['state', 'get']);
    } on Object catch (error) {
      caught = error;
    }

    expect(caught, isA<LicoClientRpcException>());
    expect((caught! as LicoClientRpcException).code, 'setup_failed');
    expect(caught.toString(), isNot(contains('setup-detail')));
    expect(context.startCount, 0);
  });

  test(
    'concurrent streams and reversed replies share a peer without crossing observers',
    () async {
      final received = <SyntheticNativeRequest>[];
      final ready = Completer<void>();
      final context = SyntheticProcessContext((request) {
        received.add(request);
        if (received.length == 3) ready.complete();
      });
      final client = NativeStdioRpcClient(processContext: context);
      addTearDown(client.dispose);
      final a = client.streamConversation({'agent': 'first'}).toList();
      final b = client.streamConversation({'agent': 'second'}).toList();
      final ping = client.executeStructured('rpc.ping', {});
      await ready.future;
      final first = received.singleWhere((r) => r.params['agent'] == 'first');
      final second = received.singleWhere((r) => r.params['agent'] == 'second');
      final control = received.singleWhere((r) => r.method == 'rpc.ping');
      second.notify(1, {'event': 'agent.chunk', 'text': 'second'});
      control.reply({'ok': true});
      expect(await ping, {'ok': true});
      first.notify(1, {'event': 'agent.chunk', 'text': 'first'});
      second.reply({'value': 2});
      first.reply({'value': 1});
      expect(await a, [
        {'event': 'agent.chunk', 'text': 'first'},
        {'event': 'done', 'value': 1},
      ]);
      expect(await b, [
        {'event': 'agent.chunk', 'text': 'second'},
        {'event': 'done', 'value': 2},
      ]);
      expect(context.startCount, 1);
      expect(received.map((r) => r.id).toSet(), hasLength(3));
    },
  );

  test(
    'cancelling an idle semantic execution watch detaches its exact integer id',
    () async {
      final ready = Completer<void>();
      late SyntheticNativeRequest watch;
      const scope = ConversationExecutionReference(
        turnHandle: 'turn',
        conversationId: 'chat',
        membershipId: 'member',
      );
      final context = SyntheticProcessContext((request) {
        if (request.method == 'agent.conversation.execution') {
          watch = request;
          ready.complete();
        } else {
          expect(request.method, 'agent.conversation.execution.detach');
          expect(request.params, {...scope.toJson(), 'requestId': watch.id});
          expect(request.id, isNot(watch.id));
          request.reply({'detached': true});
          watch.reply({'detached': true});
        }
      });
      final client = NativeStdioRpcClient(processContext: context);
      addTearDown(client.dispose);
      final port = StdioConversationNativePort(
        transport: client,
        desktopRuntime: true,
      );
      final watching = port
          .execution(scope)
          .listen((_) => fail('No events were sent.'));
      await ready.future;
      await watching.cancel();
      expect(context.startCount, 1);
    },
  );

  test('stream domain error preserves typed recovery after progress', () async {
    final client = NativeStdioRpcClient(
      processContext: SyntheticProcessContext((request) {
        request.notify(1, {'event': 'agent.chunk'});
        request.error({
          'code': 'stream_protocol_failed',
          'stage': 'conversation/stream_receive',
          'component': 'stdio_rpc',
          'retryable': true,
          'recovery': 'preserve_draft_and_retry',
          'presentationArgs': {'sequence': '2'},
        });
      }),
    );
    addTearDown(client.dispose);
    final events = await client.streamConversation({
      'agent': 'fixture',
    }).toList();
    expect(events.first, {'event': 'agent.chunk'});
    expect(events.last, {
      'ok': false,
      'event': 'done',
      'error': {
        'code': 'stream_protocol_failed',
        'stage': 'conversation/stream_receive',
        'component': 'stdio_rpc',
        'retryable': true,
        'recovery': 'preserve_draft_and_retry',
        'presentationArgs': {'sequence': '2'},
      },
    });
  });
}

class _FakeProcessContext implements NativeCliProcessContext {
  _FakeProcessContext({this.failSetup = false});

  final bool failSetup;
  var resolveCount = 0;
  var startCount = 0;

  @override
  Duration get requestTimeout => const Duration(seconds: 1);

  @override
  Future<Map<String, String>?> buildEnvironment() async {
    if (failSetup) {
      throw StateError('setup-detail');
    }
    return null;
  }

  @override
  Future<File?> resolveCliBinary() async {
    resolveCount += 1;
    return null;
  }

  @override
  Future<Process> startProcess(
    String executable,
    List<String> arguments,
    Map<String, String>? environment, {
    ProcessStartMode mode = ProcessStartMode.normal,
  }) async {
    startCount += 1;
    throw StateError('unexpected process start');
  }
}
