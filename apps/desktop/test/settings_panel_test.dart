import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presentation_contract/presentation_contract.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/contracts/appearance/appearance_preset_config.dart';
import 'package:licoup/src/contracts/presentation/built_in_layout_spec.dart';
import 'package:licoup/src/contracts/presentation/layout_environment.dart';
import 'package:licoup/src/contracts/presentation/layout_state_namespace.dart';
import 'package:licoup/src/contracts/presentation/presentation_preferences.dart';

import 'package:licoup/src/contracts/presentation/semantic_destination.dart';
import 'package:licoup/src/frontend/features/settings/ui/settings_panel.dart';
import 'package:licoup/src/frontend/features/settings/ui/settings_panel_widgets.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/layout/layout_scope.dart';
import 'package:licoup/src/frontend/layout/layout_state_port.dart';
import 'package:licoup/src/frontend/layout/layout_visual_tokens.dart';
import 'package:licoup/src/frontend/shared/ui/directory_path_field.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/presentation/settings/settings_binding.dart';
import 'package:licoup/src/presentation/settings/settings_intent.dart';
import 'package:licoup/src/presentation/settings/settings_inputs.dart';
import 'package:licoup/src/presentation/settings/settings_projection.dart';
import 'package:licoup/src/presentation/presentation_semantics.dart';
import 'package:licoup/src/frontend/features/settings/ui/client_resource_usage_card.dart';

import 'fixtures/settings_binding_fixture.dart';
import 'fixtures/settings_presentation_fixture.dart';
import 'layout/fixtures/layout_scoped_state_fixture.dart';
import 'layout/layout_host_test_fixtures.dart';
import 'layout/fixtures/layout_destination_presentation_fixture.dart';
import 'support/bundled_font_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledVisualFonts);
  testWidgets('segmented control labels keep the theme font family', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLicoTheme(
          presetId: AppearancePresetIds.taroWaffle,
          platformBrightness: Brightness.light,
        ),
        home: Scaffold(
          body: SettingsSegmentedControl<int>(
            segments: const [
              (value: 0, label: 'Light'),
              (value: 1, label: 'Dark'),
            ],
            selected: 0,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    for (final label in ['Light', 'Dark']) {
      final element = tester.element(find.text(label));
      final family = Theme.of(element).textTheme.bodyMedium?.fontFamily;
      expect(family, isNotNull);
      expect(DefaultTextStyle.of(element).style.fontFamily, family);
    }
  });

  testWidgets('language picker dispatches a semantic locale intent', (
    tester,
  ) async {
    final fixture = _settingsFixture(locale: 'zh');
    await _pumpSettings(tester, fixture, locale: const Locale('zh'));

    expect(find.text('语言'), findsOneWidget);
    expect(find.byKey(const Key('settings-locale-dropdown')), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-locale-dropdown')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('English').last);
    await tester.pump();

    final localeIntent = fixture.intents.values
        .whereType<SetLocalePreference>()
        .single;
    expect(localeIntent.preference, 'en');
  });

  testWidgets('appearance and layout preserve existing control hierarchy', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, locale: const Locale('zh'));

    expect(find.text('主题配色'), findsOneWidget);
    expect(
      find.byKey(const Key('settings-appearance-dropdown')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('appearance-day-night-toggle')),
      findsOneWidget,
    );
    expect(find.text('跟随系统'), findsNWidgets(2));
    expect(find.text('明亮'), findsOneWidget);
    expect(find.text('暗黑'), findsOneWidget);
    expect(find.text('减少动态效果'), findsOneWidget);
    expect(find.byKey(const Key('settings-reduce-motion')), findsOneWidget);
    expect(find.bySemanticsLabel('界面布局'), findsOneWidget);
    final dropdowns = tester
        .widgetList<SettingsDropdownList<String>>(
          find.byType(SettingsDropdownList<String>),
        )
        .toList();
    expect(dropdowns, hasLength(3));
    expect(find.text('加载动画'), findsOneWidget);
    expect(find.text('简单转圈（默认）'), findsOneWidget);
    final loading = tester.widget<SettingsDropdownList<String>>(
      find.byKey(const Key('settings-loading-effect-dropdown')),
    );
    loading.onSelected('static');
    expect(fixture.intents.values.last, isA<SetLoadingEffectPreference>());
    expect(dropdowns.every((dropdown) => !dropdown.locked), isTrue);
  });

  testWidgets('storage paths and archive section remain reachable', (
    tester,
  ) async {
    final fixture = _settingsFixture(
      snapshotRoot: 'test-data/licoup/native-conversation-snapshots',
    );
    await _pumpSettings(tester, fixture, height: 1400);
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('LicoUp Backup Directory'),
      360,
      scrollable: scrollable,
    );
    expect(find.text('LicoUp Data Directory'), findsOneWidget);
    expect(find.text('LicoUp Backup Directory'), findsOneWidget);
    expect(
      find.text('test-data/licoup/native-conversation-snapshots'),
      findsOneWidget,
    );
  });

  testWidgets(
    'a mounted plan contribution renders through its compiled primitive view',
    (tester) async {
      final fixture = _settingsFixture(
        planContributions: [
          MountedContribution(
            id: 'org.licoland.appearance.synthetic/status',
            primitive: DeclarativePrimitive.text,
            inputs: const {'text': 'Synthetic appearance package is serving'},
          ),
        ],
      );
      await _pumpSettings(tester, fixture);

      expect(
        find.byKey(const Key('settings-plan-contributions')),
        findsOneWidget,
        reason: 'the mounted revision reaches the surface',
      );
      expect(
        find.byKey(
          const Key('host-text-org.licoland.appearance.synthetic/status'),
        ),
        findsOneWidget,
        reason: 'the compiled primitive view renders it',
      );
      expect(
        find.text('Synthetic appearance package is serving'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a plan that mounted nothing contributes no surface', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture);

    expect(find.byKey(const Key('settings-plan-contributions')), findsNothing);
  });

  testWidgets('retained data root moves to Trash only after confirmation', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    // The startup section can mount behind the dialog as the list lays out.
    // This fixture never finishes loading on its own, so its spinner would keep
    // pumpAndSettle waiting even after the dialog transition completes.
    final autostart = fixture.presentation.autostart;
    autostart.publish(
      autostart.value.copyWith(
        phase: SettingsAutostartPhase.ready,
        supported: true,
      ),
    );
    final storage = fixture.presentation.storage.value;
    fixture.presentation.storage.publish(
      SettingsStorageInputs(
        portableDataPath: storage.portableDataPath,
        portableDataSource: 'saved',
        previousDataHomePath: '/synthetic/previous-root',
        previousDataHomeAvailable: true,
        snapshotRootPath: storage.snapshotRootPath,
        savingSnapshotRoot: false,
      ),
    );
    await _pumpSettings(tester, fixture, height: 1400);

    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    final cleanup = find.byKey(
      const Key('settings-data-home-cleanup-previous'),
    );
    await tester.scrollUntilVisible(cleanup, 360, scrollable: scrollable);
    await tester.ensureVisible(cleanup);
    await tester.pumpAndSettle();
    expect(
      find.text('Original folder retained: /synthetic/previous-root'),
      findsOneWidget,
    );
    final relocate = find.byKey(const Key('settings-data-home-relocate'));
    await tester.ensureVisible(relocate);
    expect(tester.widget<FilledButton>(relocate).onPressed, isNotNull);
    expect(tester.widget<OutlinedButton>(cleanup).onPressed, isNotNull);

    await tester.tap(cleanup);
    await tester.pumpAndSettle();
    expect(
      find.text('Move the original data folder to Trash?'),
      findsOneWidget,
    );
    expect(
      find.text(
        '“/synthetic/previous-root” will be moved to the system Trash. Your current LicoUp data folder will not change.',
      ),
      findsOneWidget,
    );
    expect(
      fixture.intents.values.whereType<CleanupPreviousDataHome>(),
      isEmpty,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Move original folder to Trash'),
      ),
    );
    await tester.pump();

    final cleanupIntent = fixture.intents.values
        .whereType<CleanupPreviousDataHome>()
        .single;
    expect(cleanupIntent.expectedPreviousRootPath, '/synthetic/previous-root');
  });

  testWidgets('backup directory open intent retains the edited path', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, height: 1400);
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    final backupField = find.byWidgetPredicate(
      (widget) =>
          widget is DirectoryPathField &&
          widget.title == 'LicoUp Backup Directory',
    );
    await tester.scrollUntilVisible(backupField, 360, scrollable: scrollable);
    await tester.enterText(
      find.descendant(of: backupField, matching: find.byType(TextField)),
      'test-data/licoup/edited-backups',
    );
    await tester.tap(
      find.descendant(
        of: backupField,
        matching: find.byIcon(Icons.open_in_new_outlined),
      ),
    );
    await tester.pump();

    final intent = fixture.intents.values
        .whereType<OpenSettingsDirectory>()
        .single;
    expect(intent.directory, SettingsDirectory.conversationSnapshots);
    expect(intent.path, 'test-data/licoup/edited-backups');
  });

  testWidgets('settings sidebar keeps the canonical section order', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(
      tester,
      fixture,
      locale: const Locale('zh'),
      height: 1400,
    );
    const expected = ['通用', '外观', '更新', '启动', '存储', '诊断', '归档'];
    final labels = tester
        .widgetList<Text>(find.byType(Text))
        .where((candidate) => candidate.style?.fontSize == 12.5)
        .map((candidate) => candidate.data)
        .whereType<String>()
        .toList();
    expect(labels, expected);
  });

  testWidgets('settings sidebar reaches a lazy intermediate section', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, height: 720);

    await tester.tap(find.text('Startup').first);
    // Sections install their regions asynchronously, so the lazy travel may
    // re-align while heights settle; pump until the target is visible.
    for (
      var frame = 0;
      frame < 120 && !tester.any(find.text('Enable auto-start'));
      frame += 1
    ) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Enable auto-start'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scroll offset persists when the panel unmounts mid-drag', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    addTearDown(fixture.source.dispose);
    addTearDown(fixture.presentation.dispose);
    final scopedState = buildLayoutScopedStateFixture(
      profile: BuiltInLayoutSpec.dashboard,
      surface: LayoutRuntimeSurface.desktop,
      stateNamespaces: BuiltInLayoutSpec.dashboardDesktopStateNamespaces,
      destination: ClientSection.settings,
    );

    Widget host(Widget child) => MaterialApp(
      builder: (context, child) =>
          FixtureLayoutPresentationScope(child: child!),
      locale: const Locale('en'),
      supportedLocales: LicoStrings.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: buildLicoTheme(
        platformBrightness: Brightness.dark,
      ).copyWith(platform: TargetPlatform.macOS),
      home: LayoutScope(
        profileId: scopedState.profileId,
        environment: LayoutEnvironment.fromConstraints(
          surface: LayoutRuntimeSurface.desktop,
          width: 980,
          height: 720,
          textScale: 1,
        ),
        restorationNamespace: 'dashboard.desktop',
        tokens: LayoutVisualTokens(
          spacingUnit: 4,
          density: 1,
          cardRadius: 12,
          elevation: 0,
          navigationExtent: 72,
          contentMaxWidth: 960,
          typographyScale: 1,
          motionDuration: Duration.zero,
        ),
        state: scopedState,
        child: Scaffold(body: SizedBox(width: 980, height: 720, child: child)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: fixture.presentation.overrides,
        child: host(
          SettingsPanel(
            binding: fixture.binding,
            layoutRegistry: buildFixtureLayoutRuntime().registry,
          ),
        ),
      ),
    );
    await tester.pump();

    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    // A drag that never releases never emits a ScrollEndNotification, so the
    // only persist path left is the panel's dispose — which runs after the
    // Scrollable below it has already detached the controller.
    final gesture = await tester.startGesture(tester.getCenter(scrollable));
    await gesture.moveBy(const Offset(0, -240));
    await tester.pump();

    await tester.pumpWidget(
      ProviderScope(
        overrides: fixture.presentation.overrides,
        child: host(const SizedBox.shrink()),
      ),
    );
    await tester.pump();
    await gesture.up();

    final stored = scopedState.readIfDeclared(
      LayoutStateChannels.settingsScroll,
    );
    expect(stored, isA<LayoutScrollState>());
    expect((stored! as LayoutScrollState).offset, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark appearance keeps the existing brightness filter', (
    tester,
  ) async {
    final fixture = _settingsFixture(
      appearanceId: AppearancePresetIds.starlitGold,
    );
    await _pumpSettings(tester, fixture, height: 460);

    final dropdown = tester.widget<SettingsDropdownList<String>>(
      find.byKey(const Key('settings-appearance-dropdown')),
    );
    expect(dropdown.locked, isFalse);
    expect(dropdown.enabled, isTrue);
    expect(
      dropdown.items.map((item) => item.value).toSet().intersection(const {
        'default-system',
        'lico-starlit-gold',
        'lico-taro-waffle',
      }),
      const {'lico-starlit-gold'},
    );
    expect(
      find.text(
        dropdown.items
            .singleWhere(
              (item) => item.value == AppearancePresetIds.starlitGold,
            )
            .label,
      ),
      findsOneWidget,
    );
  });

  testWidgets('settings index follows scroll and returns to General', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, height: 720);
    final colors = tester.element(find.byType(SettingsPanel)).licoColors;

    Color? indexForeground(String label) => tester
        .widgetList<Text>(find.text(label))
        .where((candidate) => candidate.style?.fontSize == 12.5)
        .firstOrNull
        ?.style
        ?.color;

    // Selected index rows render in the shared selection ink, not a
    // filled-surface tone.
    expect(indexForeground('General'), colors.selectionInk);
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Archived conversations'),
      360,
      scrollable: scrollable,
    );
    await tester.drag(scrollable, const Offset(0, -240));
    await tester.pump(const Duration(milliseconds: 500));
    expect(indexForeground('General'), isNot(colors.selectionInk));

    await tester.tap(find.text('General').first);
    await tester.pump(const Duration(milliseconds: 500));
    // Selected index rows render in the shared selection ink, not a
    // filled-surface tone.
    expect(indexForeground('General'), colors.selectionInk);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unrelated catalog changes preserve mounted settings controls', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture);
    final localeBefore = tester.widget(
      find.byKey(const Key('settings-locale-dropdown')),
    );
    final appearanceBefore = tester.widget(
      find.byKey(const Key('settings-appearance-dropdown')),
    );
    final layoutBefore = tester.widget(
      find.byKey(const Key('layout-profile-selector')),
    );
    fixture.presentation.publishProjection(
      settingsProjectionFixture(
        catalog: const SettingsCatalogProjection(
          phase: SettingsCatalogPhase.reconciling,
          reasonCode: 'catalog_changed',
          busy: true,
          partitionCount: 2,
          pendingInvalidationCount: 1,
          appliedCohortCount: 3,
          uiObservedRevision: 9,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(
      identical(
        tester.widget(find.byKey(const Key('settings-locale-dropdown'))),
        localeBefore,
      ),
      isTrue,
    );
    expect(
      identical(
        tester.widget(find.byKey(const Key('settings-appearance-dropdown'))),
        appearanceBefore,
      ),
      isTrue,
    );
    expect(
      identical(
        tester.widget(find.byKey(const Key('layout-profile-selector'))),
        layoutBefore,
      ),
      isTrue,
    );
  });

  testWidgets('layout readiness does not block language or theme controls', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    fixture.presentation.publishProjection(
      settingsProjectionFixture(
        layoutPhase: PresentationPhase.loading,
        phase: PresentationPhase.loading,
      ),
    );
    await _pumpSettings(tester, fixture);
    expect(find.byKey(const Key('layout-selector-loading')), findsOneWidget);
    await tester.tap(find.text('Light'));
    await tester.pump();
    expect(
      fixture.intents.values
          .whereType<SetAppearancePreference>()
          .single
          .presetId,
      AppearancePresetIds.taroWaffle,
    );
    expect(fixture.intents.values.whereType<SetLayoutPreference>(), isEmpty);
  });

  testWidgets(
    'reduce motion follows the system by default and toggles manually',
    (tester) async {
      for (final platform in [TargetPlatform.macOS, TargetPlatform.linux]) {
        final fixture = _settingsFixture();
        await _pumpSettings(tester, fixture, platform: platform);
        final toggleFinder = find.byKey(const Key('settings-reduce-motion'));
        final control = tester
            .widget<SettingsSegmentedControl<ReduceMotionPreference>>(
              toggleFinder,
            );
        expect(control.selected, ReduceMotionPreference.system);
        await tester.tap(
          find.descendant(of: toggleFinder, matching: find.text('On')),
        );
        await tester.pump();
        expect(
          fixture.intents.values
              .whereType<SetReduceMotionPreference>()
              .single
              .preference,
          ReduceMotionPreference.on,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets('diagnostics keeps log export without resource cards', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture);
    await tester.tap(find.text('Diagnostics').first);
    // Sections install their regions asynchronously, so the lazy travel may
    // re-align while heights settle; pump until the target is visible.
    for (
      var frame = 0;
      frame < 120 && !tester.any(find.text('Export Logs'));
      frame += 1
    ) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Export Logs'), findsOneWidget);
    expect(find.byKey(const Key('settings-log-export-card')), findsOneWidget);
    expect(
      find.byKey(const Key('settings-section-header-diagnostics')),
      findsOneWidget,
    );
    expect(find.byType(ClientResourceUsageCard), findsNothing);
    expect(find.text('Tools'), findsNothing);
  });

  testWidgets('settings selection controls share one geometry', (tester) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, height: 1400);

    final dropdownSize = tester.getSize(
      find.byKey(const Key('settings-locale-dropdown')),
    );
    expect(dropdownSize.height, settingsControlHeight);
    expect(dropdownSize.width, settingsControlWidth);
    final toggleSize = tester.getSize(
      find.byKey(const Key('appearance-day-night-toggle')),
    );
    expect(toggleSize.height, settingsControlHeight);
    expect(toggleSize.width, settingsControlWidth);

    final reduceMotionSize = tester.getSize(
      find.byKey(const Key('settings-reduce-motion')),
    );
    expect(reduceMotionSize.height, settingsControlHeight);
    expect(reduceMotionSize.width, settingsControlWidth);

    // Every "Follow System" segment fits on one line without ellipsis.
    final followSystemNodes = find.text('Follow System');
    expect(followSystemNodes, findsNWidgets(2));
    for (final element in followSystemNodes.evaluate()) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.byWidget(element.widget),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    }

    // Section headers (15pt w600) lead row titles (13pt w500) and controls (13pt).
    final generalHeaderText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('settings-section-header-general')),
        matching: find.text('General'),
      ),
    );
    expect(generalHeaderText.style?.fontSize, 15);
    expect(generalHeaderText.style?.fontWeight, FontWeight.w600);
    for (final rowLabel in [
      'Language',
      'Brightness',
      'Theme colors',
      'Loading animation',
      'Reduce motion',
    ]) {
      final labelWidget = tester.widget<Text>(find.text(rowLabel));
      expect(labelWidget.style?.fontSize, 13);
      expect(labelWidget.style?.fontWeight, FontWeight.w500);
    }

    // Directory rows echo live state, so no refresh buttons remain anywhere
    // in the settings content.
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('LicoUp Backup Directory'),
      360,
      scrollable: scrollable,
    );
    expect(find.byIcon(Icons.refresh_outlined), findsNothing);
  });

  testWidgets('updates and startup render the shared section header', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    await _pumpSettings(tester, fixture, height: 1400);
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('settings-content-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings-section-header-updates')),
      360,
      scrollable: scrollable,
    );
    expect(
      find.byKey(const Key('settings-section-header-updates')),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings-section-header-startup')),
      360,
      scrollable: scrollable,
    );
    expect(
      find.byKey(const Key('settings-section-header-startup')),
      findsOneWidget,
    );
  });

  testWidgets('an empty theme catalog leaves general and layout available', (
    tester,
  ) async {
    final fixture = _settingsFixture();
    fixture.presentation.publishProjection(
      settingsProjectionFixture(appearancePresets: const []),
    );
    await _pumpSettings(tester, fixture);
    expect(find.byKey(const Key('settings-locale-dropdown')), findsOneWidget);
    expect(find.byKey(const Key('layout-profile-selector')), findsOneWidget);
    expect(
      tester
          .widget<SettingsDropdownList<String>>(
            find.byKey(const Key('settings-appearance-dropdown')),
          )
          .enabled,
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('appearance day/night toggle remains renderer-local', (
    tester,
  ) async {
    var selection = AppearanceBrightnessSelection.dark;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            FixtureLayoutPresentationScope(child: child!),
        locale: const Locale('zh'),
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(),
        home: StatefulBuilder(
          builder: (context, setState) => SettingsDayNightToggleRow(
            selection: selection,
            onChanged: (value) => setState(() => selection = value),
          ),
        ),
      ),
    );
    await tester.tap(find.text('明亮'));
    await tester.pump();
    expect(selection, AppearanceBrightnessSelection.light);
  });
}

({
  SettingsProjectionFixture source,
  RecordingSettingsIntents intents,
  SettingsBinding binding,
  SettingsPresentationFixture presentation,
})
_settingsFixture({
  String appearanceId = AppearancePresetIds.starlitGold,
  String locale = 'system',
  String snapshotRoot = 'test-data/licoup/backups',
  List<MountedContribution> planContributions = const [],
}) {
  final projection = settingsProjectionFixture(
    appearanceId: appearanceId,
    locale: locale,
    snapshotRootPath: snapshotRoot,
  );
  final source = SettingsProjectionFixture(projection);
  final intents = RecordingSettingsIntents();
  return (
    source: source,
    intents: intents,
    binding: settingsBindingFixture(source: source, intents: intents),
    presentation: SettingsPresentationFixture(
      projection: projection,
      planContributions: planContributions,
    ),
  );
}

Future<void> _pumpSettings(
  WidgetTester tester,
  ({
    SettingsProjectionFixture source,
    RecordingSettingsIntents intents,
    SettingsBinding binding,
    SettingsPresentationFixture presentation,
  })
  fixture, {
  Locale locale = const Locale('en'),
  double height = 900,
  TargetPlatform platform = TargetPlatform.macOS,
  bool disableAnimations = false,
}) async {
  addTearDown(fixture.source.dispose);
  addTearDown(fixture.presentation.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: fixture.presentation.overrides,
      child: MaterialApp(
        builder: (context, child) => FixtureLayoutPresentationScope(
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: disableAnimations),
            child: child!,
          ),
        ),
        locale: locale,
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(
          platformBrightness: Brightness.dark,
        ).copyWith(platform: platform),
        home: Scaffold(
          body: SizedBox(
            width: 980,
            height: height,
            child: SettingsPanel(
              binding: fixture.binding,
              layoutRegistry: buildFixtureLayoutRuntime().registry,
            ),
          ),
        ),
      ),
    ),
  );
  // Source observation opens and the runtime's first install both complete
  // asynchronously; the second pump installs the initial frame everywhere.
  await tester.pump();
  await tester.pump();
}
