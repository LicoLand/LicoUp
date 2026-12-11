import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:licoup/src/frontend/features/agents/ui/acativa_renderer_models.dart';
import 'package:licoup/src/contracts/target_candidate.dart';
import 'package:licoup/src/frontend/features/agents/ui/acativa_multi_capsule_section.dart';
import 'package:licoup/src/frontend/shared/ui/lico_loading_indicator.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';

TargetCandidate _target({
  required String id,
  required String label,
  required List<Map<String, dynamic>> models,
  Map<String, dynamic>? fusionCatalog,
}) {
  return TargetCandidate(
    target: id,
    label: label,
    kind: 'cli',
    status: 'detected',
    configured: true,
    confidence: 1,
    binaryPath: '/synthetic/bin/$id',
    adapterStatus: 'implemented',
    adapterCapabilities: const {'conversationDriver': 'implemented'},
    modelCatalog: {'models': models, ...?fusionCatalog},
  );
}

Future<void> _pumpSection(
  WidgetTester tester, {
  required List<TargetCandidate> targets,
  bool Function(String agentId)? isRefreshingAgentCatalog,
  ValueChanged<String>? onAgentCatalogRequested,
}) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('zh'),
      supportedLocales: LicoStrings.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: buildLicoTheme(platformBrightness: Brightness.dark),
      home: Scaffold(
        body: SingleChildScrollView(
          child: AcativaMultiCapsuleSection(
            title: 'Actors',
            keyPrefix: 'flywheel-actors',
            idPrefix: 'actor',
            assignments: const <DailyConversationAgentAssignment>[],
            targets: targets,
            onChanged: (_) {},
            isRefreshingAgentCatalog: isRefreshingAgentCatalog,
            onAgentCatalogRequested: onAgentCatalogRequested,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'Assistant preserves native model order and English effort labels',
    (tester) async {
      await _pumpSection(
        tester,
        targets: [
          _target(
            id: 'codex',
            label: 'Codex',
            models: const [
              {
                'name': 'gpt-6-astra',
                'displayName': 'GPT-6 Astra',
                'providerId': 'openai',
                'provider': 'OpenAI',
                'codingScore': 92,
                'taskTags': ['frontend', 'backend'],
                'reasoningEfforts': ['low', 'medium', 'high', 'xhigh', 'max'],
              },
              {
                'name': 'gpt-5.6-sol',
                'displayName': 'GPT-5.6 Sol',
                'providerId': 'openai',
                'provider': 'OpenAI',
              },
              {
                'name': 'gateway/gpt-7',
                'displayName': 'GPT-7',
                'providerId': 'gateway',
                'provider': 'Gateway',
              },
            ],
          ),
        ],
      );
      await tester.tap(find.byKey(const Key('flywheel-actors-add')));
      await tester.pumpAndSettle();
      final astra = find.text('GPT-6 Astra');
      final sol = find.text('GPT-5.6 Sol');
      final custom = find.text('GPT-7');
      expect(tester.getTopLeft(astra).dy, lessThan(tester.getTopLeft(sol).dy));
      expect(tester.getTopLeft(sol).dy, lessThan(tester.getTopLeft(custom).dy));
      for (final text in ['Low', 'Medium', 'High', 'Extra High', 'Max']) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.textContaining('92'), findsNothing);
      expect(find.textContaining('frontend'), findsNothing);
      expect(find.text('xhigh'), findsNothing);
      expect(find.text('低'), findsNothing);
      await tester.tap(sol);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('flywheel-actors-settings-card')),
        findsNothing,
      );
    },
  );

  testWidgets('hides the reasoning-effort card when the catalog has none', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'copilot',
          label: 'GitHub Copilot',
          models: const [
            {
              'name': 'fable-5-1m-medium',
              'displayName': 'Fable 5 1M Medium',
              'reasoningEfforts': <String>[],
            },
            {
              'name': 'fable-5-1m-high',
              'displayName': 'Fable 5 1M High',
              'reasoningEfforts': <String>[],
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    expect(find.text('Fable 5 1M Medium'), findsOneWidget);
    expect(find.text('Fable 5 1M High'), findsOneWidget);
    expect(
      find.byKey(const Key('flywheel-actors-settings-card')),
      findsNothing,
    );
    expect(find.text('思考强度'), findsNothing);
    expect(find.text('未发现思考强度'), findsNothing);
  });

  testWidgets('keeps the effort card when independent efforts exist', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'codex',
          label: 'Codex',
          models: const [
            {
              'name': 'gpt-5.5',
              'displayName': 'GPT-5.5',
              'reasoningEfforts': ['low', 'high'],
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('flywheel-actors-settings-card')),
      findsOneWidget,
    );
    expect(find.text('思考强度'), findsOneWidget);
  });

  testWidgets('renders model groups from provider metadata', (tester) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'kilo-code',
          label: 'Kilo Code',
          models: const [
            {
              'name': 'opaque-one/model-a',
              'displayName': 'Model A',
              'providerId': 'opaque-one',
              'provider': 'Provider One',
            },
            {
              'name': 'opaque-two/model-b',
              'displayName': 'Model B',
              'providerId': 'opaque-two',
              'provider': 'Provider Two',
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    expect(find.text('Provider One'), findsOneWidget);
    expect(find.text('Provider Two'), findsOneWidget);
    expect(find.text('Model A'), findsOneWidget);
    expect(find.text('Model B'), findsOneWidget);
  });

  testWidgets('renders the provider for one configured Claude model', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'claude-code',
          label: 'Claude Code',
          models: const [
            {
              'name': 'deepseek-v4-flash',
              'displayName': 'DeepSeek V4 Flash',
              'providerId': 'deepseek',
              'provider': 'DeepSeek',
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    expect(find.text('DeepSeek'), findsOneWidget);
    expect(find.text('DeepSeek V4 Flash'), findsOneWidget);
  });

  testWidgets('requests a native catalog when an agent becomes active', (
    tester,
  ) async {
    final requested = <String>[];
    await _pumpSection(
      tester,
      targets: [
        _target(id: 'copilot', label: 'GitHub Copilot', models: const []),
        _target(id: 'kilo-code', label: 'Kilo Code', models: const []),
      ],
      onAgentCatalogRequested: requested.add,
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pump();
    expect(requested, contains('copilot'));

    await tester.tap(find.byKey(const Key('flywheel-actors-option-kilo-code')));
    await tester.pump();
    expect(requested, contains('kilo-code'));
  });

  testWidgets('animates while the active native catalog is loading', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(id: 'antigravity', label: 'Antigravity', models: const []),
      ],
      isRefreshingAgentCatalog: (agentId) => agentId == 'antigravity',
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pump();

    // A refresh in flight spins with a clear loading label; the finished
    // empty-discovery copy never appears underneath it.
    expect(
      find.byKey(const Key('flywheel-actors-model-loading')),
      findsOneWidget,
    );
    expect(find.byType(LicoLoadingIndicator), findsWidgets);
    expect(find.text('正在加载模型…'), findsOneWidget);
    expect(find.text('未发现模型'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('models render and the spinner leaves once the catalog settles', (
    tester,
  ) async {
    var refreshing = true;
    var discovered = false;
    List<TargetCandidate> targets() => [
      _target(
        id: 'antigravity',
        label: 'Antigravity',
        models: discovered
            ? const [
                {'name': 'gemini-4-test', 'displayName': 'Gemini 4 Test'},
              ]
            : const [],
      ),
    ];
    Future<void> pump() async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: LicoStrings.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: buildLicoTheme(platformBrightness: Brightness.dark),
          home: Scaffold(
            body: SingleChildScrollView(
              child: AcativaMultiCapsuleSection(
                title: 'Actors',
                keyPrefix: 'flywheel-actors',
                idPrefix: 'actor',
                assignments: const <DailyConversationAgentAssignment>[],
                targets: targets(),
                onChanged: (_) {},
                isRefreshingAgentCatalog: (_) => refreshing,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pump();
    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pump();
    expect(
      find.byKey(const Key('flywheel-actors-model-loading')),
      findsOneWidget,
    );
    expect(find.text('未发现模型'), findsNothing);

    // The native catalog settles: the same cascade now lists the discovered
    // models immediately and the loading block is gone.
    refreshing = false;
    discovered = true;
    await pump();
    expect(
      find.byKey(const Key('flywheel-actors-model-loading')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('flywheel-actors-model-antigravity-gemini-4-test')),
      findsOneWidget,
    );
  });

  testWidgets('filters models by a case-insensitive contains query', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'claude-code',
          label: 'Claude Code',
          models: const [
            {
              'name': 'claude-opus-5',
              'displayName': 'Claude Opus 5',
              'reasoningEfforts': ['high'],
            },
            {
              'name': 'claude-sonnet-5',
              'displayName': 'Claude Sonnet 5',
              'reasoningEfforts': ['high'],
            },
            {
              'name': 'gpt-5.5',
              'displayName': 'GPT-5.5',
              'reasoningEfforts': ['low'],
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    expect(find.text('Claude Opus 5'), findsOneWidget);
    expect(find.text('Claude Sonnet 5'), findsOneWidget);
    expect(find.text('GPT-5.5'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('flywheel-actors-model-search')),
      'CLAUDE',
    );
    await tester.pump();

    expect(find.text('Claude Opus 5'), findsOneWidget);
    expect(find.text('Claude Sonnet 5'), findsOneWidget);
    expect(find.text('GPT-5.5'), findsNothing);

    await tester.tap(
      find.byKey(const Key('flywheel-actors-model-search-clear')),
    );
    await tester.pump();
    expect(find.text('GPT-5.5'), findsOneWidget);
  });

  testWidgets('keeps the confirmed model efforts while hovering other models', (
    tester,
  ) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'codex',
          label: 'Codex',
          models: const [
            {
              'name': 'm-a',
              'displayName': 'Model A',
              'reasoningEfforts': ['low'],
            },
            {
              'name': 'm-b',
              'displayName': 'Model B',
              'reasoningEfforts': ['xhigh'],
            },
          ],
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);

    // Before any model is confirmed, hovering previews that model's efforts.
    await mouse.moveTo(
      tester.getCenter(
        find.byKey(const Key('flywheel-actors-model-codex-m-b')),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('flywheel-actors-effort-codex-xhigh')),
      findsOneWidget,
    );

    // Confirm Model A: the effort card now belongs to the confirmed model.
    await tester.tap(find.byKey(const Key('flywheel-actors-model-codex-m-a')));
    await tester.pump();
    expect(
      find.byKey(const Key('flywheel-actors-effort-codex-low')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('flywheel-actors-effort-codex-xhigh')),
      findsNothing,
    );

    // Sliding the mouse over another model must not re-point the effort card.
    await mouse.moveTo(
      tester.getCenter(
        find.byKey(const Key('flywheel-actors-model-codex-m-a')),
      ),
    );
    await tester.pump();
    await mouse.moveTo(
      tester.getCenter(
        find.byKey(const Key('flywheel-actors-model-codex-m-b')),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('flywheel-actors-effort-codex-low')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('flywheel-actors-effort-codex-xhigh')),
      findsNothing,
    );
  });

  testWidgets('bare close button removes the assignment capsule', (
    tester,
  ) async {
    var assignments = <DailyConversationAgentAssignment>[
      const DailyConversationAgentAssignment(
        id: 'a1',
        agentId: 'codex',
        modelName: 'gpt-6-astra',
        reasoningEffort: 'high',
      ),
    ];
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setSectionState) {
                return AcativaMultiCapsuleSection(
                  title: 'Actors',
                  keyPrefix: 'flywheel-actors',
                  idPrefix: 'actor',
                  assignments: assignments,
                  targets: [
                    _target(id: 'codex', label: 'Codex', models: const []),
                  ],
                  onChanged: (next) =>
                      setSectionState(() => assignments = next),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('flywheel-actors-remove-a1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('flywheel-actors-remove-a1')));
    await tester.pumpAndSettle();
    expect(assignments, isEmpty);
    expect(find.byKey(const Key('flywheel-actors-remove-a1')), findsNothing);
  });

  testWidgets('role title menu renames and deletes the role', (tester) async {
    final renamed = <String>[];
    var deleted = false;
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AcativaMultiCapsuleSection(
              title: 'Designer',
              keyPrefix: 'flywheel-designer',
              idPrefix: 'designer',
              assignments: const [],
              targets: [_target(id: 'codex', label: 'Codex', models: const [])],
              onChanged: (_) {},
              onRenameRole: renamed.add,
              onDeleteRole: () => deleted = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const Key('flywheel-designer-role-menu')),
      findsOneWidget,
    );

    // Rename through the role-title menu dialog.
    await tester.tap(find.byKey(const Key('flywheel-designer-role-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('flywheel-designer-role-rename')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('flywheel-designer-rename-dialog')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('flywheel-designer-rename-field')),
      'Lead Designer',
    );
    await tester.tap(find.byKey(const Key('flywheel-designer-rename-confirm')));
    await tester.pumpAndSettle();
    expect(renamed, ['Lead Designer']);

    // Delete role asks for confirmation before invoking the callback.
    await tester.tap(find.byKey(const Key('flywheel-designer-role-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('flywheel-designer-role-delete')));
    await tester.pumpAndSettle();
    expect(deleted, isFalse);
    await tester.tap(
      find.byKey(const Key('flywheel-designer-role-delete-confirm')),
    );
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets('scrolls each column to the persisted selection on open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final models = <Map<String, dynamic>>[
      for (var index = 0; index < 24; index += 1)
        {
          'name': 'model-$index',
          'displayName': 'Model $index',
          'reasoningEfforts': ['low', 'high'],
        },
    ];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: Center(
            child: AgentRuntimeAssignmentCascadeCards(
              keyPrefix: 'assistant',
              showFast: false,
              borderRadius: BorderRadius.circular(12),
              maxHeight: 190,
              targets: [
                _target(
                  id: 'claude-code',
                  label: 'Claude Code',
                  models: models,
                ),
              ],
              draft: const DailyConversationAgentAssignment(
                agentId: 'claude-code',
                modelName: 'model-23',
                reasoningEffort: 'high',
              ),
              selectedAgentIds: const {'claude-code'},
              onDraftChanged: (_) {},
              revealSelectionOnOpen: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Without the reveal, the last of 24 models sits below the viewport.
    final modelCard = tester.getRect(
      find.byKey(const Key('assistant-model-card')),
    );
    final selectedModel = tester.getRect(
      find.byKey(const Key('assistant-model-claude-code-model-23')),
    );
    expect(selectedModel.top, greaterThanOrEqualTo(modelCard.top));
    expect(selectedModel.bottom, lessThanOrEqualTo(modelCard.bottom));
  });

  testWidgets('fusion toggle composes lead and sidekick slots', (tester) async {
    await _pumpSection(
      tester,
      targets: [
        _target(
          id: 'devin',
          label: 'Devin',
          models: const [
            {'name': 'swe-2-1', 'displayName': 'SWE 2.1'},
          ],
          fusionCatalog: const {
            'fusion': {
              'supported': true,
              'leadModels': ['gemini-4-neon-xhigh', 'claude-opus-5-5'],
              'sidekickModels': ['swe-2-1-medium', 'swe-2-1-low'],
            },
          },
        ),
      ],
    );
    await tester.tap(find.byKey(const Key('flywheel-actors-add')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('flywheel-actors-fusion-toggle')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('flywheel-actors-fusion-toggle')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('flywheel-actors-fusion-lead')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('flywheel-actors-fusion-sidekick')),
      findsOneWidget,
    );
    // The composed id follows the CLI's fusion-<lead>-sidekick-<sidekick>
    // contract verbatim.
    expect(
      TargetCandidate.composeFusionModelId(
        'gemini-4-neon-xhigh',
        'swe-2-1-medium',
      ),
      'fusion-gemini-4-neon-xhigh-sidekick-swe-2-1-medium',
    );
    final parsed = TargetCandidate.parseFusionModelId(
      'fusion-gemini-4-neon-xhigh-sidekick-swe-2-1-medium',
    );
    expect(parsed?.lead, 'gemini-4-neon-xhigh');
    expect(parsed?.sidekick, 'swe-2-1-medium');
  });
}
