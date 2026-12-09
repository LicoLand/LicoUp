import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/application/controller/client_controller.dart';
import 'package:licoup/src/application/features/agents/acativa/acativa_controller.dart';
import 'package:licoup/src/application/features/agents/contracts/acativa_gateway.dart';
import 'package:licoup/src/contracts/acativa_models.dart';
import 'package:licoup/src/contracts/agent_command_runner.dart';
import 'package:licoup/src/contracts/client_memory_diagnostics.dart';
import 'package:licoup/src/contracts/conversation_native_port.dart';
import 'package:licoup/src/contracts/generated/strategy.g.dart'
    show
        StrategyWorkflowDiagnosticActualKind,
        StrategyWorkflowDiagnosticCode,
        StrategyWorkflowDiagnosticRecovery,
        StrategyWorkflowDiagnosticStage,
        strategyWorkflowMaxDiagnostics;
import 'package:licoup/src/frontend/features/agents/ui/acativa_dialog.dart';
import 'package:licoup/src/frontend/features/agents/ui/assistant_configuration_dialog.dart';
import 'package:licoup/src/frontend/features/agents/ui/messaging/messaging_glass_option_card.dart';
import 'package:licoup/src/frontend/shared/ui/lico_motion.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/platform/native_client/agent_service.dart';

import 'fixtures/acativa/acativa_binding_fixture.dart';
import 'support/fake_conversation_transport.dart';

void main() {
  test('generated workflow diagnostics close fields and scalar bounds', () {
    final failure = AcativaFailure.fromJson({
      'code': 'graph_preflight_rejected',
      'recovery': 'correct_graph_or_bindings_and_retry',
      'diagnostics': [
        {
          'code': 'graph_membership_rejected',
          'stage': 'assistant-workflow/preflight',
          'path': '/bindings/0/valueId',
          'relatedPaths': ['/bindings/0', '/bad~2pointer'],
          'membershipId': 'membership:worker',
          'actual': 1,
          'limit': 2,
          'expected': 'existing_reference',
          'actualKind': 'string',
          'recovery': 'update_binding',
        },
        {
          'code': 'workflow_syntax_invalid',
          'stage': 'assistant-workflow/preflight',
          'path': '/private-workspace-sentinel',
          'membershipId': 'membership:private',
          'recovery': 'update_binding',
          'line': 3,
          'column': 7,
        },
      ],
    });

    final binding = failure.diagnostics.first;
    expect(
      binding.code,
      StrategyWorkflowDiagnosticCode.graphMembershipRejected,
    );
    expect(
      binding.stage,
      StrategyWorkflowDiagnosticStage.assistantWorkflowPreflight,
    );
    expect(binding.path, '/bindings/0/valueId');
    expect(binding.relatedPaths, ['/bindings/0']);
    expect(binding.membershipId, 'membership:worker');
    expect(binding.actualKind.wireName, 'string');
    expect(binding.recovery, StrategyWorkflowDiagnosticRecovery.updateBinding);

    final syntax = failure.diagnostics.last;
    expect(syntax.code, StrategyWorkflowDiagnosticCode.workflowSyntaxInvalid);
    expect(syntax.stage, StrategyWorkflowDiagnosticStage.workflowParse);
    expect(syntax.path, isEmpty);
    expect(syntax.membershipId, isEmpty);
    expect(syntax.recovery, StrategyWorkflowDiagnosticRecovery.unknown);
    expect(syntax.actualKind, StrategyWorkflowDiagnosticActualKind.unknown);
    expect(syntax.line, 3);
    expect(syntax.column, 7);

    final bounded = AcativaFailure.fromJson({
      'code': 'graph_invalid',
      'diagnostics': List.generate(
        strategyWorkflowMaxDiagnostics + 10,
        (_) => {
          'code': 'workflow_invalid',
          'stage': 'workflow/compile',
          'recovery': 'correct_field',
        },
      ),
    });
    expect(bounded.diagnostics, hasLength(strategyWorkflowMaxDiagnostics));
  });

  test('binds import failures to the selected conversation', () async {
    final runner = _StrategyRunner(definitions: const []);
    final controller = AcativaController(gateway: runner);

    await controller.importPackage(
      '/synthetic/strategy.zip',
      conversationId: 'conversation:group',
    );
    expect(runner.actions, [
      'strategy.package.prepare-import',
      'strategy.package.commit-import',
      'strategy.definition.list',
    ]);
    expect(
      runner.strategyRequests
          .where(
            (request) =>
                request['action'] == 'strategy.package.prepare-import' ||
                request['action'] == 'strategy.package.commit-import',
          )
          .map((request) => request['conversationId'])
          .toList(),
      ['conversation:group', 'conversation:group'],
    );
  });

  test('starts with an empty catalog until a package is imported', () async {
    final runner = _StrategyRunner(definitions: const []);
    final controller = AcativaController(gateway: runner);

    await controller.initialize();
    expect(controller.definitions, isEmpty);
    expect(controller.inspection, isNull);
    expect(runner.actions, ['strategy.definition.list']);
  });

  test(
    'delete removes the selected revision and reloads the catalog',
    () async {
      final runner = _StrategyRunner();
      final controller = AcativaController(gateway: runner);

      await controller.initialize();
      final revision = controller.definitions.single.revisionDigest;
      await controller.selectDefinition(revision);
      expect(controller.inspection, isNotNull);

      await controller.deleteDefinition(revision);

      final delete = runner.strategyRequests.firstWhere(
        (request) => request['action'] == 'strategy.definition.delete',
      );
      expect(delete['revisionDigest'], revision);
      expect(controller.definitions, isEmpty);
      expect(controller.inspection, isNull);
    },
  );

  test(
    'renameSlot posts the rename action and refreshes the inspection',
    () async {
      final runner = _StrategyRunner();
      final controller = AcativaController(gateway: runner);

      await controller.initialize();
      final revision = controller.definitions.single.revisionDigest;
      await controller.selectDefinition(revision);

      await controller.renameSlot(revision, 'entry', 'Lead Designer');

      final rename = runner.strategyRequests.firstWhere(
        (request) => request['action'] == 'strategy.definition.rename-slot',
      );
      expect(rename['revisionDigest'], revision);
      expect(rename['slotId'], 'entry');
      expect(rename['title'], 'Lead Designer');
    },
  );

  test(
    'deleteSlot posts the delete action and refreshes the inspection',
    () async {
      final runner = _StrategyRunner();
      final controller = AcativaController(gateway: runner);

      await controller.initialize();
      final revision = controller.definitions.single.revisionDigest;
      await controller.selectDefinition(revision);

      await controller.deleteSlot(revision, 'worker-a');

      final delete = runner.strategyRequests.firstWhere(
        (request) => request['action'] == 'strategy.definition.delete-slot',
      );
      expect(delete['revisionDigest'], revision);
      expect(delete['slotId'], 'worker-a');
    },
  );

  test('loads, binds, and authorizes an immutable Graph', () async {
    final runner = _StrategyRunner();
    final controller = AcativaController(gateway: runner);

    await controller.initialize();
    expect(controller.definitions.single.name, 'Synthetic Graph');
    expect(controller.inspection?.states.map((state) => state.id), [
      'authorize',
      'work',
      'complete',
    ]);

    await controller.saveActorBindings({
      for (final slot in const ['entry', 'worker-a'])
        slot: [
          AcativaBinding(
            slotId: slot,
            valueId: 'codex',
            model: 'gpt-5',
            reasoningEffort: 'high',
          ),
        ],
    });
    expect(runner.actions, contains('strategy.binding.replace'));
    expect(runner.actions, isNot(contains('strategy.binding.update')));
    expect(
      runner.actions,
      containsAll([
        'strategy.authorization.preview',
        'strategy.authorization.grant',
      ]),
    );
    expect(runner.actions, isNot(contains('strategy.runtime.discover')));
    expect(runner.actions, isNot(contains('strategy.run.start')));
  });

  test(
    'leaves authorization pending when no compatible runtime is detected',
    () async {
      final runner = _StrategyRunner(includeRuntime: false);
      final controller = AcativaController(gateway: runner);

      await controller.initialize();
      await controller.saveActorBindings({
        for (final slot in const ['entry', 'worker-a'])
          slot: [AcativaBinding(slotId: slot, valueId: 'codex')],
      });

      expect(controller.inspection?.diagnosticCode, 'binding_incomplete');
      expect(runner.actions, isNot(contains('strategy.authorization.preview')));
      expect(runner.actions, isNot(contains('strategy.authorization.grant')));
    },
  );

  testWidgets('toolbar delete strategy requires confirmation before deleting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runner = _StrategyRunner();
    final agentService = AgentService(
      processIo: runner,
      conversationNativePort: FakeConversationTransport().native,
      persistentStdioRpcEnabled: false,
    );
    final clientController = ClientController(
      memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
      agentService: agentService,
      conversationNativePort: runner,
    );
    clientController.scannedTargets = [_target('codex', callable: true)];
    final bindings = AcativaBindingFixture(clientController);
    addTearDown(() async {
      await bindings.close();
      clientController.dispose();
      await agentService.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAcativaDialog(
                context,
                agents: bindings.agents,
                conversation: bindings.conversation,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Import is a compact upload icon button.
    expect(find.byKey(const Key('acativa-import-button')), findsOneWidget);
    expect(find.byIcon(Icons.file_upload_outlined), findsOneWidget);

    // Delete asks for confirmation before dispatching the delete action.
    await tester.tap(find.byKey(const Key('acativa-delete-button')));
    await tester.pumpAndSettle();
    expect(find.text('删除策略'), findsOneWidget);
    expect(runner.actions, isNot(contains('strategy.definition.delete')));
    await tester.tap(find.byKey(const Key('acativa-delete-confirm')));
    await tester.pumpAndSettle();
    expect(runner.actions, contains('strategy.definition.delete'));
  });

  testWidgets('restores the capsule editor and filters uncallable Agents', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runner = _StrategyRunner();
    final agentService = AgentService(
      processIo: runner,
      conversationNativePort: FakeConversationTransport().native,
      persistentStdioRpcEnabled: false,
    );
    final clientController = ClientController(
      memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
      agentService: agentService,
      conversationNativePort: runner,
    );
    clientController.scannedTargets = [
      _target('codex', callable: true),
      _target('unadapted', callable: false),
    ];
    final bindings = AcativaBindingFixture(clientController);
    addTearDown(() async {
      await bindings.close();
      clientController.dispose();
      await agentService.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAcativaDialog(
                context,
                agents: bindings.agents,
                conversation: bindings.conversation,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('acativa-dialog')), findsOneWidget);
    expect(find.byKey(const Key('acativa-import-button')), findsOneWidget);
    final selector = tester.getRect(
      find.byKey(const Key('acativa-definition')),
    );
    final import = tester.getRect(
      find.byKey(const Key('acativa-import-button')),
    );
    expect(selector.left, lessThan(import.left));
    expect(selector.height, kAcativaToolbarControlHeight);
    expect(import.height, kAcativaToolbarControlHeight);
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.text('Entry'), findsOneWidget);
    expect(find.text('Worker A'), findsOneWidget);
    expect(find.text('Focused acceptance'), findsNothing);
    expect(find.text('Python runtime'), findsNothing);
    expect(find.textContaining('new'), findsNothing);
    expect(find.text('状态机 Graph'), findsNothing);

    await tester.tap(find.byKey(const Key('acativa-workflow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('acativa-workflow-diagram')), findsOneWidget);
    expect(find.byKey(const Key('workflow-node-authorize')), findsOneWidget);
    expect(find.byKey(const Key('workflow-node-work')), findsOneWidget);
    expect(find.byKey(const Key('workflow-node-complete')), findsOneWidget);
    await tester.tap(find.byKey(const Key('acativa-workflow')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('acativa-workflow-diagram')), findsNothing);

    await tester.tap(find.byKey(const Key('acativa-entry-add')));
    await tester.pump(LicoMotion.medium);
    await tester.pump();
    expect(find.byKey(const Key('acativa-entry-option-codex')), findsOneWidget);
    expect(
      find.byKey(const Key('acativa-entry-option-unadapted')),
      findsNothing,
    );
    expect(runner.actions, isNot(contains('strategy.runtime.discover')));
    expect(runner.actions, isNot(contains('strategy.run.start')));
  });

  testWidgets(
    'saved override uses its native display projection and preserves its model ID on save',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const modelId = 'deepseek-v4-flash-vision-exp';
      final runner = _StrategyRunner(
        modelDisplayNames: const {modelId: 'DeepSeek V4 Flash Vision Exp'},
      );
      runner.bindings.addAll({
        'entry:0': {
          'slotId': 'entry',
          'ordinal': 0,
          'valueId': 'claude-code',
          'model': modelId,
          'revision': 1,
        },
        'worker-a:0': {
          'slotId': 'worker-a',
          'ordinal': 0,
          'valueId': 'codex',
          'model': 'gpt-5',
          'revision': 1,
        },
      });
      final agentService = AgentService(
        processIo: runner,
        conversationNativePort: FakeConversationTransport().native,
        persistentStdioRpcEnabled: false,
      );
      final clientController = ClientController(
        memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
        agentService: agentService,
        conversationNativePort: runner,
      );
      // The saved override intentionally does not occur in either selectable
      // catalog. The inspect response supplies its label without adding a choice.
      clientController.scannedTargets = [
        _target('claude-code', callable: true),
        _target('codex', callable: true),
      ];
      final bindings = AcativaBindingFixture(clientController);
      addTearDown(() async {
        await bindings.close();
        clientController.dispose();
        await agentService.dispose();
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: buildLicoTheme(platformBrightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAcativaDialog(
                  context,
                  agents: bindings.agents,
                  conversation: bindings.conversation,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.text('Claude Code · DeepSeek V4 Flash Vision Exp'),
        findsOneWidget,
      );
      expect(find.textContaining(modelId), findsNothing);
      expect(
        (clientController.scannedTargets.first.modelCatalog['models'] as List)
            .cast<Map<String, dynamic>>()
            .map((model) => model['name']),
        isNot(contains(modelId)),
      );
      // Add another route candidate so Save actually persists this slot.
      await tester.tap(find.byKey(const Key('acativa-entry-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('acativa-entry-option-codex')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('acativa-entry-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('main-agent-save')));
      await tester.pumpAndSettle();
      final saved = runner.strategyRequests.lastWhere(
        (request) =>
            request['action'] == 'strategy.binding.replace' &&
            request['slotId'] == 'entry',
      );
      expect((saved['candidates'] as List).first['model'], modelId);
      expect(saved['candidates'], hasLength(2));
      expect(runner.bindings['entry:0']?['model'], modelId);
      expect(
        runner.conversationRequests.where(
          (request) => request['action'] == 'conversation.profile.update',
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('empty catalog asks the user to import a package first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runner = _StrategyRunner(definitions: const []);
    final agentService = AgentService(
      processIo: runner,
      conversationNativePort: FakeConversationTransport().native,
      persistentStdioRpcEnabled: false,
    );
    final clientController = ClientController(
      memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
      agentService: agentService,
      conversationNativePort: runner,
    );
    final bindings = AcativaBindingFixture(clientController);
    addTearDown(() async {
      await bindings.close();
      clientController.dispose();
      await agentService.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAcativaDialog(
                context,
                agents: bindings.agents,
                conversation: bindings.conversation,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('acativa-empty-catalog')), findsOneWidget);
    expect(find.byKey(const Key('acativa-definition')), findsNothing);
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.textContaining('Import a ZIP package first'), findsWidgets);

    await tester.tap(find.byKey(const Key('acativa-empty-catalog')));
    await tester.pumpAndSettle();
    expect(find.byType(MessagingGlassOptionCard), findsOneWidget);
    expect(find.byType(MessagingGlassMenuItem), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNothing);
  });

  testWidgets(
    'Flywheel and Assistant use separate dialogs and Assistant saves its profile',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final runner = _StrategyRunner(definitions: const []);
      final agentService = AgentService(
        processIo: runner,
        conversationNativePort: FakeConversationTransport().native,
        persistentStdioRpcEnabled: false,
      );
      final clientController = ClientController(
        memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
        agentService: agentService,
        conversationNativePort: runner,
      );
      clientController.scannedTargets = [_target('codex', callable: true)];
      final bindings = AcativaBindingFixture(clientController);
      addTearDown(() async {
        await bindings.close();
        clientController.dispose();
        await agentService.dispose();
      });
      await clientController.clientConversationController.initialize();
      await clientController.clientConversationController.selectConversation(
        'conversation:group',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: buildLicoTheme(platformBrightness: Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showAcativaDialog(
                      context,
                      agents: bindings.agents,
                      conversation: bindings.conversation,
                    ),
                    child: const Text('open flywheel'),
                  ),
                  TextButton(
                    onPressed: () => showAssistantConfigurationDialog(
                      context,
                      agents: bindings.agents,
                      conversation: bindings.conversation,
                    ),
                    child: const Text('open assistant'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open flywheel'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('acativa-dialog')), findsOneWidget);
      expect(
        find.byKey(const Key('assistant-configuration-dialog')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('assistant-configuration-agent-card')),
        findsNothing,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open assistant'));
      await tester.pumpAndSettle();

      final dialog = find.byKey(const Key('assistant-configuration-dialog'));
      final agent = find.byKey(const Key('assistant-configuration-agent-card'));
      final model = find.byKey(const Key('assistant-configuration-model-card'));
      final effort = find.byKey(
        const Key('assistant-configuration-settings-card'),
      );
      expect(dialog, findsOneWidget);
      expect(find.byKey(const Key('acativa-dialog')), findsNothing);
      expect(agent, findsOneWidget);
      expect(model, findsOneWidget);
      expect(effort, findsOneWidget);
      expect(
        tester.getTopLeft(agent).dx,
        lessThan(tester.getTopLeft(model).dx),
      );
      expect(
        tester.getTopLeft(model).dx,
        lessThan(tester.getTopLeft(effort).dx),
      );
      await tester.tap(
        find.byKey(const Key('assistant-configuration-effort-codex-high')),
      );
      await tester.tap(find.byKey(const Key('assistant-configuration-save')));
      await tester.pumpAndSettle();

      final update = runner.conversationRequests.lastWhere(
        (request) => request['action'] == 'conversation.profile.update',
      );
      final intent = Map<String, dynamic>.from(update['intent'] as Map);
      expect(intent['preferredModel'], 'gpt-5');
      expect(intent['preferredReasoningEffort'], 'high');
      expect(
        find.byKey(const Key('assistant-configuration-dialog')),
        findsNothing,
      );
      await tester.runAsync(() async {
        await bindings.close();
        await clientController.close();
      });
    },
  );

  testWidgets('glass strategy selector can open and choose a definition', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final runner = _StrategyRunner(
      definitions: [
        _StrategyRunner.summary,
        {
          'definitionId': 'imported-other',
          'name': 'Imported Other',
          'version': '2.0.0',
          'revisionDigest': 'revision-b',
          'semanticsDigest': 'semantics-b',
        },
      ],
    );
    final agentService = AgentService(
      processIo: runner,
      conversationNativePort: FakeConversationTransport().native,
      persistentStdioRpcEnabled: false,
    );
    final clientController = ClientController(
      memoryDiagnosticSink: const NoopClientMemoryDiagnosticSink(),
      agentService: agentService,
      conversationNativePort: runner,
    );
    final bindings = AcativaBindingFixture(clientController);
    addTearDown(() async {
      await bindings.close();
      clientController.dispose();
      await agentService.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAcativaDialog(
                context,
                agents: bindings.agents,
                conversation: bindings.conversation,
                initialRevision: 'revision-b',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.text('Imported Other · 2.0.0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('acativa-definition')));
    await tester.pumpAndSettle();

    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.byType(MessagingGlassOptionCard), findsOneWidget);
    expect(find.text('Synthetic Graph · 1.0.0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('acativa-option-revision')));
    await tester.pumpAndSettle();

    expect(find.byType(MessagingGlassOptionCard), findsNothing);
    expect(find.text('Synthetic Graph · 1.0.0'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNothing);
  });

  test('falls back when the selected revision leaves the catalog', () async {
    final runner = _StrategyRunner(
      definitions: [
        _StrategyRunner.summary,
        {
          'definitionId': 'imported-other',
          'name': 'Imported Other',
          'version': '2.0.0',
          'revisionDigest': 'revision-b',
          'semanticsDigest': 'semantics-b',
        },
      ],
    );
    final controller = AcativaController(gateway: runner);

    await controller.initialize();
    expect(controller.selectedRevision, 'revision');

    runner.definitions.removeAt(0);
    await controller.refresh();
    expect(controller.selectedRevision, 'revision-b');
    expect(controller.error, isEmpty);

    runner.definitions.clear();
    await controller.refresh();
    expect(controller.selectedRevision, isEmpty);
    expect(controller.inspection, isNull);
    expect(controller.error, isEmpty);
  });
}

final class _StrategyRunner
    implements
        AgentCommandRunner,
        AcativaGateway,
        ClientConversationNativePort {
  _StrategyRunner({
    this.includeRuntime = true,
    this.modelDisplayNames = const {},
    List<Map<String, dynamic>>? definitions,
  }) : definitions = List<Map<String, dynamic>>.from(
         definitions ?? [_StrategyRunner.summary],
       );

  final bool includeRuntime;
  final Map<String, String> modelDisplayNames;
  final List<Map<String, dynamic>> definitions;
  final List<String> actions = [];
  final List<Map<String, dynamic>> strategyRequests = [];
  final List<Map<String, dynamic>> conversationRequests = [];
  final Map<String, Map<String, dynamic>> bindings = {};
  bool authorized = false;

  @override
  Future<Object?> execute(Map<String, dynamic> request) async {
    final output = await runCliWithStdin(const [
      'strategy',
      'execute',
      '--stdin-json',
      'true',
    ], jsonEncode(request));
    return output['result'];
  }

  @override
  Future<Map<String, dynamic>> runCliWithStdin(
    List<String> args,
    String stdinText,
  ) async {
    expectSync(args, ['strategy', 'execute', '--stdin-json', 'true']);
    final request = jsonDecode(stdinText) as Map<String, dynamic>;
    final action = request['action'] as String;
    actions.add(action);
    strategyRequests.add(Map<String, dynamic>.from(request));
    final Object result = switch (action) {
      'strategy.package.prepare-import' => {
        'preparationId': 'prep-1',
        'revisionDigest': _StrategyRunner.summary['revisionDigest'],
      },
      'strategy.package.commit-import' => _StrategyRunner.summary,
      'strategy.definition.list' => definitions,
      'strategy.definition.delete' => _delete(request),
      'strategy.definition.rename-slot' => <String, dynamic>{'ok': true},
      'strategy.definition.delete-slot' => <String, dynamic>{'ok': true},
      'strategy.definition.inspect' => _inspection(),
      'strategy.binding.update' => _bind(request),
      'strategy.binding.replace' => _replace(request),
      'strategy.binding.remove' => _remove(request),
      'strategy.authorization.preview' => {
        'authorizationDigest': List.filled(64, 'a').join(),
      },
      'strategy.authorization.grant' => _authorize(),
      _ => throw StateError('unexpected action $action'),
    };
    return {'ok': true, 'result': result};
  }

  @override
  Future<Map<String, dynamic>> executeClientConversation(
    ClientConversationCommand command,
  ) async {
    final request = command.payload;
    conversationRequests.add(request);
    return {'ok': true, 'result': _conversationResult(request)};
  }

  Object _conversationResult(Map<String, dynamic> request) {
    return switch (request['action']) {
      'conversation.list' => [_conversationSummary],
      'conversation.get' => _conversation,
      'conversation.events.page' => {
        'events': <Map<String, dynamic>>[],
        'nextCursor': null,
        'totalCount': 0,
      },
      'conversation.profile.get' => <String, dynamic>{
        'revision': 0,
        'requiredCapabilities': <String>[],
        'preferredCapabilities': <String>[],
        'skillReferences': <String>[],
        'preferredModel': 'gpt-5',
        'preferredReasoningEffort': 'medium',
      },
      'conversation.profile.update' => <String, dynamic>{
        'profile': request['intent'],
      },
      _ => <String, dynamic>{},
    };
  }

  List<Map<String, dynamic>> _replace(Map<String, dynamic> request) {
    authorized = false;
    final slotId = request['slotId'] as String;
    final candidates = (request['candidates'] as List<dynamic>? ?? const [])
        .whereType<Map<dynamic, dynamic>>()
        .toList(growable: false);
    bindings.removeWhere((key, _) => key.startsWith('$slotId:'));
    final stored = <Map<String, dynamic>>[];
    for (var ordinal = 0; ordinal < candidates.length; ordinal += 1) {
      final candidate = candidates[ordinal];
      final binding = <String, dynamic>{
        'slotId': slotId,
        'ordinal': ordinal,
        'valueId': candidate['valueId'],
        'model': candidate['model'] ?? '',
        'reasoningEffort': candidate['reasoningEffort'] ?? '',
        'revision': 1,
      };
      bindings['$slotId:$ordinal'] = binding;
      stored.add(binding);
    }
    return stored;
  }

  Map<String, dynamic> _delete(Map<String, dynamic> request) {
    final revision = (request['revisionDigest'] as String? ?? '').trim();
    definitions.removeWhere(
      (definition) => definition['revisionDigest'] == revision,
    );
    return {
      'ok': true,
      'deletedRevision': revision,
      'definitions': definitions,
    };
  }

  Map<String, dynamic> _bind(Map<String, dynamic> request) {
    authorized = false;
    final binding = <String, dynamic>{
      'slotId': request['slotId'],
      'ordinal': 0,
      'valueId': request['valueId'],
      'model': request['model'],
      'reasoningEffort': request['reasoningEffort'],
      'revision': 1,
    };
    bindings['${request['slotId']}:0'] = binding;
    return binding;
  }

  Map<String, dynamic> _remove(Map<String, dynamic> request) {
    bindings.remove(request['slotId']);
    authorized = false;
    return {'removed': true};
  }

  Map<String, dynamic> _authorize() {
    authorized = true;
    return {'active': true};
  }

  Map<String, dynamic> _inspection() => {
    'modelDisplayNames': modelDisplayNames,
    'projection': {
      'schema': 'licoup.adaptive-flywheel.state.v1',
      'definition': _StrategyRunner.summary,
      'status': authorized ? 'pending' : 'authorization-required',
      'currentStates': <String>[],
      'neighborStates': <String>[],
      'allowedOperations': [
        'strategy.definition.inspect',
        'strategy.binding.replace',
        'strategy.binding.remove',
        if (_allBindingsComplete && !authorized) 'strategy.authorization.grant',
      ],
      'bindings': [
        ...bindings.values,
        if (includeRuntime)
          {
            'slotId': 'python',
            'valueId': 'runtime-python-fixture',
            'revision': 1,
          },
      ],
      if (!_allBindingsComplete) 'diagnostic': {'code': 'binding_incomplete'},
      'historyCount': 0,
    },
    'workflow': {
      'initial': 'authorize',
      'actorSlots': [
        {
          'id': 'entry',
          'kind': 'actor',
          'label': 'Entry',
          'required': true,
          'entry': true,
        },
        {
          'id': 'worker-a',
          'kind': 'actor',
          'label': 'Worker A',
          'required': true,
        },
        {
          'id': 'python',
          'kind': 'runtime',
          'label': 'Python runtime',
          'required': true,
        },
      ],
      'states': [
        {'id': 'authorize', 'kind': 'authorization', 'label': 'Authorize'},
        {'id': 'work', 'kind': 'actor', 'label': 'Work'},
        {'id': 'complete', 'kind': 'succeed', 'label': 'Complete'},
      ],
      'transitions': [
        {'from': 'authorize', 'to': 'work', 'event': 'success'},
        {'from': 'work', 'to': 'complete', 'event': 'success'},
      ],
    },
  };

  bool get _allActorsBound => const [
    'entry',
    'worker-a',
  ].every((slot) => bindings.keys.any((key) => key.startsWith('$slot:')));

  bool get _allBindingsComplete => _allActorsBound && includeRuntime;

  static const summary = <String, dynamic>{
    'definitionId': 'synthetic-entry-worker',
    'name': 'Synthetic Graph',
    'version': '1.0.0',
    'revisionDigest': 'revision',
    'semanticsDigest': 'semantics',
  };

  @override
  Future<Map<String, dynamic>> runCli(List<String> args) =>
      throw UnimplementedError();

  @override
  Stream<Map<String, dynamic>> streamCliJsonLines(List<String> args) =>
      const Stream.empty();

  @override
  Stream<Map<String, dynamic>> streamCliJsonLinesWithStdin(
    List<String> args,
    String stdinText,
  ) => const Stream.empty();
}

const _conversationSummary = <String, dynamic>{
  'id': 'conversation:group',
  'title': 'Synthetic group',
  'archived': false,
  'pinned': true,
  'isGroup': true,
  'revision': 2,
  'updatedAtUnixMs': 2,
  'membershipCount': 2,
  'eventCount': 0,
};

const _conversation = <String, dynamic>{
  'id': 'conversation:group',
  'title': 'Synthetic group',
  'archived': false,
  'pinned': true,
  'isGroup': true,
  'assistantMembershipId': 'membership:codex',
  'revision': 2,
  'createdAtUnixMs': 1,
  'updatedAtUnixMs': 2,
  'eventCount': 0,
  'memberships': <Map<String, dynamic>>[
    {
      'id': 'membership:owner',
      'conversationId': 'conversation:group',
      'principal': {
        'id': 'human:local',
        'kind': 'human',
        'displayName': 'Local User',
        'createdAtUnixMs': 1,
      },
      'access': 'owner',
      'status': 'active',
      'joinedAtUnixMs': 1,
    },
    {
      'id': 'membership:codex',
      'conversationId': 'conversation:group',
      'principal': {
        'id': 'agent:codex',
        'kind': 'agent',
        'displayName': 'Codex',
        'agentId': 'codex',
        'createdAtUnixMs': 1,
      },
      'access': 'member',
      'status': 'active',
      'joinedAtUnixMs': 1,
    },
  ],
};

TargetCandidate _target(String id, {required bool callable}) {
  return TargetCandidate(
    target: id,
    label: id == 'codex' ? 'Codex' : 'Unadapted',
    kind: 'cli',
    status: 'detected',
    configured: true,
    confidence: 1,
    binaryPath: callable ? '/synthetic/bin/$id' : null,
    adapterStatus: callable ? 'implemented' : 'unsupported',
    adapterCapabilities: {
      'conversationDriver': callable ? 'implemented' : 'unsupported',
    },
    modelCatalog: const {
      'models': [
        {
          'name': 'gpt-5',
          'displayName': 'GPT-5',
          'reasoningEfforts': ['medium', 'high'],
        },
      ],
    },
  );
}
