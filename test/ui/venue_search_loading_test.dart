import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/notifiers/friends_notifier.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/match/pages/venue_search_loading_page.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/match/providers/venue_search_provider.dart';
import 'package:meetit/features/personality/widgets/personality_character.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

List<Override> _duoOverrides({FakeVenueSearchNotifier? searchNotifier}) => [
  currentUserProvider.overrideWith((_) => fakeMe),
  friendsProvider.overrideWith(
    () => FakeFriendsNotifier(FriendsState(connections: [fakeFriend])),
  ),
  selectedFriendUidProvider.overrideWith((_) => fakeFriend.uid),
  venueSearchProvider.overrideWith(
    () => searchNotifier ?? FakeVenueSearchNotifier(),
  ),
];

List<Override> _soloOverrides({FakeVenueSearchNotifier? searchNotifier}) => [
  currentUserProvider.overrideWith((_) => fakeMe),
  friendsProvider.overrideWith(() => FakeFriendsNotifier()),
  selectedFriendUidProvider.overrideWith((_) => null),
  venueSearchProvider.overrideWith(
    () => searchNotifier ?? FakeVenueSearchNotifier(),
  ),
];

/// Ekranda gösterilen "%42" şeklindeki yüzde metnini tam sayı olarak okur.
int _readDisplayedPercent(WidgetTester tester) {
  final textWidgets = tester.widgetList<Text>(find.byType(Text));
  for (final t in textWidgets) {
    final data = t.data;
    if (data != null && RegExp(r'^%\d+$').hasMatch(data)) {
      return int.parse(data.substring(1));
    }
  }
  fail('Ekranda %NN formatında yüzde metni bulunamadı.');
}

void main() {
  group('VenueSearchLoadingPage — fonksiyonel & yürüyüş koreografisi testleri', () {
    testWidgets(
      'ikili modda başlık, isimler, kişilik rozetleri ve 2 karakter çizilir',
      (tester) async {
        await pumpTestApp(
          tester,
          VenueSearchLoadingPage(
            userProfile: FakeProfiles.adventurer,
            friendProfile: FakeProfiles.foodie,
            friendUid: fakeFriend.uid,
            selectedActivities: const ['cafe', 'restaurant'],
            simulationMode: true,
          ),
          overrides: _duoOverrides(),
        );

        await pumpFor(tester, const Duration(milliseconds: 600));

        expect(find.text('Buluşma Noktası Aranıyor'), findsOneWidget);
        expect(find.text('Önizleme Modu'), findsOneWidget);
        expect(find.text('Maceraperest'), findsOneWidget);
        expect(find.text('Gurme'), findsOneWidget);
        // İsimler hem üst rozette hem karakter altında görünür
        expect(find.text('Salih'), findsNWidgets(2));
        expect(find.text('Ayşe'), findsNWidgets(2));
        expect(find.byType(PersonalityCharacterWidget), findsNWidgets(2));

        // İlk 2 saniyede "Animasyonu Atla" gizli (opacity == 0)
        final skipOpacity = tester.widget<AnimatedOpacity>(
          find.ancestor(
            of: find.text('Animasyonu Atla'),
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(skipOpacity.opacity, 0.0);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tam koreografi: intro → büyüteç geçişi → ortaya yürüyüş (üst üste binmeden) → %100 beşlik ve otomatik kapanış',
      (tester) async {
        await pumpTestApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VenueSearchLoadingPage(
                          userProfile: FakeProfiles.adventurer,
                          friendProfile: FakeProfiles.foodie,
                          friendUid: fakeFriend.uid,
                          selectedActivities: const ['cafe'],
                          simulationMode: true,
                        ),
                      ),
                    );
                  },
                  child: const Text('Başlat'),
                ),
              ),
            ),
          ),
          overrides: _duoOverrides(),
        );

        // Route push edip observer eklemek için MaterialApp navigator'ı yerine
        // doğrudan pop sayısını takip eden sayfa açalım:
        await tester.tap(find.text('Başlat'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(VenueSearchLoadingPage), findsOneWidget);

        // 1) Intro fazı (t ≈ 0.8s): iki karakter köşelerde ve intro modunda
        await pumpFor(tester, const Duration(milliseconds: 400));
        final introChars = tester
            .widgetList<PersonalityCharacterWidget>(
              find.byType(PersonalityCharacterWidget),
            )
            .toList();
        expect(introChars, hasLength(2));
        expect(introChars.every((c) => !c.searchMode), isTrue);

        final initialUserRect = tester.getRect(
          find.byType(PersonalityCharacterWidget).first,
        );
        final initialFriendRect = tester.getRect(
          find.byType(PersonalityCharacterWidget).last,
        );
        expect(initialUserRect.center.dx, lessThan(initialFriendRect.center.dx));
        // Aynı ayak hizası (üst üste / farklı yükseklikte olmamalı)
        expect(
          (initialUserRect.bottom - initialFriendRect.bottom).abs(),
          lessThan(1.0),
        );

        var lastPct = _readDisplayedPercent(tester);
        var sawSearchMode = false;
        var sawWalking = false;

        // 2) t = 0.8s → 9.5s boyunca 500ms adımlarla ilerle ve her adımda
        //    kuralları doğrula
        double prevUserX = initialUserRect.center.dx;
        double prevFriendX = initialFriendRect.center.dx;

        for (var i = 0; i < 18; i++) {
          await pumpFor(tester, const Duration(milliseconds: 500));

          // Yüzde asla geriye gitmemeli
          final pct = _readDisplayedPercent(tester);
          expect(pct, greaterThanOrEqualTo(lastPct));
          lastPct = pct;

          final charWidgets = tester
              .widgetList<PersonalityCharacterWidget>(
                find.byType(PersonalityCharacterWidget),
              )
              .toList();
          // AnimatedSwitcher crossfade sırasında geçici olarak 2-4 widget olabilir;
          // en dış sol ve sağ karakter merkezlerini kontrol et
          final rects = find
              .byType(PersonalityCharacterWidget)
              .evaluate()
              .map((e) => tester.getRect(find.byElementPredicate((el) => el == e)))
              .toList();
          final leftMost = rects.reduce((a, b) => a.center.dx < b.center.dx ? a : b);
          final rightMost = rects.reduce((a, b) => a.center.dx > b.center.dx ? a : b);

          // Karakterler asla birbirinin içinden geçmemeli (min ~76px merkez mesafesi)
          expect(
            rightMost.center.dx - leftMost.center.dx,
            greaterThanOrEqualTo(72.0),
            reason: 'Karakterler ortada üst üste bindi / birbirinden geçti!',
          );
          // Ayak hizası her karede eşit olmalı
          expect((leftMost.bottom - rightMost.bottom).abs(), lessThan(1.0));

          if (charWidgets.any((c) => c.searchMode)) {
            sawSearchMode = true;
          }
          if (charWidgets.any((c) => c.searchMode && c.walkAmount > 0.2)) {
            sawWalking = true;
          }

          // Sol karakter asla sola, sağ karakter asla sağa kaçmamalı
          expect(leftMost.center.dx, greaterThanOrEqualTo(prevUserX - 0.5));
          expect(rightMost.center.dx, lessThanOrEqualTo(prevFriendX + 0.5));
          prevUserX = leftMost.center.dx;
          prevFriendX = rightMost.center.dx;
        }

        expect(sawSearchMode, isTrue, reason: 'Arama moduna geçmedi');
        expect(sawWalking, isTrue, reason: 'Yürüyüş animasyonu başlamadı');
        // Başlangıca göre ikisi de belirgin şekilde merkeze yaklaşmış olmalı
        expect(prevUserX, greaterThan(initialUserRect.center.dx + 40));
        expect(prevFriendX, lessThan(initialFriendRect.center.dx - 40));

        // 3) %100 kutlama fazına ulaş
        await pumpFor(tester, const Duration(milliseconds: 2500));
        expect(_readDisplayedPercent(tester), 100);
        expect(find.text('Mekanlar bulundu!'), findsWidgets);

        final celebratingChars = tester
            .widgetList<PersonalityCharacterWidget>(
              find.byType(PersonalityCharacterWidget),
            )
            .toList();
        expect(
          celebratingChars.any((c) => c.celebrate > 0.0 && c.highFive),
          isTrue,
          reason: '%100 sonunda beşlik kutlama pozu başlamadı',
        );

        // %100'de "Animasyonu Atla" tekrar gizlenmeli
        final skipOpacityEnd = tester.widget<AnimatedOpacity>(
          find.ancestor(
            of: find.text('Animasyonu Atla'),
            matching: find.byType(AnimatedOpacity),
          ),
        );
        expect(skipOpacityEnd.opacity, 0.0);

        // 4) Kutlamadan ~3 sn sonra otomatik pop olur ve alttaki sayfaya döner
        await pumpFor(tester, const Duration(milliseconds: 3500));
        expect(find.byType(VenueSearchLoadingPage), findsNothing);
        expect(find.text('Başlat'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'tek kişilik (solo) modda tek karakter ekran ortasında sabit durur ve yürümez',
      (tester) async {
        await pumpTestApp(
          tester,
          VenueSearchLoadingPage(
            userProfile: FakeProfiles.intellectual,
            friendProfile: FakeProfiles.intellectual,
            friendUid: null,
            selectedActivities: const ['museum'],
            simulationMode: true,
          ),
          overrides: _soloOverrides(),
        );

        await pumpFor(tester, const Duration(milliseconds: 1300));
        expect(find.text('Mekan Aranıyor'), findsOneWidget);
        expect(find.byType(PersonalityCharacterWidget), findsOneWidget);

        final screenCenterX = kPhoneSize.width / 2;
        final startCenter = tester.getCenter(
          find.byType(PersonalityCharacterWidget),
        );
        expect((startCenter.dx - screenCenterX).abs(), lessThan(2.0));

        // Yürüyüş zamanında bile solo karakter merkezde sabit ve walkAmount == 0
        await pumpFor(tester, const Duration(milliseconds: 5000));
        final midChars = tester
            .widgetList<PersonalityCharacterWidget>(
              find.byType(PersonalityCharacterWidget),
            )
            .toList();
        expect(midChars.every((c) => c.walkAmount == 0.0), isTrue);

        final midCenter = tester.getCenter(
          find.byType(PersonalityCharacterWidget).first,
        );
        expect((midCenter.dx - screenCenterX).abs(), lessThan(2.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '"Animasyonu atla" 2. sn sonra belirir, sonuç hazırsa anında tek kez pop eder',
      (tester) async {
        final searchCompleter = Completer<void>();
        final fakeNotifier = FakeVenueSearchNotifier(
          onSearch: () => searchCompleter.future,
        );

        await pumpTestApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VenueSearchLoadingPage(
                          userProfile: FakeProfiles.adventurer,
                          friendProfile: FakeProfiles.foodie,
                          friendUid: fakeFriend.uid,
                          selectedActivities: const ['cafe'],
                          simulationMode: false,
                        ),
                      ),
                    );
                  },
                  child: const Text('Aramaya Git'),
                ),
              ),
            ),
          ),
          overrides: _duoOverrides(searchNotifier: fakeNotifier),
        );

        await tester.tap(find.text('Aramaya Git'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 2.5 sn bekle → arama başladı + "Animasyonu atla" göründü
        await pumpFor(tester, const Duration(milliseconds: 2500));
        expect(fakeNotifier.searchCalls, 1);

        final skipBtn = find.text('Animasyonu Atla');
        final skipOpacity = tester.widget<AnimatedOpacity>(
          find.ancestor(of: skipBtn, matching: find.byType(AnimatedOpacity)),
        );
        expect(skipOpacity.opacity, 1.0);

        // Sonuç henüz gelmeden atla'ya bas → hemen pop ETMEMELİ (boş sonuç ekranı önlenir)
        await tester.tap(skipBtn);
        await pumpFor(tester, const Duration(milliseconds: 200));
        // Atla basıldığı için buton gizlenmeye başlamış olmalı (_skipRequested == true)
        final skipOpacityAfterTap = tester.widget<AnimatedOpacity>(
          find.ancestor(of: skipBtn, matching: find.byType(AnimatedOpacity)),
        );
        expect(skipOpacityAfterTap.opacity, 0.0);
        expect(find.byType(VenueSearchLoadingPage), findsOneWidget);

        // Şimdi arama tamamlansın → 6 sn beklemeden anında pop etmeli!
        searchCompleter.complete();
        await pumpFor(tester, const Duration(milliseconds: 1000));
        expect(find.byType(VenueSearchLoadingPage), findsNothing);
        expect(find.text('Aramaya Git'), findsOneWidget);

        // Ekstra 5 sn daha geçse bile ikinci kez pop (crash) olmamalı
        await pumpFor(tester, const Duration(seconds: 5));
        expect(find.text('Aramaya Git'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('küçük ekranda (375x667 iPhone SE) taşma / overflow olmaz', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        VenueSearchLoadingPage(
          userProfile: FakeProfiles.social,
          friendProfile: FakeProfiles.calm,
          friendUid: fakeFriend.uid,
          selectedActivities: const ['cafe'],
          simulationMode: true,
        ),
        overrides: _duoOverrides(),
        viewportSize: kSmallPhoneSize,
      );

      await pumpFor(tester, const Duration(milliseconds: 5500));
      expect(tester.takeException(), isNull);
    });
  });

  group('VenueSearchLoadingPage — görsel ekran görüntüsü (Golden) testleri', () {
    testWidgets('ikili mod: intro, büyüteç geçişi, yürüyüş ve beşlik kareleri', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        VenueSearchLoadingPage(
          userProfile: FakeProfiles.adventurer,
          friendProfile: FakeProfiles.foodie,
          friendUid: fakeFriend.uid,
          selectedActivities: const ['cafe', 'restaurant'],
          simulationMode: true,
        ),
        overrides: _duoOverrides(),
      );

      // Kare 1: Intro fazı (t = 0.9s)
      await pumpFor(tester, const Duration(milliseconds: 900));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('../goldens/venue_search_loading/duo_01_intro.png'),
      );

      // Kare 2: Aksesuar → büyüteç geçişi + pinler + "Animasyonu atla" (t = 2.6s)
      await pumpFor(tester, const Duration(milliseconds: 1700));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('../goldens/venue_search_loading/duo_02_swap.png'),
      );

      // Kare 3: Karakterler birbirine doğru yürürken (t = 5.6s)
      await pumpFor(tester, const Duration(milliseconds: 3000));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('../goldens/venue_search_loading/duo_03_walking.png'),
      );

      // Kare 4: %100 "Mekanlar bulundu!" ve ortada beşlik kutlaması (t = 11.4s)
      await pumpFor(tester, const Duration(milliseconds: 5800));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile(
          '../goldens/venue_search_loading/duo_04_celebrate.png',
        ),
      );
    });

    testWidgets('ikili mod karanlık tema: yürüyüş anı', (tester) async {
      await pumpTestApp(
        tester,
        VenueSearchLoadingPage(
          userProfile: FakeProfiles.adventurer,
          friendProfile: FakeProfiles.foodie,
          friendUid: fakeFriend.uid,
          selectedActivities: const ['cafe'],
          simulationMode: true,
        ),
        overrides: _duoOverrides(),
        themeMode: ThemeMode.dark,
      );

      await pumpFor(tester, const Duration(milliseconds: 5600));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile(
          '../goldens/venue_search_loading/duo_dark_walking.png',
        ),
      );
    });

    testWidgets('tek kişilik (solo) mod: arama pozu', (tester) async {
      await pumpTestApp(
        tester,
        VenueSearchLoadingPage(
          userProfile: FakeProfiles.intellectual,
          friendProfile: FakeProfiles.intellectual,
          friendUid: null,
          selectedActivities: const ['museum'],
          simulationMode: true,
        ),
        overrides: _soloOverrides(),
      );

      await pumpFor(tester, const Duration(milliseconds: 5600));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('../goldens/venue_search_loading/solo_searching.png'),
      );
    });
  });
}
