import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:licoup/src/application/features/settings/controller/optional_collaboration_controller.dart';
import 'package:licoup/src/contracts/optional_collaboration_gateway.dart';
import 'package:licoup/src/contracts/optional_collaboration_models.dart';
import 'package:licoup/src/contracts/optional_collaboration_local_server_models.dart';
import 'package:licoup/src/contracts/optional_collaboration_workflow_models.dart';
import 'package:licoup/src/frontend/binding/projection_builder.dart';
import 'package:licoup/src/frontend/features/plugin_management/ui/optional_collaboration_settings.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/presentation/plugin_management/plugin_management_projection.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/plugin_management_renderer_binding_fixture.dart';
import 'support/optional_collaboration_test_fixtures.dart';

part 'fixtures/optional_collaboration_settings_gateway.dart';

const _digest =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
const _workflowPlanDigest =
    'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';
const _workflowFileDigest =
    'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee';
const _workflowRegistrationDigest =
    'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff';
const _deploymentId = '00000000-0000-4000-8000-000000000020';

void main() {
  testWidgets(
    'settings stays inert until status and catalog buttons are clicked',
    (tester) async {
      final gateway = _WidgetGateway(statusState: _installedState);
      final controller = OptionalCollaborationController(gateway: gateway);
      addTearDown(controller.dispose);
      await _pumpSettings(tester, controller);

      expect(gateway.calls, isEmpty);
      expect(find.text('Optional Collaboration'), findsOneWidget);
      expect(
        find.textContaining('Disabled, unqueried, and unloaded'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('collaboration-deployment-workflow-section')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('collaboration-mcp-install-workflow-section')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('collaboration-load-status')));
      await tester.pumpAndSettle();
      expect(gateway.calls, ['status']);
      expect(find.textContaining('Catalog: not loaded'), findsOneWidget);
      expect(find.textContaining(_digest), findsWidgets);
      expect(
        find.byKey(const Key('collaboration-deployment-workflow-section')),
        findsNothing,
      );

      final catalogButton = find.byKey(const Key('collaboration-load-catalog'));
      await tester.ensureVisible(catalogButton);
      await tester.tap(catalogButton);
      await tester.pumpAndSettle();

      expect(gateway.calls, ['status', 'catalog']);
      expect(
        find.byKey(const Key('collaboration-deployment-workflow-section')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('collaboration-mcp-install-workflow-section')),
        findsOneWidget,
      );
      expect(find.text('Local LicoUp assembly'), findsOneWidget);
      expect(find.textContaining('result awaits deployment'), findsOneWidget);
      expect(find.text('Server Core'), findsOneWidget);
      expect(find.text('Selected MCP'), findsOneWidget);
    },
  );

  testWidgets(
    'plan review displays source ref and binds apply to shown digest',
    (tester) async {
      final gateway = _WidgetGateway(statusState: _enabledState);
      final controller = OptionalCollaborationController(gateway: gateway);
      addTearDown(controller.dispose);
      await _pumpSettings(tester, controller);

      await tester.tap(find.byKey(const Key('collaboration-load-status')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('collaboration-github-url')),
        'https://github.com/example/collaboration-plugin',
      );
      await tester.enterText(
        find.byKey(const Key('collaboration-git-ref')),
        optionalCollaborationTestCommit,
      );
      final planConfirmation = find.byKey(
        const Key('collaboration-confirm-install-plan-download'),
      );
      await tester.ensureVisible(planConfirmation);
      await tester.tap(planConfirmation);
      await tester.pump();
      final planButton = find.byKey(const Key('collaboration-plan-install'));
      await tester.ensureVisible(planButton);
      await tester.tap(planButton);
      await tester.pumpAndSettle();

      expect(gateway.calls, ['status', 'plan']);
      expect(
        find.text('https://github.com/example/collaboration-plugin.git'),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('collaboration-plan-source-ref')),
        findsOneWidget,
      );
      expect(find.text(optionalCollaborationTestCommit), findsWidgets);
      expect(find.text(_digest), findsOneWidget);

      final applyFinder = find.byKey(const Key('collaboration-apply-install'));
      expect(tester.widget<FilledButton>(applyFinder).onPressed, isNull);
      final confirmation = find.byKey(
        const Key('collaboration-confirm-install'),
      );
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pump();
      expect(tester.widget<FilledButton>(applyFinder).onPressed, isNotNull);

      await tester.ensureVisible(applyFinder);
      await tester.tap(applyFinder);
      await tester.pumpAndSettle();
      expect(gateway.appliedDigest, _digest);
      expect(gateway.calls, ['status', 'plan', 'apply']);
      expect(gateway.calls, isNot(contains('catalog')));
    },
  );

  testWidgets(
    'runner trust import binds key source identity and exact fingerprint',
    (tester) async {
      final gateway = _WidgetGateway(statusState: _enabledWithoutTrustState);
      final controller = OptionalCollaborationController(gateway: gateway);
      addTearDown(controller.dispose);
      await _pumpSettings(tester, controller);

      await tester.tap(find.byKey(const Key('collaboration-load-status')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('collaboration-runner-trust-key-id')),
        optionalCollaborationTestRunnerKeyId,
      );
      await tester.enterText(
        find.byKey(
          const Key('collaboration-runner-trust-public-key-base64url'),
        ),
        optionalCollaborationTestRunnerPublicKey,
      );
      await tester.enterText(
        find.byKey(
          const Key('collaboration-runner-trust-source-repository-url'),
        ),
        optionalCollaborationTestRunnerRepository,
      );
      await tester.enterText(
        find.byKey(const Key('collaboration-runner-trust-fingerprint-sha256')),
        optionalCollaborationTestRunnerFingerprint,
      );

      final importButton = find.byKey(
        const Key('collaboration-runner-trust-import'),
      );
      expect(tester.widget<FilledButton>(importButton).onPressed, isNull);
      final importConfirmation = find.byKey(
        const Key('collaboration-runner-trust-confirm'),
      );
      await tester.ensureVisible(importConfirmation);
      await tester.tap(importConfirmation);
      await tester.pump();
      expect(tester.widget<FilledButton>(importButton).onPressed, isNotNull);
      await tester.ensureVisible(importButton);
      await tester.tap(importButton);
      await tester.pumpAndSettle();

      expect(gateway.calls, ['status', 'trust-import:true']);
      expect(
        gateway.importedRunnerIdentity,
        optionalCollaborationOfficialRunnerIdentity,
      );
      expect(
        gateway.importedSourceRepository,
        optionalCollaborationTestRunnerRepository,
      );
      expect(
        find.text(optionalCollaborationTestRunnerFingerprint),
        findsWidgets,
      );
      expect(
        find.byKey(const Key('collaboration-runner-trust-remove-confirm')),
        findsOneWidget,
      );

      final removeConfirmation = find.byKey(
        const Key('collaboration-runner-trust-remove-confirm'),
      );
      await tester.ensureVisible(removeConfirmation);
      await tester.tap(removeConfirmation);
      await tester.pump();
      final removeButton = find.byKey(
        const Key('collaboration-runner-trust-remove'),
      );
      expect(tester.widget<OutlinedButton>(removeButton).onPressed, isNotNull);
      await tester.ensureVisible(removeButton);
      await tester.tap(removeButton);
      await tester.pumpAndSettle();

      expect(gateway.calls, [
        'status',
        'trust-import:true',
        'trust-remove:true',
      ]);
      expect(
        find.byKey(const Key('collaboration-runner-trust-remove-confirm')),
        findsNothing,
      );
    },
  );

  testWidgets('local deployment exposes exact plan apply and cancel controls', (
    tester,
  ) async {
    final gateway = _WidgetGateway(statusState: _installedState);
    final controller = OptionalCollaborationController(gateway: gateway);
    addTearDown(controller.dispose);
    await _pumpSettings(tester, controller);
    await _loadCatalog(tester);

    final choice = find.byKey(
      const Key('collaboration-local-choice-server-core'),
    );
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.enterText(
      find.byKey(const Key('collaboration-local-destination')),
      '/test-data/licoup-local',
    );
    final planButton = find.byKey(const Key('collaboration-local-plan'));
    await tester.ensureVisible(planButton);
    await tester.tap(planButton);
    await tester.pumpAndSettle();

    expect(gateway.calls, ['status', 'catalog', 'local-plan']);
    expect(
      find.byKey(const Key('collaboration-local-plan-review')),
      findsOneWidget,
    );
    expect(find.text(_workflowPlanDigest), findsOneWidget);
    expect(find.text(_digest), findsWidgets);
    expect(
      find.textContaining('/test-data/licoup-local/server'),
      findsOneWidget,
    );
    final apply = find.byKey(const Key('collaboration-local-apply'));
    final cancel = find.byKey(const Key('collaboration-local-cancel'));
    expect(tester.widget<FilledButton>(apply).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(cancel).onPressed, isNull);

    final confirmation = find.byKey(const Key('collaboration-local-confirm'));
    await tester.ensureVisible(confirmation);
    await tester.tap(confirmation);
    await tester.pump();
    expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
    expect(tester.widget<OutlinedButton>(cancel).onPressed, isNotNull);

    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(gateway.calls, ['status', 'catalog', 'local-plan', 'cancel:true']);
    expect(
      find.byKey(const Key('collaboration-local-plan-review')),
      findsNothing,
    );
  });

  testWidgets(
    'local assembly remains stopped and lifecycle actions require approval',
    (tester) async {
      final gateway = _WidgetGateway(statusState: _installedState);
      final controller = OptionalCollaborationController(gateway: gateway);
      addTearDown(controller.dispose);
      await _pumpSettings(tester, controller);
      await _loadCatalog(tester);
      await tester.tap(
        find.byKey(const Key('collaboration-local-choice-server-core')),
      );
      await tester.enterText(
        find.byKey(const Key('collaboration-local-destination')),
        '/test-data/licoup-local',
      );
      final planButton = find.byKey(const Key('collaboration-local-plan'));
      await tester.ensureVisible(planButton);
      await tester.tap(planButton);
      await tester.pumpAndSettle();
      final planConfirmation = find.byKey(
        const Key('collaboration-local-confirm'),
      );
      await tester.ensureVisible(planConfirmation);
      await tester.tap(planConfirmation);
      await tester.pump();
      final apply = find.byKey(const Key('collaboration-local-apply'));
      await tester.ensureVisible(apply);
      await tester.tap(apply);
      await tester.pumpAndSettle();

      expect(
        find.byKey(Key('collaboration-local-server-$_deploymentId')),
        findsOneWidget,
      );
      expect(find.text('assembled-awaiting-deployment'), findsOneWidget);
      expect(find.text('digest-bound-licoup-server-runner-v1'), findsOneWidget);
      final start = find.byKey(
        Key('collaboration-local-server-start-$_deploymentId'),
      );
      expect(tester.widget<FilledButton>(start).onPressed, isNull);
      final confirmation = find.byKey(
        Key('collaboration-local-server-confirm-$_deploymentId'),
      );
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pump();
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();

      final stop = find.byKey(
        Key('collaboration-local-server-stop-$_deploymentId'),
      );
      expect(stop, findsOneWidget);
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pump();
      await tester.ensureVisible(stop);
      await tester.tap(stop);
      await tester.pumpAndSettle();

      final uninstall = find.byKey(
        Key('collaboration-local-server-uninstall-$_deploymentId'),
      );
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pump();
      await tester.ensureVisible(uninstall);
      await tester.tap(uninstall);
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('collaboration-local-server-$_deploymentId')),
        findsNothing,
      );
      expect(
        gateway.calls,
        containsAll(['server-start', 'server-stop', 'server-uninstall']),
      );
    },
  );

  testWidgets(
    'MCP flow binds local agent paths and applies only after confirmation',
    (tester) async {
      final gateway = _WidgetGateway(statusState: _installedState);
      final controller = OptionalCollaborationController(gateway: gateway);
      addTearDown(controller.dispose);
      await _pumpSettings(tester, controller);
      await _loadCatalog(tester);
      expect(
        find.textContaining(
          'ACP injection and outbound bridging remain disabled',
        ),
        findsOneWidget,
      );

      final choice = find.byKey(
        const Key('collaboration-mcp-choice-selected-mcp'),
      );
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.enterText(
        find.byKey(const Key('collaboration-mcp-agent-id-0')),
        'copilot',
      );
      await tester.enterText(
        find.byKey(const Key('collaboration-mcp-install-destination-0')),
        '/test-data/licoup-mcp',
      );
      final planButton = find.byKey(const Key('collaboration-mcp-plan'));
      await tester.ensureVisible(planButton);
      await tester.tap(planButton);
      await tester.pumpAndSettle();

      expect(gateway.calls, ['status', 'catalog', 'mcp-plan']);
      expect(
        find.byKey(const Key('collaboration-mcp-plan-review')),
        findsOneWidget,
      );
      expect(
        find.textContaining('/test-data/licoup-mcp/selected-mcp'),
        findsOneWidget,
      );
      expect(find.textContaining('uploaded file'), findsNothing);
      final apply = find.byKey(const Key('collaboration-mcp-apply'));
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);

      final confirmation = find.byKey(const Key('collaboration-mcp-confirm'));
      await tester.ensureVisible(confirmation);
      await tester.tap(confirmation);
      await tester.pump();
      await tester.ensureVisible(apply);
      await tester.tap(apply);
      await tester.pumpAndSettle();

      expect(gateway.calls, [
        'status',
        'catalog',
        'mcp-plan',
        'mcp-apply:true',
      ]);
      expect(
        find.byKey(const Key('collaboration-mcp-plan-review')),
        findsNothing,
      );
    },
  );
}

Future<void> _loadCatalog(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('collaboration-load-status')));
  await tester.pumpAndSettle();
  final catalogButton = find.byKey(const Key('collaboration-load-catalog'));
  await tester.ensureVisible(catalogButton);
  await tester.tap(catalogButton);
  await tester.pumpAndSettle();
}

Future<void> _pumpSettings(
  WidgetTester tester,
  OptionalCollaborationController controller,
) async {
  final feature = PluginManagementRendererBindingFixture(controller);
  addTearDown(feature.dispose);
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: LicoStrings.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: 900,
            child:
                ProjectionBuilder<
                  PluginManagementProjection,
                  PluginManagementProjection
                >(
                  source: feature.binding.projection,
                  select: (projection) => projection,
                  builder: (context, projection) =>
                      OptionalCollaborationSettings(
                        binding: feature.binding,
                        projection: projection.collaboration,
                      ),
                ),
          ),
        ),
      ),
    ),
  );
}
