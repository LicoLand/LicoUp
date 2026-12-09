import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/frontend/features/agents/ui/agent_conversation_composer_capsules.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/messaging_desktop_tokens.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

void _useComposerPopoverViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _capsuleHost(Widget capsule, {bool dark = true, Locale? locale}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: LicoStrings.supportedLocales,
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    theme: buildLicoTheme(
      platformBrightness: dark ? Brightness.dark : Brightness.light,
    ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(padding: const EdgeInsets.all(24), child: capsule),
      ),
    ),
  );
}

void main() {
  test('workspace path shortening uses the injected environment home only', () {
    expect(
      shortenComposerWorkspacePath(
        '/workspace/alice/projects/licoup',
        homeDirectory: '/workspace/alice',
      ),
      '~/projects/licoup',
    );
    expect(
      shortenComposerWorkspacePath(
        '/workspace/bob/projects/licoup',
        homeDirectory: '/workspace/alice',
      ),
      '/workspace/bob/projects/licoup',
    );
  });

  test('shortenComposerModelName keeps short ids intact', () {
    expect(shortenComposerModelName('gpt-5.4-mini'), 'gpt-5.4-mini');
  });

  test('shortenComposerModelName uses the trailing segment after slash', () {
    expect(shortenComposerModelName('providers/openai/gpt-5.5'), 'gpt-5.5');
  });

  test('shortenComposerModelName middle-ellipsizes long ids', () {
    expect(
      shortenComposerModelName('a-very-long-model-name-for-testing'),
      'a-very-long-model-name-fo…',
    );
  });

  test('composeRuntimeCapsuleLabel joins model effort and Fast', () {
    expect(
      composeRuntimeCapsuleLabel(model: 'gpt-5.6-sol', effort: 'Medium'),
      'gpt-5.6-sol · Medium',
    );
    expect(
      composeRuntimeCapsuleLabel(
        model: 'gpt-5.6-sol',
        effort: 'High',
        fast: true,
      ),
      'gpt-5.6-sol · High · Fast',
    );
    expect(
      composeRuntimeCapsuleLabel(model: 'gpt-5.6-sol', effort: '', fast: false),
      'gpt-5.6-sol',
    );
  });

  test('formatComposerReasoningEffortLabel title-cases effort tokens', () {
    expect(formatComposerReasoningEffortLabel('high'), 'High');
  });

  group('runtime selector popover', () {
    testWidgets('model rows are visible directly and report selection', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      String? selected;
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['gpt-5.4-mini', 'gpt-5.5'],
            selectedModel: 'gpt-5.4-mini',
            defaultModel: '',
            enabled: true,
            onModelChanged: (value) => selected = value,
            reasoningEffortOptions: const [],
            selectedReasoningEffort: '',
            onReasoningEffortChanged: null,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('conversation-runtime-selector-panel')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('conversation-runtime-model-search')),
        findsOneWidget,
      );
      expect(find.text('gpt-5.5'), findsOneWidget);
      await tester.tap(find.text('gpt-5.5'));
      await tester.pumpAndSettle();
      expect(selected, 'gpt-5.5');
    });

    testWidgets('search field filters the model list', (tester) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['gpt-5.4-mini', 'gpt-5.5', 'kimi-k2'],
            selectedModel: 'gpt-5.4-mini',
            defaultModel: '',
            enabled: true,
            onModelChanged: (_) {},
            reasoningEffortOptions: const [],
            selectedReasoningEffort: '',
            onReasoningEffortChanged: null,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();

      final list = find.byKey(const Key('conversation-runtime-model-list'));
      await tester.enterText(
        find.byKey(const Key('conversation-runtime-model-search')),
        'kimi',
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: list, matching: find.text('kimi-k2')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: list, matching: find.text('gpt-5.5')),
        findsNothing,
      );
      expect(
        find.descendant(of: list, matching: find.text('gpt-5.4-mini')),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const Key('conversation-runtime-model-search')),
        'zzz-no-match',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching models'), findsOneWidget);
    });

    testWidgets('effort slider tap snaps to the tapped tier', (tester) async {
      _useComposerPopoverViewport(tester);
      String? selected;
      var effort = 'low';
      await tester.pumpWidget(
        _capsuleHost(
          StatefulBuilder(
            builder: (context, setCapsuleState) {
              return ComposerRuntimeCapsule(
                modelOptions: const ['gpt-5.6-sol'],
                selectedModel: 'gpt-5.6-sol',
                defaultModel: 'gpt-5.6-sol',
                enabled: true,
                onModelChanged: (_) {},
                reasoningEffortOptions: const ['low', 'medium', 'high'],
                selectedReasoningEffort: effort,
                onReasoningEffortChanged: (value) {
                  selected = value;
                  setCapsuleState(() => effort = value);
                },
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();

      final slider = find.byKey(
        const Key('conversation-runtime-effort-slider'),
      );
      expect(slider, findsOneWidget);
      final rect = tester.getRect(slider);
      // Tap the right end: the last tier wins.
      await tester.tapAt(Offset(rect.right - 1, rect.center.dy));
      await tester.pumpAndSettle();
      expect(selected, 'high');
      // Tap the left end: the first tier wins.
      await tester.tapAt(Offset(rect.left + 1, rect.center.dy));
      await tester.pumpAndSettle();
      expect(selected, 'low');
    });

    testWidgets('effort slider drag scrubs across stops', (tester) async {
      _useComposerPopoverViewport(tester);
      final selections = <String>[];
      var effort = 'low';
      await tester.pumpWidget(
        _capsuleHost(
          StatefulBuilder(
            builder: (context, setCapsuleState) {
              return ComposerRuntimeCapsule(
                modelOptions: const ['gpt-5.6-sol'],
                selectedModel: 'gpt-5.6-sol',
                defaultModel: 'gpt-5.6-sol',
                enabled: true,
                onModelChanged: (_) {},
                reasoningEffortOptions: const [
                  'low',
                  'medium',
                  'high',
                  'xhigh',
                ],
                selectedReasoningEffort: effort,
                onReasoningEffortChanged: (value) {
                  selections.add(value);
                  setCapsuleState(() => effort = value);
                },
              );
            },
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();

      final slider = find.byKey(
        const Key('conversation-runtime-effort-slider'),
      );
      final rect = tester.getRect(slider);
      await tester.drag(slider, Offset(rect.width - 1, 0), touchSlopX: 0);
      await tester.pumpAndSettle();
      expect(selections, isNotEmpty);
      expect(selections.last, 'xhigh');
      // Four stops means the final label is the fourth tier, never hardcoded.
      expect(find.text('Extra High'), findsOneWidget);
    });

    testWidgets('effort footer hides when the model declares one tier', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['gpt-5.6-sol'],
            selectedModel: 'gpt-5.6-sol',
            defaultModel: 'gpt-5.6-sol',
            enabled: true,
            onModelChanged: (_) {},
            reasoningEffortOptions: const ['low'],
            selectedReasoningEffort: 'low',
            onReasoningEffortChanged: (_) {},
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('conversation-runtime-effort-footer')),
        findsNothing,
      );
    });

    testWidgets('effort footer hides when no model is resolved', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['composer-2.5'],
            selectedModel: '',
            defaultModel: '',
            enabled: true,
            onModelChanged: (_) {},
            reasoningEffortOptions: const ['low', 'max'],
            selectedReasoningEffort: 'max',
            defaultReasoningEffort: 'max',
            onReasoningEffortChanged: (_) {},
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pump();
      expect(find.text('选择模型'), findsOneWidget);
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('conversation-runtime-effort-footer')),
        findsNothing,
      );
    });

    testWidgets('unset model labels the real default and checks its row', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['auto', 'composer-2.5'],
            selectedModel: '',
            defaultModel: 'auto',
            enabled: true,
            onModelChanged: (_) {},
            reasoningEffortOptions: const ['low', 'high'],
            selectedReasoningEffort: '',
            defaultReasoningEffort: 'low',
            onReasoningEffortChanged: (_) {},
          ),
        ),
      );
      await tester.pump();
      expect(find.text('auto · Low'), findsOneWidget);

      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();
      expect(find.text('auto (default)'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('Chinese footer heading with English effort values', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerRuntimeCapsule(
            modelOptions: const ['k3', 'k3-256k'],
            selectedModel: '',
            defaultModel: 'k3',
            enabled: true,
            onModelChanged: (_) {},
            reasoningEffortOptions: const ['low', 'medium', 'high'],
            selectedReasoningEffort: 'high',
            onReasoningEffortChanged: (_) {},
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('conversation-model-button')));
      await tester.pumpAndSettle();
      expect(find.text('思考强度'), findsOneWidget);
      expect(find.text('High'), findsWidgets);
    });

    testWidgets('long catalog scrolls inside the model list', (tester) async {
      _useComposerPopoverViewport(tester);
      final semantics = tester.ensureSemantics();
      try {
        final options = <String>[
          for (var index = 0; index < 240; index++)
            'synthetic-model-${index.toString().padLeft(3, '0')}',
          'composer-2.5',
        ];
        String? selected;
        await tester.pumpWidget(
          _capsuleHost(
            ComposerRuntimeCapsule(
              modelOptions: options,
              selectedModel: options.first,
              defaultModel: '',
              enabled: true,
              onModelChanged: (value) => selected = value,
              reasoningEffortOptions: const [],
              selectedReasoningEffort: '',
              onReasoningEffortChanged: null,
            ),
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('conversation-model-button')));
        await tester.pumpAndSettle();

        final list = tester.getSize(
          find.byKey(const Key('conversation-runtime-model-list')),
        );
        expect(
          list.height,
          lessThanOrEqualTo(
            MessagingDesktopMetrics.composerRuntimeSelectorSubmenuMaxHeight +
                20,
          ),
        );
        final scrollable = find.descendant(
          of: find.byKey(const Key('conversation-runtime-model-list')),
          matching: find.byType(Scrollable),
        );
        expect(scrollable, findsOneWidget);

        final composerOption = find.descendant(
          of: find.byKey(const Key('conversation-runtime-model-list')),
          matching: find.text('composer-2.5'),
        );
        await tester.scrollUntilVisible(
          composerOption,
          280,
          scrollable: scrollable,
        );
        final optionSemantics = tester
            .getSemantics(composerOption)
            .getSemanticsData();
        expect(optionSemantics.label, 'composer-2.5');
        expect(optionSemantics.hasAction(SemanticsAction.tap), isTrue);

        await tester.tap(composerOption);
        await tester.pumpAndSettle();
        expect(selected, 'composer-2.5');
      } finally {
        semantics.dispose();
      }
    });
  });

  group('permission capsule', () {
    testWidgets('hidden when the agent declares no modes', (tester) async {
      await tester.pumpWidget(
        _capsuleHost(
          const ComposerCapsuleRow(
            modelOptions: [],
            reasoningEffortOptions: [],
            permissionModeOptions: [],
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('conversation-permission-button')),
        findsNothing,
      );
    });

    testWidgets('popover lists native modes with checkmark and reports', (
      tester,
    ) async {
      _useComposerPopoverViewport(tester);
      String? selected;
      await tester.pumpWidget(
        _capsuleHost(
          ComposerCapsuleRow(
            permissionModeOptions: const [
              'read-only',
              'workspace-write',
              'danger-full-access',
            ],
            selectedPermissionMode: 'workspace-write',
            onPermissionModeChanged: (value) => selected = value,
          ),
        ),
      );
      await tester.pump();
      final button = find.byKey(const Key('conversation-permission-button'));
      expect(button, findsOneWidget);
      expect(find.text('Workspace Write'), findsOneWidget);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('conversation-permission-selector-panel')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('conversation-permission-option-danger-full-access'),
        ),
        findsOneWidget,
      );
      expect(find.text('Full Access'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      await tester.tap(
        find.byKey(
          const Key('conversation-permission-option-danger-full-access'),
        ),
      );
      await tester.pumpAndSettle();
      expect(selected, 'danger-full-access');
    });

    testWidgets('danger modes carry the amber accent', (tester) async {
      _useComposerPopoverViewport(tester);
      await tester.pumpWidget(
        _capsuleHost(
          ComposerCapsuleRow(
            permissionModeOptions: const ['read-only', 'danger-full-access'],
            selectedPermissionMode: 'danger-full-access',
            onPermissionModeChanged: (_) {},
          ),
        ),
      );
      await tester.pump();
      final colors = tester
          .element(find.byKey(const Key('conversation-permission-button')))
          .licoColors;
      final label = tester.widget<Text>(
        find
            .descendant(
              of: find.byKey(const Key('conversation-permission-button')),
              matching: find.text('Full Access'),
            )
            .first,
      );
      expect(label.style?.color, colors.warning);
    });
  });
}
