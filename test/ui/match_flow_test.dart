import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/notifiers/friends_notifier.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/match/match_page.dart';
import 'package:meetit/features/match/notifiers/venue_search_notifier.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/match/providers/venue_search_provider.dart';
import 'package:meetit/features/match/widgets/compatibility_card.dart';
import 'package:meetit/features/match/widgets/friend_chip.dart';
import 'package:meetit/features/match/widgets/venue_card.dart';
import 'package:meetit/features/match/widgets/venue_results_view.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

List<Override> _matchOverrides({
  String? selectedFriendUid,
  VenueSearchState? searchState,
}) => [
  authProvider.overrideWith(() => FakeAuthNotifier()),
  friendsProvider.overrideWith(
    () => FakeFriendsNotifier(
      FriendsState(connections: [fakeFriend, fakeSecondFriend]),
    ),
  ),
  selectedFriendUidProvider.overrideWith((_) => selectedFriendUid),
  venueSearchProvider.overrideWith(
    () => FakeVenueSearchNotifier(
      initialState: searchState ?? const VenueSearchState(),
    ),
  ),
  savedVenuesProvider.overrideWith(() => FakeSavedVenuesNotifier()),
  navigatedVenuesProvider.overrideWith(() => FakeNavigatedVenuesNotifier()),
];

void main() {
  group('MatchPage & VenueResultsView — UI testleri', () {
    testWidgets(
      'arkadaş seçimi uyumluluk kartını açar, aktivite filtresi toggle olur',
      (tester) async {
        await pumpTestApp(
          tester,
          const MatchPage(),
          overrides: _matchOverrides(),
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        // Başlangıçta arkadaş seçili değil → CompatibilityCard yok
        expect(find.byType(FriendChip), findsNWidgets(2));
        expect(find.byType(CompatibilityCard), findsNothing);
        expect(find.text('Kadıköy, İstanbul'), findsOneWidget);

        // İlk arkadaşa (Ayşe) tıkla → CompatibilityCard belirmeli
        await tester.tap(find.byType(FriendChip).first);
        await pumpFor(tester, const Duration(milliseconds: 300));
        expect(find.byType(CompatibilityCard), findsOneWidget);

        // Aktivite seç (Kafe)
        final cafeFinder = find.text('Kafe');
        await tester.ensureVisible(cafeFinder);
        await tester.tap(cafeFinder);
        await pumpFor(tester, const Duration(milliseconds: 200));

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('küçük ekranda (375x667) MatchPage overflow vermeden çizilir', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        const MatchPage(),
        overrides: _matchOverrides(selectedFriendUid: fakeFriend.uid),
        viewportSize: kSmallPhoneSize,
      );
      await pumpFor(tester, const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'VenueResultsView mekan kartlarını, uyumluluk özetini ve geri butonunu doğru gösterir',
      (tester) async {
        var backPressed = false;
        final resultsState = VenueSearchState(
          midpointVenues: [fakeVenues.first],
          allVenues: fakeVenues,
          hasMidpoint: true,
          searchLat: 41.016,
          searchLng: 29.018,
          travelEstimates: fakeTravelEstimates,
        );

        await pumpTestApp(
          tester,
          Scaffold(
            body: SafeArea(
              child: VenueResultsView(onBack: () => backPressed = true),
            ),
          ),
          overrides: _matchOverrides(
            selectedFriendUid: fakeFriend.uid,
            searchState: resultsState,
          ),
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        expect(find.byType(VenueCard), findsWidgets);
        expect(find.text('Karaköy Lokantası'), findsWidgets);
        expect(find.text('Kronotrop Coffee Roastery'), findsOneWidget);

        // Geri tuşuna bas → onBack tetiklenmeli
        await tester.tap(find.byType(GestureDetector).first);
        await tester.pump();
        expect(backPressed, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('MatchPage açık & karanlık tema görsel ekran görüntüleri (Golden)', (
      tester,
    ) async {
      await pumpTestApp(
        tester,
        const MatchPage(),
        overrides: _matchOverrides(selectedFriendUid: fakeFriend.uid),
        themeMode: ThemeMode.light,
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      await expectLater(
        find.byType(MatchPage),
        matchesGoldenFile('../goldens/match/match_form_light.png'),
      );

      await pumpTestApp(
        tester,
        const MatchPage(),
        overrides: _matchOverrides(selectedFriendUid: fakeFriend.uid),
        themeMode: ThemeMode.dark,
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      await expectLater(
        find.byType(MatchPage),
        matchesGoldenFile('../goldens/match/match_form_dark.png'),
      );
    });

    testWidgets('VenueResultsView görsel ekran görüntüsü (Golden)', (
      tester,
    ) async {
      final resultsState = VenueSearchState(
        midpointVenues: [fakeVenues.first],
        allVenues: fakeVenues,
        hasMidpoint: true,
        searchLat: 41.016,
        searchLng: 29.018,
        travelEstimates: fakeTravelEstimates,
      );

      await pumpTestApp(
        tester,
        Scaffold(
          body: SafeArea(child: VenueResultsView(onBack: () {})),
        ),
        overrides: _matchOverrides(
          selectedFriendUid: fakeFriend.uid,
          searchState: resultsState,
        ),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));

      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('../goldens/match/venue_results_light.png'),
      );
    });
  });
}
