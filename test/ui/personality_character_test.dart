import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/features/personality/character_preview_page.dart';
import 'package:meetit/features/personality/models/personality_model.dart';
import 'package:meetit/features/personality/widgets/personality_character.dart';

import '../helpers/test_app.dart';

void main() {
  group('CharacterPreviewPage & PersonalityCharacterWidget — UI testleri', () {
    testWidgets(
      'tüm 5 kişilik tipi ve erkek/kadın cinsiyet geçişi hatasız çalışır',
      (tester) async {
        await pumpTestApp(tester, const CharacterPreviewPage());
        await pumpFor(tester, const Duration(milliseconds: 500));

        // Varsayılan Sosyal Kelebek + Erkek
        expect(find.byType(PersonalityCharacterWidget), findsOneWidget);
        var char = tester.widget<PersonalityCharacterWidget>(
          find.byType(PersonalityCharacterWidget),
        );
        expect(char.type, PersonalityType.sosyalKelebek);
        expect(char.gender, 'erkek');

        // Kadın cinsiyetine geç
        await tester.tap(find.text('Kadın'));
        await pumpFor(tester, const Duration(milliseconds: 300));
        char = tester.widget<PersonalityCharacterWidget>(
          find.byType(PersonalityCharacterWidget),
        );
        expect(char.gender, 'kadın');

        // Diğer 4 kişilik tipine sırayla dokun ve doğrula
        final labels = {
          PersonalityType.sakinRuh: 'Sakin Ruh',
          PersonalityType.maceraperest: 'Maceraperest',
          PersonalityType.entelektuel: 'Entelektüel',
          PersonalityType.gurme: 'Gurme',
        };

        for (final entry in labels.entries) {
          await tester.tap(find.text(entry.value).last);
          await pumpFor(tester, const Duration(milliseconds: 400));
          char = tester.widget<PersonalityCharacterWidget>(
            find.byType(PersonalityCharacterWidget),
          );
          expect(char.type, entry.key);
        }

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('CharacterPreviewPage görsel ekran görüntüsü (Golden)', (
      tester,
    ) async {
      await pumpTestApp(tester, const CharacterPreviewPage());
      await pumpFor(tester, const Duration(milliseconds: 900));

      // Maceraperest seçip önizleme ekran görüntüsü al
      await tester.tap(find.text('Maceraperest').last);
      await pumpFor(tester, const Duration(milliseconds: 900));

      await expectLater(
        find.byType(CharacterPreviewPage),
        matchesGoldenFile('../goldens/characters/character_preview_page.png'),
      );
    });

    testWidgets(
      'tüm 5 kişilik tipinin intro / yürüyüş / beşlik poz kataloğu (Golden Grid)',
      (tester) async {
        const types = PersonalityType.values;
        const labels = {
          PersonalityType.sosyalKelebek: 'Sosyal Kelebek',
          PersonalityType.sakinRuh: 'Sakin Ruh',
          PersonalityType.maceraperest: 'Maceraperest',
          PersonalityType.entelektuel: 'Entelektüel',
          PersonalityType.gurme: 'Gurme',
        };

        await pumpTestApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              backgroundColor: context.colors.scaffold,
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const SizedBox(width: 110),
                        for (final col in ['Intro Pozu', 'Yürüyüş (Büyüteç)', 'Kutlama (Beşlik)'])
                          Expanded(
                            child: Center(
                              child: Text(
                                col,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < types.length; i++)
                      Expanded(
                        child: Row(
                          children: [
                            SizedBox(
                              width: 110,
                              child: Text(
                                labels[types[i]]!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: PersonalityCharacterWidget(
                                  type: types[i],
                                  gender: i.isEven ? 'erkek' : 'kadın',
                                  size: 120,
                                  searchMode: false,
                                  showBackground: false,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: PersonalityCharacterWidget(
                                  type: types[i],
                                  gender: i.isEven ? 'erkek' : 'kadın',
                                  size: 120,
                                  searchMode: true,
                                  pickup: 1.0,
                                  walkAmount: 1.0,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Center(
                                child: PersonalityCharacterWidget(
                                  type: types[i],
                                  gender: i.isEven ? 'erkek' : 'kadın',
                                  size: 120,
                                  searchMode: true,
                                  pickup: 1.0,
                                  walkAmount: 0.0,
                                  celebrate: 1.0,
                                  highFive: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          viewportSize: const Size(640, 780),
          devicePixelRatio: 1.5,
        );

        // Maceraperest'in 5 sn'lik paraşüt inişini tamamlayıp zemine oturması için
        await pumpFor(tester, const Duration(milliseconds: 5200));
        expect(tester.takeException(), isNull);

        await expectLater(
          find.byType(Scaffold),
          matchesGoldenFile('../goldens/characters/all_types_poses_grid.png'),
        );
      },
    );
  });
}
