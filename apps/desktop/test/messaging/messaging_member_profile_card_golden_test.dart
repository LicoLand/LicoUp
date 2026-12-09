import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/bundled_font_loader.dart';
import 'support/member_profile_card_test_support.dart';

void main() {
  testWidgets('member profile card matches the demo anatomy', (tester) async {
    await pumpMemberProfileCardTestPanel(
      tester,
      onOpenMemberHistory: (_, _) {},
      onSelfMascotChanged: (_) {},
      onOpenSettings: () {},
    );
    await tester.tap(find.byKey(const Key('canonical-group-member-codex')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const Key('member-profile-card-codex')),
      matchesGoldenFile('goldens/member_profile_agent.png'),
    );
  });

  testWidgets('expanded self profile shows the mascot picker and device', (
    tester,
  ) async {
    await loadBundledVisualFonts();
    await pumpMemberProfileCardTestPanel(
      tester,
      onSelfMascotChanged: (_) {},
      onOpenSettings: () {},
    );
    await tester.tap(find.byKey(const Key('canonical-group-member-self')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('member-profile-card-self'));
    final portraits = find.descendant(of: card, matching: find.byType(Image));
    await tester.runAsync(() async {
      await Future.wait([
        for (final element in portraits.evaluate())
          precacheImage((element.widget as Image).image, element),
      ]);
    });
    await tester.pumpAndSettle();
    for (final raw in tester.widgetList<RawImage>(
      find.descendant(of: card, matching: find.byType(RawImage)),
    )) {
      expect(raw.image, isNotNull);
    }

    // Keep the real row, font and constraints, but never capture the host's
    // device name in a repository image.
    final device = find.descendant(
      of: card,
      matching: find.textContaining('设备 · '),
    );
    final label = tester.renderObject<RenderParagraph>(device);
    label.text = TextSpan(text: '设备 · Studio', style: label.text.style);
    await tester.pump();
    await expectLater(
      card,
      matchesGoldenFile('goldens/member_profile_self.png'),
    );
  });
}
