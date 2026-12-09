import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/frontend/features/settings/ui/archived_conversations_settings_section.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/presentation/settings/settings_effect.dart';
import 'package:licoup/src/presentation/presentation_semantics.dart';
import 'package:licoup/src/presentation/settings/settings_intent.dart';
import 'package:licoup/src/presentation/settings/settings_projection.dart';

import 'fixtures/settings_binding_fixture.dart';
import 'fixtures/settings_presentation_fixture.dart';
import 'layout/fixtures/layout_destination_presentation_fixture.dart';

void main() {
  testWidgets('archive readiness is independent of other settings operations', (
    tester,
  ) async {
    final source = SettingsProjectionFixture(
      settingsProjectionFixture(phase: PresentationPhase.applying),
    );
    final presentation = SettingsPresentationFixture(
      projection: settingsProjectionFixture(phase: PresentationPhase.applying),
    );
    final binding = settingsBindingFixture(source: source);
    addTearDown(source.dispose);
    addTearDown(presentation.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: presentation.overrides,
        child: MaterialApp(
          theme: buildLicoTheme(),
          builder: (context, child) =>
              FixtureLayoutPresentationScope(child: child!),
          home: Scaffold(
            body: ArchivedConversationsSettingsSection(binding: binding),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const Key('archived-conversation-empty')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('archived-conversation-loading')),
      findsNothing,
    );
    presentation.publishProjection(
      settingsProjectionFixture(archivedConversationsLoading: true),
    );
    // The runtime delivers source changes asynchronously so a build never
    // re-enters synchronously; the second pump installs the new frame.
    await tester.pump();
    await tester.pump();
    expect(
      find.byKey(const Key('archived-conversation-loading')),
      findsOneWidget,
    );
  });

  testWidgets('searches and dispatches restore for an archived conversation', (
    tester,
  ) async {
    final archived = const ArchivedConversationProjection(
      id: 'conversation:archived-group',
      title: '设计评审群',
      isGroup: true,
      membershipCount: 3,
      updatedAtUnixMs: 1767234600000,
    );
    final source = SettingsProjectionFixture(
      settingsProjectionFixture(archived: [archived]),
    );
    final presentation = SettingsPresentationFixture(
      projection: settingsProjectionFixture(archived: [archived]),
    );
    final intents = RecordingSettingsIntents();
    final effects = RecordingSettingsEffects();
    final binding = settingsBindingFixture(
      source: source,
      intents: intents,
      effects: effects,
    );
    addTearDown(source.dispose);
    addTearDown(presentation.dispose);
    addTearDown(effects.dispose);

    await tester.binding.setSurfaceSize(const Size(900, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: presentation.overrides,
        child: MaterialApp(
          builder: (context, child) =>
              FixtureLayoutPresentationScope(child: child!),
          locale: const Locale('zh'),
          supportedLocales: LicoStrings.supportedLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: buildLicoTheme(
            platformBrightness: Brightness.dark,
          ).copyWith(platform: TargetPlatform.macOS),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ArchivedConversationsSettingsSection(binding: binding),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('已归档对话'), findsOneWidget);
    expect(find.text('设计评审群'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && widget.data?.startsWith('3 位成员 ·') == true,
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.forum_outlined), findsOneWidget);
    expect(
      intents.values.whereType<RefreshArchivedConversations>(),
      hasLength(1),
    );

    await tester.enterText(
      find.byKey(const Key('archived-conversation-search')),
      '不存在',
    );
    await tester.pump();
    expect(find.text('没有匹配的已归档对话'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('archived-conversation-search')),
      '设计',
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '恢复'));
    await tester.pump();
    final restore = intents.values
        .whereType<RestoreArchivedConversation>()
        .single;
    expect(restore.conversationId, archived.id);

    presentation.publishProjection(settingsProjectionFixture());
    effects.emit(
      ArchivedConversationRestoreCompleted(
        conversationId: archived.id,
        restored: true,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('archived-conversation-list')), findsNothing);
    expect(find.textContaining('设计评审群'), findsOneWidget);
  });
  testWidgets(
    'paginates archived conversations at 10 per page and resets on search',
    (tester) async {
      final archived = List.generate(
        23,
        (index) => ArchivedConversationProjection(
          id: 'conversation:archived-\$index',
          title: '归档会话 $index',
          isGroup: true,
          membershipCount: 2,
          updatedAtUnixMs: 1767234600000 + index,
        ),
      );
      final source = SettingsProjectionFixture(
        settingsProjectionFixture(archived: archived),
      );
      final presentation = SettingsPresentationFixture(
        projection: settingsProjectionFixture(archived: archived),
      );
      final binding = settingsBindingFixture(source: source);
      addTearDown(source.dispose);
      addTearDown(presentation.dispose);

      await tester.binding.setSurfaceSize(const Size(900, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: presentation.overrides,
          child: MaterialApp(
            builder: (context, child) =>
                FixtureLayoutPresentationScope(child: child!),
            locale: const Locale('zh'),
            supportedLocales: LicoStrings.supportedLocales,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            theme: buildLicoTheme(
              platformBrightness: Brightness.dark,
            ).copyWith(platform: TargetPlatform.macOS),
            home: Scaffold(
              body: SingleChildScrollView(
                child: ArchivedConversationsSettingsSection(binding: binding),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      int visibleRowCount() => tester
          .widgetList(
            find.byKey(const Key('archived-conversations-pagination')),
          )
          .length;
      // Count rendered rows via restore buttons.
      int rowCount() => tester
          .widgetList(
            find.byWidgetPredicate(
              (widget) =>
                  widget.key != null &&
                  widget.key.toString().contains(
                    'restore-archived-conversation-',
                  ),
            ),
          )
          .length;
      expect(visibleRowCount(), 1);
      expect(rowCount(), 10);
      expect(find.text('归档会话 0'), findsOneWidget);
      expect(find.text('归档会话 10'), findsNothing);

      await tester.ensureVisible(
        find.byKey(const Key('archived-conversations-next')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('archived-conversations-next')));
      await tester.pump();
      expect(rowCount(), 10);
      expect(find.text('归档会话 10'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('archived-conversations-next')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('archived-conversations-next')));
      await tester.pump();
      expect(rowCount(), 3);
      expect(find.text('归档会话 20'), findsOneWidget);
      expect(find.text('归档会话 23'), findsNothing);

      // Searching resets back to page 1.
      await tester.enterText(
        find.byKey(const Key('archived-conversation-search')),
        '归档会话 2',
      );
      await tester.pump();
      expect(find.text('归档会话 2'), findsWidgets);
      expect(rowCount(), lessThan(10));
    },
  );
}
