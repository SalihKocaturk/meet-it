import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax/iconsax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/invite/invite_provider.dart';
import 'package:meetit/features/personality/models/personality_model.dart';
import 'package:meetit/features/personality/quiz_page.dart';
import 'package:meetit/features/personality/widgets/personality_character.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

List<Override> _quizOverrides() => [
  authProvider.overrideWith(() => FakeAuthNotifier()),
  inviteProvider.overrideWith(() => FakeInviteNotifier()),
];

void main() {
  group('QuizPage — kişilik testi akış & görsel testleri', () {
    testWidgets(
      'soru seçimi → ileri → geri → tüm soruları tamamlayıp sonuç ekranına ulaşır',
      (tester) async {
        await pumpTestApp(
          tester,
          const QuizPage(fromGuard: true),
          overrides: _quizOverrides(),
        );
        await pumpFor(tester, const Duration(milliseconds: 500));

        // 1. soru görünür, cevap seçilmeden Devam butonu pasif
        expect(find.text('Soru 1/${kQuizQuestions.length}'), findsOneWidget);
        final continueBtnFinder = find.byType(ElevatedButton);
        expect(
          tester.widget<ElevatedButton>(continueBtnFinder).onPressed,
          isNull,
        );

        // İlk sorunun ilk seçeneğine dokun → Devam aktif olur
        await tester.tap(find.byType(GestureDetector).at(1));
        await pumpFor(tester, const Duration(milliseconds: 200));
        expect(
          tester.widget<ElevatedButton>(continueBtnFinder).onPressed,
          isNotNull,
        );

        // 2. soruya geç
        await tester.tap(continueBtnFinder);
        await pumpFor(tester, const Duration(milliseconds: 300));
        expect(find.text('Soru 2/${kQuizQuestions.length}'), findsOneWidget);

        // Geri tuşuyla 1. soruya dön
        await tester.tap(find.byIcon(Iconsax.arrow_left_2));
        await pumpFor(tester, const Duration(milliseconds: 900));
        expect(find.text('Soru 1/${kQuizQuestions.length}'), findsOneWidget);

        // Tüm soruları cevapla (her soruda ilk seçeneği seçip ilerle)
        for (var i = 0; i < kQuizQuestions.length; i++) {
          await tester.tap(find.byType(GestureDetector).at(1));
          await pumpFor(tester, const Duration(milliseconds: 100));
          await tester.tap(find.byType(ElevatedButton));
          await pumpFor(tester, const Duration(milliseconds: 200));
        }

        // Sonuç ekranı: animasyonlu kişilik karakteri görünmeli
        await pumpFor(tester, const Duration(milliseconds: 800));
        expect(find.byType(PersonalityCharacterWidget), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('QuizPage soru 1 ve sonuç ekranı görsel görüntüleri (Golden)', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        const QuizPage(fromGuard: true),
        overrides: _quizOverrides(),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      // Seçenek seçili halini yakala
      await tester.tap(find.byType(GestureDetector).at(1));
      await pumpFor(tester, const Duration(milliseconds: 300));
      await expectLater(
        find.byType(QuizPage),
        matchesGoldenFile('../goldens/quiz/quiz_question_1.png'),
      );

      // Tüm soruları bitirip sonuç ekranı görüntüsünü yakala
      for (var i = 0; i < kQuizQuestions.length; i++) {
        await tester.tap(find.byType(GestureDetector).at(1));
        await pumpFor(tester, const Duration(milliseconds: 100));
        await tester.tap(find.byType(ElevatedButton));
        await pumpFor(tester, const Duration(milliseconds: 200));
      }

      await pumpFor(tester, const Duration(milliseconds: 1000));
      await expectLater(
        find.byType(QuizPage),
        matchesGoldenFile('../goldens/quiz/quiz_result.png'),
      );
    });
  });
}
