import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/invite/duo_share_card.dart';
import 'package:meetit/features/invite/personality_share_card.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

void main() {
  group('Paylaşım Kartları (DuoShareCard & PersonalityShareCard) — UI & Golden', () {
    testWidgets('DuoShareCard isimleri, tipleri ve % uyumu taşmasız gösterir', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: DuoShareCard(
              me: fakeMe,
              friend: fakeFriendUser,
              compat: 86,
            ),
          ),
        ),
        viewportSize: const Size(DuoShareCard.width, DuoShareCard.height),
        devicePixelRatio: 2.0,
      );
      await pumpFor(tester, const Duration(milliseconds: 400));

      expect(find.text('Salih'), findsOneWidget);
      expect(find.text('Ayşe'), findsOneWidget);
      expect(find.textContaining('86'), findsWidgets);
      expect(tester.takeException(), isNull);

      await expectLater(
        find.byType(DuoShareCard),
        matchesGoldenFile('../goldens/share_cards/duo_share_card.png'),
      );
    });

    testWidgets(
      'PersonalityShareCard karakter, profil dağılımı ve kodu taşmasız gösterir',
      (tester) async {
        await pumpTestApp(
          tester,
          Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: PersonalityShareCard(
                profile: FakeProfiles.adventurer,
                firstName: 'Salih',
                friendCode: 'MEET-4829',
                gender: 'erkek',
              ),
            ),
          ),
          viewportSize: const Size(
            PersonalityShareCard.width,
            PersonalityShareCard.height,
          ),
          devicePixelRatio: 2.0,
        );
        // Maceraperest paraşüt inişini tamamlasın
        await pumpFor(tester, const Duration(milliseconds: 5200));

        expect(find.textContaining('Salih'), findsWidgets);
        expect(find.textContaining('Maceraperest'), findsWidgets);
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byType(PersonalityShareCard),
          matchesGoldenFile(
            '../goldens/share_cards/personality_share_card.png',
          ),
        );
      },
    );
  });
}
