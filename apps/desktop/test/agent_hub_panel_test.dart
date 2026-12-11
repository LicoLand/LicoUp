import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/bundled_font_loader.dart';
import 'package:presentation_contract/presentation_contract.dart';
import 'package:licoup/src/composition/features/semantic_feature_channel.dart';
import 'package:licoup/src/presentation/plugin_management/plugin_management_binding.dart';
import 'package:licoup/src/presentation/plugin_management/plugin_management_effect.dart';
import 'package:licoup/src/presentation/plugin_management/plugin_management_intent.dart';
import 'package:licoup/src/presentation/plugin_management/plugin_management_projection.dart';
import 'package:licoup/src/presentation/skill_hub/skill_hub_projection.dart';
import 'package:licoup/src/presentation/presentation_semantics.dart';
import 'fixtures/skill_hub_binding_fixture.dart';

import 'package:licoup/src/application/features/agent_hub/agent_hub_engine.dart';
import 'package:licoup/src/application/features/agent_hub/agent_hub_catalog_controller.dart';
import 'package:licoup/src/contracts/agent_hub.dart';
import 'package:licoup/src/frontend/features/agent_hub/ui/agent_hub_detail_tabs.dart';
import 'package:licoup/src/presentation/skill_hub/skill_hub_intent.dart';
import 'package:licoup/src/frontend/shared/ui/apple_popup_select.dart';
import 'package:licoup/src/frontend/shared/ui/lico_content_spacing.dart';
import 'package:licoup/src/frontend/shared/ui/lico_motion.dart';
import 'package:licoup/src/frontend/shared/ui/lico_pane_title_bar.dart';
import 'package:licoup/src/frontend/features/agent_hub/ui/agent_hub_panel.dart'
    show AgentHubPanel;
import 'package:licoup/src/frontend/shared/ui/theme.dart';

import 'fixtures/agent_hub_renderer_binding_fixture.dart';
import 'support/agent_hub_panel_test_support.dart';

part 'fixtures/agent_hub_actions_scenarios.dart';

const _ids = agentHubTestIds;
const _summaries = agentHubTestSummaries;
const _homepages = agentHubTestHomepages;
const _recipes = agentHubTestRecipes;
const _snapshot = agentHubTestSnapshot;
typedef _FakeHubEngine = FakeAgentHubEngine;
typedef _StaticProjection<P> = StaticAgentHubProjection<P>;
const _harness = buildAgentHubHarness;
const _openDetail = openAgentHubDetail;
const _pumpHub = pumpAgentHubPanel;

List<String> _cardOrder(WidgetTester tester) {
  final positions = <String, Offset>{};
  for (final id in _ids) {
    final card = find.byKey(Key('agent-hub-card-$id'));
    if (card.evaluate().isNotEmpty) {
      positions[id] = tester.getTopLeft(card);
    }
  }
  final entries = positions.entries.toList()
    ..sort((a, b) {
      final byY = a.value.dy.compareTo(b.value.dy);
      return byY != 0 ? byY : a.value.dx.compareTo(b.value.dx);
    });
  return [for (final entry in entries) entry.key];
}

AgentHubCatalogSnapshot _recipeSnapshot(String id, {bool present = false}) {
  return AgentHubCatalogSnapshot(
    recipes: _recipes(
      presentIds: {if (present) id},
    ).where((recipe) => recipe.id == id).toList(),
  );
}

/// The entry animation's opacity for one card. Reduced motion leaves it at 1.
double _cardOpacity(WidgetTester tester, String id) => tester
    .widget<FadeTransition>(find.byKey(Key('agent-hub-card-fade-$id')))
    .opacity
    .value;

/// The entry animation's vertical offset for one card, as a fraction of its
/// own height. A settled card sits at 0.
double _cardSettleOffset(WidgetTester tester, String id) => tester
    .widget<SlideTransition>(find.byKey(Key('agent-hub-card-settle-$id')))
    .position
    .value
    .dy;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledVisualFonts);
  test(
    'Agent Hub semantic projection keeps every supported agent once',
    () async {
      final controller = AgentHubCatalogController(engine: _FakeHubEngine());
      final feature = AgentHubRendererBindingFixture(controller);
      await controller.refresh();
      expect(
        feature.binding.projection.current.entries.map((entry) => entry.id),
        unorderedEquals(_ids),
      );
      await feature.dispose();
      controller.dispose();
    },
  );

  test('cached catalog remains visible and marks a failed refresh', () async {
    final cached = _snapshot(ownedIds: const {'codex'});
    final pending = Completer<AgentHubCatalogSnapshot>();
    final controller = AgentHubCatalogController(
      engine: _FakeHubEngine(seedCache: cached, catalogFuture: pending.future),
    );

    final refresh = controller.refresh();
    pending.completeError(StateError('catalog unavailable'));
    final result = await refresh;

    expect(result, same(cached));
    expect(controller.catalog, same(cached));
    expect(controller.failed, isTrue);
    expect(controller.busy, isFalse);
  });

  test(
    'Agent inspections publish independently and isolate failures',
    () async {
      final codex = Completer<AgentHubCatalogSnapshot>();
      final copilot = Completer<AgentHubCatalogSnapshot>();
      final owner = AgentHubCatalogController(
        engine: _FakeHubEngine(
          inspectDelays: {'codex': codex, 'copilot': copilot},
        ),
      );
      addTearDown(owner.dispose);
      final refresh = owner.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(owner.isRecipeResolving('codex'), isTrue);
      expect(owner.isRecipeResolving('copilot'), isTrue);
      expect(owner.isRecipeResolving('opencode'), isFalse);
      copilot.complete(
        AgentHubCatalogSnapshot(
          recipes: _recipes()
              .where((recipe) => recipe.id == 'copilot')
              .toList(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(owner.isRecipeResolving('copilot'), isFalse);
      await owner.refreshRecipe('copilot');
      expect(owner.isRecipeResolving('codex'), isTrue);
      expect(owner.isRecipeResolving('codex'), isTrue);
      expect(owner.catalog!.recipes, hasLength(_ids.length));
      codex.complete(const AgentHubCatalogSnapshot(recipes: [], ok: false));
      await refresh;
      expect(owner.isRecipeFailed('codex'), isTrue);
      expect(owner.isRecipeFailed('copilot'), isFalse);
      expect(owner.catalog!.recipes, hasLength(_ids.length));
    },
  );

  test('a first inspection stays pending until the recipe settles', () async {
    final codex = Completer<AgentHubCatalogSnapshot>();
    final owner = AgentHubCatalogController(
      engine: _FakeHubEngine(inspectDelays: {'codex': codex}),
    );
    addTearDown(owner.dispose);
    final refresh = owner.refresh();
    await Future<void>.delayed(Duration.zero);

    expect(owner.isRecipePending('codex'), isTrue);
    expect(owner.isRecipePending('copilot'), isFalse);

    codex.complete(const AgentHubCatalogSnapshot(recipes: [], ok: false));
    await refresh;
    expect(owner.isRecipePending('codex'), isFalse);
    expect(owner.isRecipeFailed('codex'), isTrue);
  });

  test('a persisted recipe stays settled while it is re-inspected', () async {
    final inspection = Completer<AgentHubCatalogSnapshot>();
    final owner = AgentHubCatalogController(
      engine: _FakeHubEngine(
        seedCache: _snapshot(ownedIds: const {'codex'}),
        inspectDelays: {for (final id in _ids) id: inspection},
      ),
    );
    addTearDown(owner.dispose);
    final refresh = owner.refresh();
    await Future<void>.delayed(Duration.zero);

    // The persisted result is still a fact the grid may render.
    expect(owner.isRecipeResolving('codex'), isTrue);
    expect(owner.isRecipePending('codex'), isFalse);

    inspection.complete(const AgentHubCatalogSnapshot(recipes: [], ok: false));
    await refresh;
    // A settled-and-failed card is renderable, so it is not pending either.
    expect(owner.isRecipePending('codex'), isFalse);
    expect(owner.isRecipeFailed('codex'), isTrue);
  });

  testWidgets('Agent Hub renders native portrait recipe cards', (tester) async {
    await _pumpHub(tester, _harness(_FakeHubEngine()));

    expect(find.byKey(const Key('agent-hub-panel')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-top-bar')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-refresh')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-search')), findsNothing);
    expect(find.byKey(const Key('agent-hub-back')), findsNothing);
    expect(find.text('Agent Hub'), findsNothing);
    expect(find.byType(LicoPaneTitleBar), findsOneWidget);
    for (final id in _ids) {
      expect(find.byKey(Key('agent-hub-card-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-intro-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-header-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-name-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-adaptation-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-summary-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-channel-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-version-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-visit-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-install-$id')), findsOneWidget);
      expect(find.byKey(Key('agent-hub-update-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-open-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-uninstall-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-status-$id')), findsNothing);
      expect(find.byKey(Key('agent-hub-more-$id')), findsNothing);
      final name = tester.widget<Text>(find.byKey(Key('agent-hub-name-$id')));
      expect(name.maxLines, 1);
      expect(name.overflow, TextOverflow.ellipsis);
      final summary = tester.widget<Text>(
        find.byKey(Key('agent-hub-summary-$id')),
      );
      expect(summary.maxLines, 2);
      expect(summary.overflow, TextOverflow.ellipsis);
      expect(summary.data, _summaries[id]);
      expect(summary.textSpan, isNull);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byKey(Key('agent-hub-summary-$id')),
      );
      expect(paragraph.maxLines, 2);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(
          baseOffset: 0,
          extentOffset: paragraph.text.toPlainText().length,
        ),
      );
      expect(_summaryLineCount(boxes), lessThanOrEqualTo(2));
      final headerSize = tester.getSize(
        find.byKey(Key('agent-hub-header-$id')),
      );
      expect(headerSize, const Size(56, 56));
      final cardRect = tester.getRect(find.byKey(Key('agent-hub-card-$id')));
      final nameRect = tester.getRect(find.byKey(Key('agent-hub-name-$id')));
      expect(
        cardRect.right - nameRect.right,
        greaterThanOrEqualTo(LicoContentSpacing.item - 0.5),
      );
      final summaryRect = tester.getRect(
        find.byKey(Key('agent-hub-summary-$id')),
      );
      final introRect = tester.getRect(find.byKey(Key('agent-hub-intro-$id')));
      // The demo tile stacks avatar → name → summary with 10px / 6px gaps,
      // and tapping the tile itself performs no navigation — the detail page
      // opens through the corner chevron affordance only.
      expect(summaryRect.top - nameRect.bottom, closeTo(6, 0.5));
      expect(cardRect.right - introRect.right, closeTo(8, 0.5));
      expect(introRect.top - cardRect.top, closeTo(8, 0.5));
      expect(
        tester.widget<InkWell>(find.byKey(Key('agent-hub-install-$id'))).onTap,
        isNotNull,
      );
    }
    expect(find.text('Deep'), findsNothing);
    expect(find.text('Partial'), findsNothing);
    expect(find.text('Pending'), findsNothing);
    expect(find.text('Codex'), findsOneWidget);
    expect(find.text('GitHub Copilot'), findsOneWidget);
    expect(find.text('Antigravity'), findsOneWidget);
    expect(find.text('DeepSeek Harness'), findsOneWidget);
    expect(find.text('brew'), findsNothing);
    expect(find.text('npm'), findsNothing);
    expect(find.text('official'), findsNothing);
    expect(find.text('unknown'), findsNothing);
    expect(find.text('未知'), findsNothing);
    expect(find.text('latest'), findsNothing);
    expect(find.byIcon(Icons.open_in_new), findsNothing);
    expect(find.byTooltip('Visit site'), findsNothing);
    expect(find.text('Visit site'), findsNothing);
    expect(find.text('Install'), findsNWidgets(_ids.length));
    expect(find.text('Update'), findsNothing);
    expect(find.text('Chat'), findsNothing);
    expect(find.text('Open'), findsNothing);
    expect(find.text('Uninstall'), findsNothing);
    expect(find.text('Visit →'), findsNothing);
    expect(find.text('Installed'), findsNWidgets(1));
    expect(find.text('Not installed'), findsNWidgets(_ids.length + 1));
    expect(find.text('External'), findsNothing);
    expect(find.text('Failed'), findsNothing);
    expect(find.textContaining('rank'), findsNothing);
    expect(find.textContaining('Code mode'), findsNothing);
    expect(
      tester.getRect(find.byKey(const Key('agent-hub-card-codex'))).height,
      closeTo(213, 0.5),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'interface entry refresh resolves live card state before enabling actions',
    (tester) async {
      final inspection = Completer<void>();
      final engine = _FakeHubEngine(
        warehouseSnapshot: AgentHubCatalogSnapshot(
          recipes: [
            AgentHubRecipe(
              id: 'codex',
              displayName: 'Codex',
              adaptation: AgentHubAdaptationDepth.deep,
              installable: false,
              summary: _summaries['codex']!,
              homepage: _homepages['codex']!,
            ),
          ],
        ),
        liveDelay: inspection,
      );
      final harness = _harness(engine);
      unawaited(harness.$2.refresh());
      await tester.binding.setSurfaceSize(const Size(1000, 720));
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        tester.view.resetDevicePixelRatio();
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(harness.$1);
      await tester.pump();

      // The warehouse paint is followed by an independent Agent inspection.
      expect(engine.catalogRecipeIds, ['', 'codex']);
      expect(engine.liveRootRequests, 0);
      // The inspection has not settled, so the card is not in the grid yet and
      // the pane keeps its loading treatment instead of a locked card.
      expect(find.byKey(const Key('agent-hub-card-codex')), findsNothing);
      expect(find.byKey(const Key('agent-hub-loading')), findsOneWidget);

      inspection.complete();
      await tester.pump();
      await tester.pump();

      // The settled inspection enters the grid already resolved and enabled.
      expect(find.byKey(const Key('agent-hub-loading')), findsNothing);
      expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
      expect(
        find.byKey(const Key('agent-hub-card-loading-codex')),
        findsNothing,
      );
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-install-codex')))
            .onTap,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a partial live batch resolves what it can and offers retry', (
    tester,
  ) async {
    final warehouse = _snapshot();
    final batch = AgentHubCatalogSnapshot(
      recipes: warehouse.recipes
          .where((recipe) => recipe.id == 'codex')
          .toList(),
      scanGeneration: warehouse.scanGeneration,
      ok: true,
    );
    final engine = _FakeHubEngine(
      warehouseSnapshot: warehouse,
      liveSnapshot: batch,
    );
    await _pumpHub(tester, _harness(engine));

    expect(find.byKey(const Key('agent-hub-refresh')), findsOneWidget);
    for (final id in _ids) {
      expect(
        find.byKey(Key('agent-hub-card-$id')),
        findsOneWidget,
        reason: 'card $id settles into the grid',
      );
    }
    // Order follows the first catalog paint, not the settlement order.
    expect(_cardOrder(tester), _ids);
    // The resolved card keeps its install path.
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('agent-hub-install-codex')))
          .onTap,
      isNotNull,
    );
    // The failed ones are recoverable in place instead of showing dead text.
    for (final id in _ids.where((id) => id != 'codex')) {
      expect(
        find.byKey(Key('agent-hub-retry-$id')),
        findsOneWidget,
        reason: 'a failed inspection must offer its own retry',
      );
      expect(find.byKey(Key('agent-hub-install-$id')), findsNothing);
    }
    expect(find.text('Retry'), findsNWidgets(_ids.length - 1));
    expect(find.text('Status unavailable'), findsNothing);
    expect(find.text('状态加载失败'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards enter the grid only as their own inspection settles', (
    tester,
  ) async {
    final gates = {
      for (final id in _ids) id: Completer<AgentHubCatalogSnapshot>(),
    };
    final engine = _FakeHubEngine(inspectDelays: {...gates});
    await _pumpHub(tester, _harness(engine));

    // Every inspection is in flight: no card is rendered for any Agent.
    expect(
      engine.catalogRecipeIds.where((id) => id.isNotEmpty),
      unorderedEquals(_ids),
    );
    expect(find.byKey(const Key('agent-hub-loading')), findsOneWidget);
    for (final id in _ids) {
      expect(find.byKey(Key('agent-hub-card-$id')), findsNothing);
    }

    gates['codex']!.complete(_recipeSnapshot('codex'));
    await tester.pump();
    await tester.pump();

    // Exactly the settled Agent enters, and the pane leaves its loading state.
    expect(find.byKey(const Key('agent-hub-loading')), findsNothing);
    expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
    for (final id in _ids.where((id) => id != 'codex')) {
      expect(find.byKey(Key('agent-hub-card-$id')), findsNothing);
    }

    // Settling out of catalog order still lands each card in its own slot.
    gates['opencode']!.complete(_recipeSnapshot('opencode'));
    gates['copilot']!.complete(_recipeSnapshot('copilot'));
    await tester.pump();
    await tester.pump();
    expect(_cardOrder(tester), ['codex', 'copilot', 'opencode']);

    for (final id in _ids.where(
      (id) => !['codex', 'copilot', 'opencode'].contains(id),
    )) {
      gates[id]!.complete(_recipeSnapshot(id));
    }
    await tester.pump();
    await tester.pump();
    expect(_cardOrder(tester), _ids);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'newly detected agents enter ahead of missing agents in catalog order',
    (tester) async {
      final gates = {
        for (final id in _ids) id: Completer<AgentHubCatalogSnapshot>(),
      };
      final engine = _FakeHubEngine(inspectDelays: {...gates});
      await _pumpHub(tester, _harness(engine));

      gates['codex']!.complete(_recipeSnapshot('codex'));
      await tester.pump();
      await tester.pump();
      expect(_cardOrder(tester), ['codex']);

      gates['opencode']!.complete(_recipeSnapshot('opencode', present: true));
      await tester.pump();
      await tester.pump();
      expect(_cardOrder(tester), ['opencode', 'codex']);

      gates['copilot']!.complete(_recipeSnapshot('copilot', present: true));
      await tester.pump();
      await tester.pump();
      expect(_cardOrder(tester), ['copilot', 'opencode', 'codex']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a failed card retries only its own inspection', (tester) async {
    final failure = Completer<AgentHubCatalogSnapshot>();
    final engine = _FakeHubEngine(inspectDelays: {'codex': failure});
    await _pumpHub(tester, _harness(engine));

    expect(find.byKey(const Key('agent-hub-card-codex')), findsNothing);
    failure.complete(const AgentHubCatalogSnapshot(recipes: [], ok: false));
    await tester.pump();
    await tester.pump();

    // The failed inspection enters the grid with its own recovery, and without
    // the action a resolved card would offer.
    expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-retry-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    // The retry answers with the live state this time.
    engine.inspectDelays.remove('codex');
    engine.catalogRecipeIds.clear();
    await tester.tap(find.byKey(const Key('agent-hub-retry-codex')));
    await tester.pump();
    await tester.pump();

    // One status re-read for that card, and no machine-wide rescan.
    expect(engine.catalogRecipeIds, ['codex']);
    expect(engine.actions, isEmpty);
    expect(find.byKey(const Key('agent-hub-retry-codex')), findsNothing);
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('agent-hub-install-codex')))
          .onTap,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a settled card fades and settles into the grid', (tester) async {
    final gate = Completer<AgentHubCatalogSnapshot>();
    final engine = _FakeHubEngine(inspectDelays: {'codex': gate});
    await _pumpHub(tester, _harness(engine, reduceMotion: false));

    // The cards that already settled finish their entry while codex waits.
    await tester.pump(LicoMotion.medium);
    expect(_cardOpacity(tester, 'copilot'), 1);
    expect(find.byKey(const Key('agent-hub-card-fade-codex')), findsNothing);

    gate.complete(_recipeSnapshot('codex'));
    await tester.pump();
    await tester.pump();

    // The entering card is transparent and slightly below its slot.
    expect(_cardOpacity(tester, 'codex'), 0);
    expect(_cardSettleOffset(tester, 'codex'), greaterThan(0));
    // A card already on screen keeps its settled state instead of replaying.
    expect(_cardOpacity(tester, 'copilot'), 1);

    await tester.pump(LicoMotion.medium ~/ 4);
    final midway = _cardOpacity(tester, 'codex');
    expect(midway, greaterThan(0));
    expect(midway, lessThan(1));
    expect(_cardSettleOffset(tester, 'codex'), greaterThan(0));

    await tester.pump(LicoMotion.medium);
    expect(_cardOpacity(tester, 'codex'), 1);
    expect(_cardSettleOffset(tester, 'codex'), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a settled card is simply in place when animations are off', (
    tester,
  ) async {
    final gate = Completer<AgentHubCatalogSnapshot>();
    final engine = _FakeHubEngine(inspectDelays: {'codex': gate});
    await _pumpHub(tester, _harness(engine));

    gate.complete(_recipeSnapshot('codex'));
    await tester.pump();
    await tester.pump();

    // Reduced motion: no fade and no offset to settle from.
    expect(_cardOpacity(tester, 'codex'), 1);
    expect(_cardSettleOffset(tester, 'codex'), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('intro opens the agent detail and back returns to the catalog', (
    tester,
  ) async {
    await _pumpHub(tester, _harness(_FakeHubEngine()));

    await _openDetail(tester, 'codex');
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-card-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-back')), findsOneWidget);
    expect(find.text('Agent Hub'), findsNothing);
    expect(find.text('Codex'), findsWidgets);
    expect(find.byKey(const Key('agent-hub-adaptation-codex')), findsNothing);
    expect(find.text('Official description'), findsNothing);
    expect(find.byKey(const Key('agent-hub-visit-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-channel-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);
    expect(find.text('Install'), findsOneWidget);
    expect(find.text('Update'), findsNothing);
    expect(find.text('Chat'), findsNothing);
    expect(find.text('Open'), findsNothing);
    expect(find.text('Uninstall'), findsNothing);

    await tester.tap(find.byKey(const Key('agent-hub-back')));
    await tester.pump();
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-back')), findsNothing);
    expect(find.text('Agent Hub'), findsNothing);
    expect(find.text('Uninstall'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'detail refresh revalidates the hub, plugins and skills together',
    (tester) async {
      final engine = _FakeHubEngine();
      final skillFixture = SkillHubBindingFixture(skills: const []);
      final pluginEffects = SemanticEffectChannel<PluginManagementEffect>();
      final pluginIntents = <PluginManagementIntent>[];
      PluginManagementProjection pluginProjection(PresentationPhase phase) =>
          PluginManagementProjection(
            plugins: const [],
            workflows: const [],
            phase: phase,
          );
      final pluginSource = _MutableProjection(
        pluginProjection(PresentationPhase.ready),
      );
      addTearDown(skillFixture.dispose);
      addTearDown(pluginEffects.dispose);
      addTearDown(pluginSource.close);
      final plugins = PluginManagementBinding(
        projection: pluginSource,
        intents: SemanticIntentChannel<PluginManagementIntent>(
          pluginIntents.add,
        ),
        effects: pluginEffects,
      );
      await _pumpHub(
        tester,
        _harness(engine, plugins: plugins, skills: skillFixture.binding),
      );
      await _openDetail(tester, 'codex');
      pluginIntents.clear();
      skillFixture.receivedIntents.clear();
      int rootRequests() =>
          engine.catalogRecipeIds.where((id) => id.isEmpty).length;
      final beforeRefresh = rootRequests();
      final refresh = find.byKey(const Key('agent-hub-refresh'));
      // The single-page detail has no segmented selector: the back button
      // and the one refresh button are the whole header chrome.
      expect(find.byType(AgentHubDetailTabs), findsNothing);
      expect(find.byKey(const Key('agent-hub-detail-tab-1')), findsNothing);
      expect(refresh, findsOneWidget);
      expect(find.byKey(const Key('agent-hub-back')), findsOneWidget);

      await tester.tap(refresh);
      await tester.pump();
      await tester.pump();
      // One refresh revalidates every section rendered on the page at once.
      expect(rootRequests(), beforeRefresh + 1);
      expect(pluginIntents.whereType<RefreshPlugins>(), hasLength(1));
      expect(
        skillFixture.receivedIntents.whereType<RefreshSkillHub>(),
        hasLength(1),
      );

      pluginSource.replace(pluginProjection(PresentationPhase.loading));
      await tester.pump();
      // The plugin shelf renders its own inline loading, never hiding the
      // rest of the page behind a spinner.
      expect(find.byKey(const Key('agent-hub-detail-codex')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow large-text detail renders the single page without overflow',
    (tester) async {
      final skillFixture = SkillHubBindingFixture(skills: const []);
      addTearDown(skillFixture.dispose);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpHub(
        tester,
        _harness(
          _FakeHubEngine(),
          skills: skillFixture.binding,
          locale: const Locale('zh'),
          presetId: 'lico-taro-waffle',
        ),
      );
      await _openDetail(tester, 'codex');
      await tester.binding.setSurfaceSize(const Size(360, 640));
      await tester.pump();
      await tester.pump();
      // No segmented selector at any width: the page scrolls vertically.
      expect(find.byType(AgentHubDetailTabs), findsNothing);
      expect(find.text('概览'), findsNothing);
      expect(find.byKey(const Key('agent-hub-detail-codex')), findsOneWidget);
      expect(tester.takeException(), isNull);

      skillFixture.receivedIntents.clear();
      await tester.tap(find.byKey(const Key('agent-hub-refresh')));
      await tester.pump();
      expect(
        skillFixture.receivedIntents.whereType<RefreshSkillHub>(),
        hasLength(1),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('detail keeps Agent skills usable while plugins are loading', (
    tester,
  ) async {
    final skillFixture = SkillHubBindingFixture(
      skills: [
        skillHubFixtureSkill(
          id: 'codex-review',
          name: 'Codex Review',
          isPublic: false,
          path: '/synthetic/skills/codex-review',
          agents: const [SkillAgentProjection(id: 'codex', label: 'Codex')],
        ),
        skillHubFixtureSkill(
          id: 'copilot-review',
          name: 'GitHub Copilot Review',
          isPublic: false,
          path: '/synthetic/skills/copilot-review',
          agents: const [
            SkillAgentProjection(id: 'copilot', label: 'GitHub Copilot'),
          ],
        ),
      ],
    );
    final effects = SemanticEffectChannel<PluginManagementEffect>();
    addTearDown(skillFixture.dispose);
    addTearDown(effects.dispose);
    final plugins = PluginManagementBinding(
      projection: _StaticProjection(
        PluginManagementProjection(
          plugins: const [],
          workflows: const [],
          phase: PresentationPhase.loading,
        ),
      ),
      intents: SemanticIntentChannel<PluginManagementIntent>((_) {}),
      effects: effects,
    );
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(),
        plugins: plugins,
        skills: skillFixture.binding,
      ),
    );
    await _openDetail(tester, 'codex');
    await tester.pump();
    await tester.pump();
    // The plugin shelf loads inline while the skill shelf already renders
    // the skills linked to this agent — no tab switching, no buried pages.
    expect(find.text('No plugins available for this agent'), findsNothing);
    expect(
      find.byKey(const Key('agent-hub-skill-card-codex-review')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('agent-hub-skill-card-copilot-review')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chat on an installed card selects that conversation agent', (
    tester,
  ) async {
    final opened = <String>[];
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(ownedIds: const {'codex'}),
        onOpenAgent: opened.add,
      ),
    );

    await tester.tap(find.byKey(const Key('agent-hub-open-codex')));
    await tester.pump();
    expect(opened, ['codex']);
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('footer actions do not open the agent detail page', (
    tester,
  ) async {
    await _pumpHub(tester, _harness(_FakeHubEngine()));

    await tester.tap(find.byKey(const Key('agent-hub-install-codex')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-install-dialog')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  _registerHubActions();
}

AgentHubOperationResult _stubResult(
  AgentHubLifecycleAction action,
  String recipeId,
) {
  return AgentHubOperationResult(
    status: AgentHubOperationStatus.failed,
    action: action,
    recipeId: recipeId,
    nativeStatus: 'failed',
    events: const ['failed'],
  );
}

mixin _StubHubCatalog implements AgentHubEnginePort {
  @override
  AgentHubCatalogSnapshot? get cachedCatalog => null;

  @override
  Future<AgentHubOperationResult> plan(AgentHubPlanRequest request) async {
    return _stubResult(AgentHubLifecycleAction.plan, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> confirm(
    AgentHubConfirmRequest request,
  ) async {
    return _stubResult(AgentHubLifecycleAction.confirm, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> install(
    AgentHubInstallRequest request,
  ) async {
    return _stubResult(AgentHubLifecycleAction.install, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> update(AgentHubUpdateRequest request) async {
    return _stubResult(AgentHubLifecycleAction.update, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> uninstall(
    AgentHubUninstallRequest request,
  ) async {
    return _stubResult(AgentHubLifecycleAction.uninstall, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> verify(AgentHubVerifyRequest request) async {
    return _stubResult(AgentHubLifecycleAction.verify, request.recipeId);
  }

  @override
  Future<AgentHubOperationResult> rescan(AgentHubRescanRequest request) async {
    return _stubResult(AgentHubLifecycleAction.rescan, request.recipeId);
  }
}

final class _FailedCatalogEngine
    with _StubHubCatalog
    implements AgentHubEnginePort {
  const _FailedCatalogEngine();

  @override
  Future<AgentHubCatalogSnapshot> catalog({
    String recipeId = '',
    bool live = false,
  }) async {
    return const AgentHubCatalogSnapshot(recipes: [], ok: false);
  }
}

final class _ThrowingCatalogEngine
    with _StubHubCatalog
    implements AgentHubEnginePort {
  const _ThrowingCatalogEngine();

  @override
  Future<AgentHubCatalogSnapshot> catalog({
    String recipeId = '',
    bool live = false,
  }) async {
    throw StateError('native catalog failed');
  }
}

int _summaryLineCount(List<TextBox> boxes) {
  final tops = boxes.map((box) => box.top).toList()..sort();
  var count = 0;
  var last = -100.0;
  for (final top in tops) {
    if (top - last > 12) {
      count++;
      last = top;
    }
  }
  return count;
}

final class _MutableProjection<P> implements ProjectionSource<P> {
  _MutableProjection(this.current);
  @override
  P current;
  final _updates = StreamController<ProjectionUpdate<P>>.broadcast(sync: true);
  @override
  Stream<ProjectionUpdate<P>> get changes => _updates.stream;
  void replace(P next) {
    current = next;
    _updates.add(ProjectionUpdate(next));
  }

  Future<void> close() => _updates.close();
}
