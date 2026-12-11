part of '../agent_hub_panel_test.dart';

void _registerHubActions() {
  testWidgets('detail shows the full official description and source link', (
    tester,
  ) async {
    await _pumpHub(tester, _harness(_FakeHubEngine()));
    await _openDetail(tester, 'copilot');
    final description = tester.widget<Text>(
      find.byKey(const Key('agent-hub-summary-copilot')),
    );
    expect(description.data, _summaries['copilot']);
    expect(description.maxLines, isNull);
    expect(find.byKey(const Key('agent-hub-visit-copilot')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail keeps the installed version visible', (tester) async {
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(
          ownedIds: const {'codex'},
          installedVersions: const {'codex': '0.147.0'},
        ),
      ),
    );
    await _openDetail(tester, 'codex');

    expect(find.byKey(const Key('agent-hub-channel-codex')), findsNothing);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('agent-hub-version-codex')))
          .data,
      '0.147.0',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Agent Hub Visit label follows LicoStrings locale', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      _harness(_FakeHubEngine(), locale: const Locale('zh')),
    );
    await tester.pump();
    expect(find.byIcon(Icons.open_in_new), findsNothing);
    expect(find.byTooltip('访问官网'), findsNothing);
    expect(find.text('访问官网'), findsNothing);
    expect(find.text('安装'), findsNWidgets(_ids.length));
    expect(find.text('更新'), findsNothing);
    expect(find.text('对话'), findsNothing);
    expect(find.text('打开'), findsNothing);
    expect(find.text('访问'), findsNothing);
    expect(find.text('Visit →'), findsNothing);
    expect(find.text('卸载'), findsNothing);
    expect(find.text('外部安装'), findsNothing);
    expect(find.text('未安装'), findsNWidgets(_ids.length + 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Visit opens the official homepage through the injected opener', (
    tester,
  ) async {
    final opened = <Uri>[];
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(),
        openHomepage: (uri) async {
          opened.add(uri);
        },
      ),
    );
    await _openDetail(tester, 'codex');
    await tester.tap(find.byKey(const Key('agent-hub-visit-codex')));
    await tester.pump();
    expect(opened, [Uri.parse('https://developers.openai.com/codex')]);
    expect(find.text('Unable to open homepage'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Visit fail-closed shows a visible error instead of no-op', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(),
        openHomepage: (_) async => throw StateError('open failed'),
      ),
    );
    await tester.pump();
    await _openDetail(tester, 'codex');
    await tester.tap(find.byKey(const Key('agent-hub-visit-codex')));
    await tester.pump();
    expect(find.text('Unable to open homepage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pane refresh lives in the top bar and rediscovers every card', (
    tester,
  ) async {
    final engine = _FakeHubEngine();
    await _pumpHub(tester, _harness(engine, locale: const Locale('zh')));
    expect(find.byKey(const Key('agent-hub-more-codex')), findsNothing);
    expect(find.text('安装计划'), findsNothing);
    expect(find.text('重新扫描'), findsNothing);
    expect(find.byKey(const Key('agent-hub-top-bar')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-refresh')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-search')), findsNothing);
    expect(find.text('智能体中心'), findsNothing);
    final topBar = tester.getRect(find.byKey(const Key('agent-hub-top-bar')));
    final refresh = tester.getRect(find.byKey(const Key('agent-hub-refresh')));
    expect(refresh.top, greaterThanOrEqualTo(topBar.top));
    expect(refresh.bottom, lessThanOrEqualTo(topBar.bottom));
    expect(
      refresh.right,
      closeTo(topBar.right - LicoContentSpacing.paneInset, 1),
    );
    engine.catalogRecipeIds.clear();
    engine.liveRootRequests = 0;
    await tester.tap(find.byKey(const Key('agent-hub-refresh')));
    await tester.pump();
    await tester.pump();
    expect(engine.actions, isEmpty);
    // Each Agent receives a separate status lookup after the catalog paint.
    expect(engine.catalogRecipeIds.where((id) => id.isEmpty), hasLength(1));
    expect(engine.liveRootRequests, 0);
    expect(
      engine.catalogRecipeIds.where((id) => id.isNotEmpty),
      unorderedEquals(_ids),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the default catalog keeps detected agents first across refresh and remount',
    (tester) async {
      const detected = {'opencode', 'copilot'};
      final engine = _FakeHubEngine(presentIds: detected);
      final controller = AgentHubCatalogController(engine: engine);
      final feature = AgentHubRendererBindingFixture(controller);
      addTearDown(controller.dispose);
      addTearDown(feature.dispose);
      final app = MaterialApp(
        theme: buildLicoTheme(),
        home: Scaffold(body: AgentHubPanel(binding: feature.binding)),
      );
      final expected = [
        'copilot',
        'opencode',
        ..._ids.where((id) => !detected.contains(id)),
      ];
      await _pumpHub(tester, (app, controller));
      await tester.pumpAndSettle();
      expect(_cardOrder(tester), expected);

      await tester.tap(find.byKey(const Key('agent-hub-refresh')));
      await tester.pumpAndSettle();
      expect(_cardOrder(tester), expected);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(_cardOrder(tester), expected);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Agent Hub panel joins plan/confirm/install/verify/rescan through the native port',
    (tester) async {
      final engine = _FakeHubEngine();
      final harness = _harness(engine);
      await _pumpHub(tester, harness);

      final controller = harness.$2;
      final plan = await controller.runLifecycle(
        AgentHubLifecycleAction.plan,
        recipeId: 'codex',
      );
      final confirm = await controller.runLifecycle(
        AgentHubLifecycleAction.confirm,
        recipeId: 'codex',
      );
      final install = await controller.runLifecycle(
        AgentHubLifecycleAction.install,
        recipeId: 'codex',
      );
      final verify = await controller.runLifecycle(
        AgentHubLifecycleAction.verify,
        recipeId: 'copilot',
      );
      final rescan = await controller.runLifecycle(
        AgentHubLifecycleAction.rescan,
        recipeId: 'opencode',
      );
      final update = await controller.runLifecycle(
        AgentHubLifecycleAction.update,
        recipeId: 'codex',
      );
      final uninstall = await controller.runLifecycle(
        AgentHubLifecycleAction.uninstall,
        recipeId: 'codex',
      );
      expect(plan.status, AgentHubOperationStatus.completed);
      expect(confirm.status, AgentHubOperationStatus.completed);
      expect(install.status, AgentHubOperationStatus.completed);
      expect(verify.status, AgentHubOperationStatus.completed);
      expect(rescan.status, AgentHubOperationStatus.completed);
      expect(update.status, AgentHubOperationStatus.completed);
      expect(uninstall.status, AgentHubOperationStatus.completed);
      expect(engine.actions, [
        AgentHubLifecycleAction.plan,
        AgentHubLifecycleAction.confirm,
        AgentHubLifecycleAction.install,
        AgentHubLifecycleAction.verify,
        AgentHubLifecycleAction.rescan,
        AgentHubLifecycleAction.update,
        AgentHubLifecycleAction.uninstall,
      ]);
    },
  );

  testWidgets('list card footer spans the tile bottom under a divider', (
    tester,
  ) async {
    await _pumpHub(tester, _harness(_FakeHubEngine(ownedIds: const {'codex'})));
    await tester.pump();

    final listCard = tester.getRect(
      find.byKey(const Key('agent-hub-card-codex')),
    );
    final open = tester.getRect(find.byKey(const Key('agent-hub-open-codex')));
    // The footer is a flat 36px strip: edge to edge and flush with the card
    // bottom, separated from the content by a hairline divider.
    expect(open.left, closeTo(listCard.left, 1));
    expect(open.right, closeTo(listCard.right, 1));
    expect(open.bottom, closeTo(listCard.bottom, 1));
    expect(open.height, closeTo(36, 2));
    expect(
      find.descendant(
        of: find.byKey(const Key('agent-hub-card-codex')),
        matching: find.byType(Divider),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);

    await _openDetail(tester, 'codex');
    final openAction = tester.getRect(
      find.byKey(const Key('agent-hub-open-codex')),
    );
    expect(openAction.height, greaterThanOrEqualTo(36));
    expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'card badges list detected install forms and titles drop channel suffixes',
    (tester) async {
      await _pumpHub(
        tester,
        _harness(
          _FakeHubEngine(
            ownedIds: const {'codex', 'antigravity'},
            installKinds: const {
              'antigravity': ['desktop', 'cli'],
              'codex': ['cli'],
              'copilot': ['ide'],
              'pi': ['cli', 'plugin'],
              'opencode': ['bogus-kind'],
            },
            displayNames: const {'codex': 'Codex CLI'},
          ),
        ),
      );

      final antigravity = find.byKey(const Key('agent-hub-card-antigravity'));
      expect(
        find.descendant(of: antigravity, matching: find.text('Desktop')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: antigravity, matching: find.text('CLI')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: antigravity, matching: find.text('IDE')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('agent-hub-card-copilot')),
          matching: find.text('IDE'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('agent-hub-card-pi')),
          matching: find.text('Plugin'),
        ),
        findsOneWidget,
      );
      // An unrecognized install form never surfaces as a badge.
      expect(
        find.descendant(
          of: find.byKey(const Key('agent-hub-card-opencode')),
          matching: find.text('bogus-kind'),
        ),
        findsNothing,
      );
      // The channel suffix is a delivery detail, not part of the name.
      final name = tester.widget<Text>(
        find.byKey(const Key('agent-hub-name-codex')),
      );
      expect(name.data, 'Codex');
      expect(find.text('Codex CLI'), findsNothing);
      expect(find.text('AI'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unwired hub engine does not render a Dart recipe catalog', (
    tester,
  ) async {
    await _pumpHub(tester, _harness(const UnwiredAgentHubEngine()));
    expect(find.byKey(const Key('agent-hub-card-codex')), findsNothing);
    expect(find.byKey(const Key('agent-hub-catalog-failed')), findsOneWidget);
    expect(find.text('Scanning...'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'idle Hub cards show terminal presence instead of perpetual scanning',
    (tester) async {
      await _pumpHub(
        tester,
        _harness(
          _FakeHubEngine(
            presentIds: const {'codex'},
            externalIds: const {'copilot'},
            failedIds: const {'pi'},
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pump();

      expect(find.text('扫描中...'), findsNothing);
      expect(find.byKey(const Key('agent-hub-card-busy')), findsNothing);
      expect(find.text('已安装'), findsNWidgets(3));
      expect(find.text('外部安装'), findsNothing);
      expect(find.text('失败'), findsNothing);
      expect(find.text('未安装'), findsNWidgets(8));
      expect(find.text('brew'), findsNothing);
      expect(find.text('npm'), findsNothing);
      expect(find.text('official'), findsNothing);
      expect(find.byKey(const Key('agent-hub-more-codex')), findsNothing);
      expect(find.byKey(const Key('agent-hub-open-codex')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
      expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
      expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
            .onTap,
        isNotNull,
      );
      expect(find.byKey(const Key('agent-hub-open-copilot')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-update-copilot')), findsNothing);
      expect(find.byKey(const Key('agent-hub-install-copilot')), findsNothing);
      expect(
        find.byKey(const Key('agent-hub-uninstall-copilot')),
        findsNothing,
      );
      expect(find.text('安装'), findsNWidgets(_ids.length - 2));
      expect(find.text('更新'), findsNothing);
      expect(find.text('对话'), findsNWidgets(2));
      expect(find.text('打开'), findsNothing);
      expect(find.text('卸载'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'present cards show update and uninstall even when ownership is external',
    (tester) async {
      final engine = _FakeHubEngine(
        presentIds: const {'codex', 'copilot', 'opencode'},
        ownedIds: const {'codex'},
        externalIds: const {'copilot'},
        externalProtectedIds: const {'opencode'},
        installedVersions: const {'codex': '1.2.3'},
      );
      await _pumpHub(tester, _harness(engine));

      expect(find.byKey(const Key('agent-hub-open-codex')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-open-copilot')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-open-opencode')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
      expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
      expect(find.text('1.2.3'), findsNothing);
      expect(find.text('latest'), findsNothing);
      expect(find.text('Install'), findsNWidgets(_ids.length - 3));
      expect(find.text('Update'), findsNothing);
      expect(find.text('Chat'), findsNWidgets(3));
      expect(find.text('Open'), findsNothing);
      expect(find.text('Uninstall'), findsNothing);
      for (final id in ['codex', 'copilot', 'opencode']) {
        expect(find.byKey(Key('agent-hub-open-$id')), findsOneWidget);
        expect(find.byKey(Key('agent-hub-install-$id')), findsNothing);
        expect(find.byKey(Key('agent-hub-update-$id')), findsNothing);
        expect(find.byKey(Key('agent-hub-uninstall-$id')), findsNothing);
        expect(
          tester.widget<InkWell>(find.byKey(Key('agent-hub-open-$id'))).onTap,
          isNotNull,
        );
      }
      expect(find.text('External'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('agent-hub-open-codex')),
          matching: find.byIcon(Icons.chat_bubble_outline),
        ),
        findsOneWidget,
      );

      await _openDetail(tester, 'codex');
      expect(find.text('1.2.3'), findsOneWidget);
      expect(
        find.byKey(const Key('agent-hub-uninstall-codex')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('agent-hub-uninstall-codex')),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.byKey(const Key('agent-hub-channel-codex')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('absent cards leave version blank and never show 未知', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      _harness(
        _FakeHubEngine(
          ownedIds: const {'codex'},
          installedVersions: const {'codex': '0.147.0'},
        ),
        locale: const Locale('zh'),
      ),
    );

    expect(find.text('0.147.0'), findsNothing);
    expect(find.byKey(const Key('agent-hub-version-codex')), findsNothing);
    await _openDetail(tester, 'codex');
    expect(find.text('0.147.0'), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-version-codex')), findsOneWidget);
    expect(find.byKey(const Key('agent-hub-version-copilot')), findsNothing);
    expect(find.text('未知'), findsNothing);
    expect(find.text('unknown'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cache paints immediately then locks actions until the live batch resolves',
    (tester) async {
      final pending = Completer<AgentHubCatalogSnapshot>();
      final liveGate = Completer<void>();
      final cached = _snapshot(ownedIds: const {'codex'});
      final engine = _FakeHubEngine(
        ownedIds: const {'codex'},
        seedCache: cached,
        catalogFuture: pending.future,
        liveDelay: liveGate,
      );
      await tester.binding.setSurfaceSize(const Size(1000, 720));
      tester.view.devicePixelRatio = 1;
      addTearDown(() async {
        tester.view.resetDevicePixelRatio();
        await tester.binding.setSurfaceSize(null);
      });
      final harness = _harness(engine);
      await tester.pumpWidget(harness.$1);
      await tester.pump();

      // The cached projection paints immediately; the explicit refresh locks
      // every card behind the pending catalog and the batched live pass.
      await tester.tap(find.byKey(const Key('agent-hub-refresh')));
      await tester.pump();

      expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
      expect(find.byKey(const Key('agent-hub-loading')), findsNothing);
      expect(find.byKey(const Key('agent-hub-top-bar')), findsOneWidget);
      expect(
        find.byKey(const Key('agent-hub-card-loading-codex')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
            .onTap,
        isNull,
      );
      expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-install-copilot')))
            .onTap,
        isNull,
      );

      pending.complete(cached);
      await tester.pump();
      await tester.pump();

      // Still locked: the live batch has not landed yet.
      expect(
        find.byKey(const Key('agent-hub-card-loading-codex')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
            .onTap,
        isNull,
      );

      // One batched resolution unlocks every card together.
      liveGate.complete();
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('agent-hub-card-loading-codex')),
        findsNothing,
      );
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
            .onTap,
        isNotNull,
      );
      expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);
      expect(
        find.byKey(const Key('agent-hub-card-loading-copilot')),
        findsNothing,
      );
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-install-copilot')))
            .onTap,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'update stays disabled when native says updateAvailable is false',
    (tester) async {
      await _pumpHub(
        tester,
        _harness(
          _FakeHubEngine(
            ownedIds: const {'codex'},
            installedVersions: const {'codex': '0.42.1'},
            latestVersions: const {'codex': '0.42.1'},
          ),
        ),
      );

      expect(find.text('0.42.1'), findsNothing);
      expect(find.text('latest'), findsNothing);
      expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
            .onTap,
        isNotNull,
      );
      expect(find.byKey(const Key('agent-hub-uninstall-codex')), findsNothing);

      await _openDetail(tester, 'codex');
      expect(find.text('0.42.1'), findsOneWidget);
      // The update action only renders when the native inventory reports an
      // update — an up-to-date install shows no disabled update button.
      expect(find.byKey(const Key('agent-hub-update-codex')), findsNothing);
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const Key('agent-hub-uninstall-codex')),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('update is tappable only when native updateAvailable is true', (
    tester,
  ) async {
    final engine = _FakeHubEngine(
      ownedIds: const {'codex'},
      updateAvailableIds: const {'codex'},
      installedVersions: const {'codex': '0.42.1'},
      latestVersions: const {'codex': '0.43.0'},
    );
    await _pumpHub(tester, _harness(engine));

    expect(find.text('0.42.1'), findsNothing);
    expect(find.text('latest'), findsNothing);
    expect(find.byKey(const Key('agent-hub-install-codex')), findsNothing);
    // An installed agent with an update splits the footer evenly: update on
    // the left, chat on the right, both enabled.
    final cardRect = tester.getRect(
      find.byKey(const Key('agent-hub-card-codex')),
    );
    final updateRect = tester.getRect(
      find.byKey(const Key('agent-hub-update-codex')),
    );
    final openRect = tester.getRect(
      find.byKey(const Key('agent-hub-open-codex')),
    );
    expect(updateRect.left, closeTo(cardRect.left, 1));
    expect(openRect.right, closeTo(cardRect.right, 1));
    expect(updateRect.width, closeTo(openRect.width, 2));
    expect(openRect.left, greaterThan(updateRect.left));
    expect(updateRect.bottom, closeTo(cardRect.bottom, 1));
    expect(openRect.bottom, closeTo(cardRect.bottom, 1));
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('agent-hub-update-codex')))
          .onTap,
      isNotNull,
    );
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('agent-hub-open-codex')))
          .onTap,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('agent-hub-update-codex')));
    await tester.pump();
    expect(find.byKey(const Key('agent-hub-detail-codex')), findsNothing);
    expect(engine.actions, [AgentHubLifecycleAction.update]);
    expect(engine.lastRecipeId, 'codex');
    expect(tester.takeException(), isNull);
  });

  testWidgets('uninstall requires the typed display name before apply', (
    tester,
  ) async {
    final engine = _FakeHubEngine(ownedIds: const {'codex'});
    await _pumpHub(tester, _harness(engine, locale: const Locale('zh')));
    await _openDetail(tester, 'codex');

    await tester.tap(find.byKey(const Key('agent-hub-uninstall-codex')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-hub-uninstall-dialog')), findsOneWidget);
    expect(find.text('请输入 Codex 以确认'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('agent-hub-uninstall-confirm')),
          )
          .onPressed,
      isNull,
    );
    expect(engine.actions, isEmpty);

    await tester.enterText(
      find.byKey(const Key('agent-hub-uninstall-name-field')),
      'copilot',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('agent-hub-uninstall-confirm')),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(
      find.byKey(const Key('agent-hub-uninstall-name-field')),
      'Codex',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('agent-hub-uninstall-confirm')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('agent-hub-uninstall-confirm')));
    await tester.pump();
    expect(engine.actions, [AgentHubLifecycleAction.uninstall]);
    expect(engine.lastRecipeId, 'codex');
    expect(tester.takeException(), isNull);
  });

  testWidgets('install picker installs directly and shows progress in place', (
    tester,
  ) async {
    final gate = Completer<void>();
    final engine = _FakeHubEngine(lifecycleGate: gate);
    await _pumpHub(tester, _harness(engine));

    await tester.tap(find.byKey(const Key('agent-hub-install-codex')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('agent-hub-install-dialog')), findsOneWidget);
    expect(find.text('Download source'), findsOneWidget);
    expect(find.text('Command to run'), findsOneWidget);
    expect(find.text('https://example.com/codex'), findsOneWidget);
    expect(find.text('brew install --cask codex'), findsOneWidget);
    final versionField = tester.widget<ApplePopupSelect<String>>(
      find.byKey(const Key('agent-hub-install-version')),
    );
    expect(versionField.value, 'latest');
    await tester.tap(find.byKey(const Key('agent-hub-install-start')));
    await tester.pump();
    // No second confirmation: the same dialog morphs into its progress state.
    expect(
      find.byKey(const Key('agent-hub-install-confirm-dialog')),
      findsNothing,
    );
    expect(find.byKey(const Key('agent-hub-install-progress')), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(engine.actions, [
      AgentHubLifecycleAction.plan,
      AgentHubLifecycleAction.confirm,
      AgentHubLifecycleAction.install,
    ]);
    expect(engine.lastRecipeId, 'codex');
    expect(engine.lastChannelId, 'homebrew');
    expect(engine.lastVersion, 'latest');
    // The completed install closes the dialog on its own.
    expect(find.byKey(const Key('agent-hub-install-dialog')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cards stay on cached catalog when a later refresh never completes',
    (tester) async {
      final pending = Completer<AgentHubCatalogSnapshot>();
      await _pumpHub(
        tester,
        _harness(
          _FakeHubEngine(seedCache: _snapshot(), catalogFuture: pending.future),
          locale: const Locale('zh'),
        ),
      );

      expect(find.byKey(const Key('agent-hub-card-codex')), findsOneWidget);
      expect(find.text('扫描中...'), findsNothing);
      expect(find.byKey(const Key('agent-hub-card-busy')), findsNothing);
      expect(find.text('未安装'), findsNWidgets(_ids.length + 1));
      expect(find.text('外部安装'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed catalog leaves scanning and shows a failure', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      _harness(const _FailedCatalogEngine(), locale: const Locale('zh')),
    );

    expect(find.byKey(const Key('agent-hub-loading')), findsNothing);
    expect(find.byKey(const Key('agent-hub-catalog-failed')), findsOneWidget);
    expect(find.text('扫描中...'), findsNothing);
    expect(find.byKey(const Key('agent-hub-card-codex')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('thrown catalog leaves scanning and shows a failure', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      _harness(const _ThrowingCatalogEngine(), locale: const Locale('zh')),
    );

    expect(find.byKey(const Key('agent-hub-catalog-failed')), findsOneWidget);
    expect(find.text('扫描中...'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
