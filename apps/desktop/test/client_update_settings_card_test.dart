import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:licoup/src/contracts/client_update_models.dart';
import 'package:licoup/src/frontend/features/settings/ui/client_update_settings_card.dart';
import 'package:licoup/src/frontend/features/settings/ui/settings_control_metrics.dart';
import 'package:licoup/src/frontend/l10n/lico_strings.dart';
import 'package:licoup/src/frontend/shared/ui/lico_radius.dart';
import 'package:licoup/src/frontend/shared/ui/theme.dart';
import 'package:licoup/src/presentation/settings/settings_binding.dart';
import 'package:licoup/src/presentation/settings/settings_intent.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fixtures/settings_binding_fixture.dart';
import 'fixtures/settings_presentation_fixture.dart';
import 'layout/fixtures/layout_destination_presentation_fixture.dart';
import 'support/bundled_font_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadBundledVisualFonts);
  for (final (phase, english, chinese, enabled) in [
    (ClientUpdatePhase.idle, 'Check Update', '检查更新', true),
    (ClientUpdatePhase.updateAvailable, 'Download update', '下载更新', true),
    (ClientUpdatePhase.downloading, 'Downloading…', '正在下载…', false),
    (ClientUpdatePhase.verifying, 'Verifying…', '正在校验…', false),
    (ClientUpdatePhase.downloaded, 'Update and Restart', '更新并重启', false),
    (ClientUpdatePhase.verified, 'Update and Restart', '更新并重启', true),
    (ClientUpdatePhase.applyPlanned, 'Update and Restart', '更新并重启', true),
    (ClientUpdatePhase.blocked, 'Update and Restart', '更新并重启', false),
  ]) {
    testWidgets('${phase.name}: localized action fits both panel widths', (
      tester,
    ) async {
      final key = phase == ClientUpdatePhase.idle
          ? 'client-update-check-github'
          : 'client-update-apply-restart';
      final action = find.byKey(Key(key));
      final spinner = find.descendant(
        of: action,
        matching: find.byType(CircularProgressIndicator),
      );
      addTearDown(() => tester.binding.setSurfaceSize(null));
      for (final (locale, label) in [
        (const Locale('en'), english),
        (const Locale('zh'), chinese),
      ]) {
        final fixture = _fixture(
          ClientUpdateStatus(
            phase: phase,
            runningVersion: '1.0.0-nightly.3',
            runningReleaseTrack: ReleaseTrack.nightly,
            targetReleaseTrack: ReleaseTrack.nightly,
            updateAvailable: phase != ClientUpdatePhase.idle,
            availableVersion: '1.1.0-nightly.4',
          ),
        );
        await _pumpCard(tester, fixture, locale: locale);
        for (final width in [800.0, 360.0]) {
          await tester.binding.setSurfaceSize(Size(width, 700));
          await tester.pump();
          expect(tester.getSize(find.byType(Scaffold)).width, width);
          expect(tester.getSize(action).height, settingsControlHeight);
          expect(
            find.descendant(of: action, matching: find.text(label)),
            findsOneWidget,
          );
          expect(_onPressed(tester, key) != null, enabled);
          if (phase == ClientUpdatePhase.downloading ||
              phase == ClientUpdatePhase.verifying) {
            expect(tester.getSize(spinner), const Size.square(12));
          } else {
            expect(spinner, findsNothing);
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  }

  testWidgets('headline and single action render; advanced stays collapsed', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.idle,
        runningVersion: '0.1.0',
        runningReleaseTrack: ReleaseTrack.nightly,
        targetReleaseTrack: ReleaseTrack.nightly,
      ),
    );
    await _pumpCard(tester, fixture, locale: const Locale('zh'));

    final version = tester.widget<Text>(
      find.byKey(const Key('client-update-version')),
    );
    expect(version.data, '0.1.0');
    final channel = find.byKey(const Key('client-update-channel'));
    expect(tester.widget<Text>(channel).data, 'Nightly');
    expect(_badgeOf(channel), findsOneWidget);
    expect(
      find.ancestor(of: channel, matching: find.byType(InkWell)),
      findsNothing,
    );
    expect(find.byKey(const Key('client-update-status')), findsNothing);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('更新并重启'), findsNothing);
    expect(find.text('下载到本地'), findsNothing);
    expect(find.byKey(const Key('client-update-release-track')), findsNothing);
    expect(find.text(kClientUpdateGithubReleasesUrl), findsNothing);
    expect(_onPressed(tester, 'client-update-check-github'), isNotNull);
    expect(
      fixture.intents.values.whereType<HydrateClientUpdateIdentity>(),
      hasLength(1),
    );

    await _expandAdvanced(tester);
    expect(
      find.byKey(const Key('client-update-release-track')),
      findsOneWidget,
    );
    expect(find.text(kClientUpdateGithubReleasesUrl), findsOneWidget);
    expect(find.text('下载到本地'), findsOneWidget);
    expect(_onPressed(tester, 'client-update-download-local'), isNull);
  });

  testWidgets('nightly selects the stable update track with Stable leading', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.idle,
        runningVersion: '1.2.0-nightly.3',
        runningReleaseTrack: ReleaseTrack.nightly,
        targetReleaseTrack: ReleaseTrack.nightly,
      ),
    );
    await _pumpCard(tester, fixture);
    await _expandAdvanced(tester);
    final trackControl = find.byKey(const Key('client-update-release-track'));
    expect(
      tester
          .getTopLeft(
            find.descendant(of: trackControl, matching: find.text('Stable')),
          )
          .dx,
      lessThan(
        tester
            .getTopLeft(
              find.descendant(of: trackControl, matching: find.text('Nightly')),
            )
            .dx,
      ),
    );
    await tester.tap(find.text('Stable'));
    await tester.pump();
    expect(
      fixture.intents.values
          .whereType<SetClientUpdateReleaseTrack>()
          .single
          .track,
      ReleaseTrack.stable,
    );
  });

  testWidgets('available update starts the download from the primary action', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.updateAvailable,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
        availableVersion: '1.1.0',
        updateAvailable: true,
        githubReleaseUrl:
            'https://github.com/LicoLand/LicoUp/releases/tag/v1.1.0',
      ),
    );
    await _pumpCard(tester, fixture);
    expect(find.text('Version 1.1.0 available'), findsOneWidget);
    expect(find.byKey(const Key('client-update-check-github')), findsNothing);
    expect(_onPressed(tester, 'client-update-apply-restart'), isNotNull);
    await tester.tap(find.byKey(const Key('client-update-apply-restart')));
    expect(
      fixture.intents.values.whereType<DownloadClientUpdate>(),
      hasLength(1),
    );

    await _expandAdvanced(tester);
    expect(_onPressed(tester, 'client-update-download-local'), isNotNull);
    await tester.tap(find.byKey(const Key('client-update-download-local')));
    expect(
      fixture.intents.values.whereType<DownloadClientUpdate>(),
      hasLength(2),
    );
  });

  testWidgets('up-to-date and failed states render status and a quiet retry', (
    tester,
  ) async {
    var fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.upToDate,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
      ),
    );
    await _pumpCard(tester, fixture);
    final currentStatus = tester.widget<Text>(
      find.byKey(const Key('client-update-status')),
    );
    final statusFinder = find.byKey(const Key('client-update-status'));
    expect(_badgeOf(statusFinder), findsOneWidget);
    expect(
      find.ancestor(
        of: statusFinder,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.ancestor(of: statusFinder, matching: find.byType(InkWell)),
      findsNothing,
    );
    expect(currentStatus.data, 'Up to date');
    expect(
      currentStatus.style?.color,
      tester
          .element(find.byKey(const Key('client-update-status')))
          .licoColors
          .success,
    );
    expect(_onPressed(tester, 'client-update-check-github'), isNotNull);
    expect(find.byKey(const Key('client-update-apply-restart')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.failed,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.nightly,
        targetReleaseTrack: ReleaseTrack.nightly,
        errorCode: 'client_update_check_failed',
      ),
    );
    await _pumpCard(tester, fixture, locale: const Locale('zh'));
    expect(find.text('更新失败'), findsOneWidget);
    expect(find.text('无法检查更新，请重试'), findsOneWidget);
    expect(find.text('已是最新版本'), findsNothing);
    expect(_onPressed(tester, 'client-update-check-github'), isNotNull);
  });

  testWidgets('verified update dispatches semantic apply intent', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.verified,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
        availableVersion: '1.1.0',
        updateAvailable: true,
      ),
    );
    await _pumpCard(tester, fixture);
    await tester.tap(find.byKey(const Key('client-update-apply-restart')));
    expect(fixture.intents.values.whereType<ApplyClientUpdate>(), hasLength(1));
  });

  testWidgets('unavailable update metadata is neutral and retryable', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.unavailable,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
        errorCode: 'client_update_metadata_unavailable',
      ),
    );
    await _pumpCard(tester, fixture, locale: const Locale('zh'));
    expect(find.text('暂无更新资料'), findsOneWidget);
    expect(find.text('已是最新版本'), findsNothing);
    final status = tester.widget<Text>(
      find.byKey(const Key('client-update-status')),
    );
    expect(
      status.style?.color,
      tester
          .element(find.byKey(const Key('client-update-status')))
          .licoColors
          .textSecondary,
    );
    expect(_onPressed(tester, 'client-update-check-github'), isNotNull);
  });

  testWidgets('projected admission updates blockers and apply together', (
    tester,
  ) async {
    const verified = ClientUpdateStatus(
      phase: ClientUpdatePhase.verified,
      runningVersion: '1.0.0',
      runningReleaseTrack: ReleaseTrack.stable,
      targetReleaseTrack: ReleaseTrack.stable,
    );
    const blocked = ClientUpdateAdmission(
      decision: ClientUpdateAdmissionDecision.blocked,
      blockers: [
        ClientUpdateBlocker(
          owner: ClientUpdateBlockerOwner.canonicalConversation,
          kind: 'conversation-dispatch',
          identity: 'dispatch-live',
          state: 'claimed',
        ),
      ],
    );
    final fixture = _fixture(verified);
    await _pumpCard(tester, fixture);
    const apply = 'client-update-apply-restart';
    final blockers = find.byKey(const Key('client-update-blockers'));
    final row = find.byKey(
      const Key('client-update-blocker-canonical-conversation-dispatch-live'),
    );
    expect(_onPressed(tester, apply), isNotNull);
    expect(blockers, findsNothing);

    fixture.presentation.publishProjection(
      settingsProjectionFixture(
        clientUpdateStatus: verified.copyWith(admission: blocked),
      ),
    );
    await tester.pumpAndSettle();
    expect(_onPressed(tester, apply), isNull);
    expect(blockers, findsOneWidget);
    expect(row, findsOneWidget);

    fixture.presentation.publishProjection(
      settingsProjectionFixture(
        clientUpdateStatus: verified.copyWith(
          admission: const ClientUpdateAdmission(
            decision: ClientUpdateAdmissionDecision.idle,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(_onPressed(tester, apply), isNotNull);
    expect(blockers, findsNothing);
    expect(row, findsNothing);
  });

  for (final locale in [const Locale('en'), const Locale('zh')]) {
    testWidgets(
      'blocked admission localizes tasks and locks apply (${locale.languageCode})',
      (tester) async {
        final chinese = locale.languageCode == 'zh';
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.binding.setSurfaceSize(const Size(360, 700));
        const identity = 'dispatch-01J00000000000000000000001';
        final fixture = _fixture(
          const ClientUpdateStatus(
            phase: ClientUpdatePhase.blocked,
            runningVersion: '1.0.0',
            runningReleaseTrack: ReleaseTrack.stable,
            targetReleaseTrack: ReleaseTrack.stable,
            availableVersion: '1.1.0',
            updateAvailable: true,
            errorCode: 'client_update_admission_blocked',
          ),
        );
        await _pumpCard(
          tester,
          fixture,
          locale: locale,
          admission: const ClientUpdateAdmission(
            decision: ClientUpdateAdmissionDecision.blocked,
            blockers: [
              ClientUpdateBlocker(
                owner: ClientUpdateBlockerOwner.canonicalConversation,
                kind: 'conversation-dispatch',
                scope: 'conversation-1',
                identity: identity,
                state: 'claimed',
              ),
              ClientUpdateBlocker(
                owner: ClientUpdateBlockerOwner.acativa,
                kind: 'workflow-run',
                identity: 'run-1',
                state: 'running',
              ),
              ClientUpdateBlocker(
                owner: ClientUpdateBlockerOwner.unknown,
                kind: 'future-kind',
                identity: 'record-42',
                state: 'future-state',
              ),
            ],
          ),
        );

        expect(
          find.text(chinese ? '等待未完成的任务' : 'Waiting for unfinished work'),
          findsOneWidget,
        );
        expect(
          find.text(
            chinese
                ? '仍有未完成的任务，更新已锁定。请先停止它们。'
                : 'Unfinished work still blocks this update. Stop it first.',
          ),
          findsOneWidget,
        );
        for (final (ownerCode, owner, kind, state, id) in [
          (
            'canonical-conversation',
            chinese ? '对话' : 'Conversation',
            chinese ? '对话调度任务' : 'Conversation dispatch',
            chinese ? '已认领' : 'Claimed',
            identity,
          ),
          (
            'adaptive-flywheel',
            chinese ? 'Acativa 自动化' : 'Acativa automation',
            chinese ? '工作流运行' : 'Workflow run',
            chinese ? '运行中' : 'Running',
            'run-1',
          ),
          (
            '',
            chinese ? '未知来源' : 'Unknown source',
            chinese ? '未知任务类型' : 'Unknown task type',
            chinese ? '未知状态' : 'Unknown status',
            'record-42',
          ),
        ]) {
          final row = find.byKey(Key('client-update-blocker-$ownerCode-$id'));
          for (final field in [owner, kind, state, id]) {
            expect(
              find.descendant(of: row, matching: find.text(field)),
              findsOneWidget,
            );
          }
          final idText = tester.widget<Text>(
            find.descendant(of: row, matching: find.text(id)),
          );
          expect(idText.maxLines, 1);
          expect(idText.overflow, TextOverflow.ellipsis);
          expect(
            find.descendant(of: row, matching: _badgeOf(find.text(state))),
            findsOneWidget,
          );
        }
        expect(find.text('future-kind'), findsNothing);
        expect(find.text('future-state'), findsNothing);
        expect(_onPressed(tester, 'client-update-apply-restart'), isNull);
        expect(fixture.intents.values.whereType<ApplyClientUpdate>(), isEmpty);
        await _expandAdvanced(tester);
        for (final width in [800.0, 360.0]) {
          await tester.binding.setSurfaceSize(Size(width, 520));
          await tester.pump();
          expect(
            tester
                .renderObject<RenderParagraph>(find.text(identity))
                .didExceedMaxLines,
            width == 360,
          );
          expect(tester.takeException(), isNull);
        }
      },
    );
  }

  testWidgets('an unreadable admission keeps apply locked and says why', (
    tester,
  ) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.blocked,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
        availableVersion: '1.1.0',
        updateAvailable: true,
      ),
    );
    await _pumpCard(
      tester,
      fixture,
      admission: const ClientUpdateAdmission.unavailable(),
    );

    expect(
      find.text(
        'The host could not confirm it is idle, so the update stays locked.',
      ),
      findsOneWidget,
    );
    expect(_onPressed(tester, 'client-update-apply-restart'), isNull);
  });

  testWidgets('a truncated blocker list says more tasks exist', (tester) async {
    final fixture = _fixture(
      const ClientUpdateStatus(
        phase: ClientUpdatePhase.verified,
        runningVersion: '1.0.0',
        runningReleaseTrack: ReleaseTrack.stable,
        targetReleaseTrack: ReleaseTrack.stable,
        availableVersion: '1.1.0',
        updateAvailable: true,
      ),
    );
    await _pumpCard(
      tester,
      fixture,
      admission: const ClientUpdateAdmission(
        decision: ClientUpdateAdmissionDecision.closed,
        truncated: true,
      ),
    );

    expect(find.byKey(const Key('client-update-blockers')), findsOneWidget);
    expect(find.text('Update locked'), findsOneWidget);
    expect(find.text('Ready to restart'), findsNothing);
    expect(
      find.byKey(const Key('client-update-blockers-truncated')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Another maintenance operation holds the switch. The update is locked.',
      ),
      findsOneWidget,
    );
    expect(_onPressed(tester, 'client-update-apply-restart'), isNull);
  });
}

Finder _badgeOf(Finder label) => find.ancestor(
  of: label,
  matching: find.byWidgetPredicate((widget) {
    if (widget is! Container) return false;
    final decoration = widget.decoration;
    return decoration is BoxDecoration &&
        decoration.borderRadius == BorderRadius.circular(LicoRadius.chip) &&
        decoration.border != null;
  }),
);

Future<void> _expandAdvanced(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('client-update-advanced-toggle')));
  await tester.pump();
}

({
  SettingsProjectionFixture source,
  RecordingSettingsIntents intents,
  SettingsBinding binding,
  SettingsPresentationFixture presentation,
})
_fixture(ClientUpdateStatus status) {
  final projection = settingsProjectionFixture(clientUpdateStatus: status);
  final source = SettingsProjectionFixture(projection);
  final intents = RecordingSettingsIntents();
  return (
    source: source,
    intents: intents,
    binding: settingsBindingFixture(source: source, intents: intents),
    presentation: SettingsPresentationFixture(projection: projection),
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  ({
    SettingsProjectionFixture source,
    RecordingSettingsIntents intents,
    SettingsBinding binding,
    SettingsPresentationFixture presentation,
  })
  fixture, {
  Locale locale = const Locale('en'),
  ClientUpdateAdmission admission = const ClientUpdateAdmission(
    decision: ClientUpdateAdmissionDecision.idle,
  ),
}) async {
  addTearDown(fixture.source.dispose);
  addTearDown(fixture.presentation.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: fixture.presentation.overrides,
      child: MaterialApp(
        locale: locale,
        builder: (context, child) =>
            FixtureLayoutPresentationScope(child: child!),
        supportedLocales: LicoStrings.supportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: buildLicoTheme(platformBrightness: Brightness.dark),
        home: Scaffold(
          body: ClientUpdateSettingsCard(
            binding: fixture.binding,
            admission: () => admission,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

VoidCallback? _onPressed(WidgetTester tester, String key) {
  final widget = tester.widget<ButtonStyleButton>(find.byKey(Key(key)));
  return widget.onPressed;
}
