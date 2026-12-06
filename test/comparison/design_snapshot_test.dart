import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/notifiers/friends_notifier.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/home/home_page.dart';
import 'package:meetit/features/home/providers/personalized_venues_provider.dart';
import 'package:meetit/features/invite/duo_share_card.dart';
import 'package:meetit/features/invite/invite_provider.dart';
import 'package:meetit/features/invite/personality_share_card.dart';
import 'package:meetit/features/match/match_page.dart';
import 'package:meetit/features/match/notifiers/venue_search_notifier.dart';
import 'package:meetit/features/match/pages/venue_search_loading_page.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/match/providers/venue_search_provider.dart';
import 'package:meetit/features/match/widgets/venue_results_view.dart';
import 'package:meetit/features/personality/friend_compatibility_page.dart';
import 'package:meetit/features/personality/models/personality_model.dart';
import 'package:meetit/features/personality/quiz_page.dart';
import 'package:meetit/features/profile/profile_page.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/features/reviews/notifiers/review_notifier.dart';
import 'package:meetit/features/reviews/venue_detail_page.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

const _snapshotDir = String.fromEnvironment(
  'SNAPSHOT_DIR',
  defaultValue: 'after_unslop',
);

final _fakeReviews = <VenueReviewModel>[
  VenueReviewModel(
    id: 'rev_1',
    authorUid: fakeFriend.uid,
    authorName: fakeFriend.name,
    placeId: 'place_1',
    venueName: 'Karaköy Lokantası',
    venueAddress: 'Kemankeş Cd. No:57, Beyoğlu',
    lat: 41.0226,
    lng: 28.9765,
    venueType: 'restaurant',
    rating: 5,
    googleRating: 4.7,
    googleRatingCount: 1240,
    comment: 'Mezeleri ve atmosferi şahane, buluşma için çok iyi.',
    likedBy: const ['user_salih', 'user_kerem'],
    createdAt: DateTime(2026, 6, 1),
  ),
  VenueReviewModel(
    id: 'rev_2',
    authorUid: fakeMe.uid,
    authorName: fakeMe.name,
    placeId: 'place_2',
    venueName: 'Kronotrop Coffee Roastery',
    venueAddress: 'Firuzağa, Cihangir',
    lat: 41.0315,
    lng: 28.9830,
    venueType: 'cafe',
    rating: 5,
    googleRating: 4.6,
    googleRatingCount: 890,
    comment: 'Filtre kahvesi çok başarılı, sakin çalışma ortamı var.',
    likedBy: const ['user_ayse'],
    createdAt: DateTime(2026, 6, 2),
  ),
];

List<Override> _commonOverrides({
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
  savedVenuesProvider.overrideWith(
    () => FakeSavedVenuesNotifier([fakeVenues.first, fakeVenues[1]]),
  ),
  navigatedVenuesProvider.overrideWith(() => FakeNavigatedVenuesNotifier()),
  inviteProvider.overrideWith(() => FakeInviteNotifier()),
  topReviewsProvider.overrideWith((_) async => _fakeReviews),
  myReviewsProvider.overrideWith((_, _) async => [_fakeReviews.last]),
  venueReviewsProvider.overrideWith((_, _) async => _fakeReviews),
  venuePhotosProvider.overrideWith((_, _) async => const <String>[]),
  venueGoogleRatingProvider.overrideWith(
    (_, _) async => (rating: null, count: null),
  ),
  personalizedVenuesProvider.overrideWith((_) async => fakeVenues),
];

void main() {
  group('Unslop Öncesi / Sonrası Görsel Kıyaslama ($_snapshotDir)', () {
    testWidgets('01 HomePage', (tester) async {
      await pumpTestApp(
        tester,
        const HomePage(),
        overrides: _commonOverrides(),
      );
      await pumpFor(tester, const Duration(milliseconds: 600));
      await expectLater(
        find.byType(HomePage),
        matchesGoldenFile('$_snapshotDir/01_home_page.png'),
      );
    });

    testWidgets('02 ProfilePage', (tester) async {
      await pumpTestApp(
        tester,
        const ProfilePage(),
        overrides: _commonOverrides(),
      );
      await pumpFor(tester, const Duration(milliseconds: 600));
      await expectLater(
        find.byType(ProfilePage),
        matchesGoldenFile('$_snapshotDir/02_profile_page.png'),
      );
    });

    testWidgets('03 MatchPage Form', (tester) async {
      await pumpTestApp(
        tester,
        const MatchPage(),
        overrides: _commonOverrides(selectedFriendUid: fakeFriend.uid),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));
      await expectLater(
        find.byType(MatchPage),
        matchesGoldenFile('$_snapshotDir/03_match_form.png'),
      );
    });

    testWidgets('04 VenueResultsView', (tester) async {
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
        Scaffold(body: SafeArea(child: VenueResultsView(onBack: () {}))),
        overrides: _commonOverrides(
          selectedFriendUid: fakeFriend.uid,
          searchState: resultsState,
        ),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));
      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('$_snapshotDir/04_venue_results.png'),
      );
    });

    testWidgets('05 VenueSearchLoadingPage (Yürüyüş & Kutlama)', (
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
        overrides: _commonOverrides(selectedFriendUid: fakeFriend.uid),
      );

      await pumpFor(tester, const Duration(milliseconds: 5600));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('$_snapshotDir/05_venue_search_walking.png'),
      );

      await pumpFor(tester, const Duration(milliseconds: 5800));
      await expectLater(
        find.byType(VenueSearchLoadingPage),
        matchesGoldenFile('$_snapshotDir/06_venue_search_celebrate.png'),
      );
    });

    testWidgets('07 FriendCompatibilityPage', (tester) async {
      await pumpTestApp(
        tester,
        const FriendCompatibilityPage(),
        overrides: _commonOverrides(),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));
      await expectLater(
        find.byType(FriendCompatibilityPage),
        matchesGoldenFile('$_snapshotDir/07_friend_compat.png'),
      );
    });

    testWidgets('08 QuizPage (Soru & Sonuç)', (tester) async {
      await pumpTestApp(
        tester,
        const QuizPage(fromGuard: true),
        overrides: _commonOverrides(),
      );
      await pumpFor(tester, const Duration(milliseconds: 500));
      await tester.tap(find.byType(GestureDetector).at(1));
      await pumpFor(tester, const Duration(milliseconds: 300));
      await expectLater(
        find.byType(QuizPage),
        matchesGoldenFile('$_snapshotDir/08_quiz_question.png'),
      );

      for (var i = 0; i < kQuizQuestions.length; i++) {
        await tester.tap(find.byType(GestureDetector).at(1));
        await pumpFor(tester, const Duration(milliseconds: 100));
        await tester.tap(find.byType(ElevatedButton));
        await pumpFor(tester, const Duration(milliseconds: 200));
      }
      await pumpFor(tester, const Duration(milliseconds: 1000));
      await expectLater(
        find.byType(QuizPage),
        matchesGoldenFile('$_snapshotDir/09_quiz_result.png'),
      );
    });

    testWidgets('10 Share Cards', (tester) async {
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
      await expectLater(
        find.byType(DuoShareCard),
        matchesGoldenFile('$_snapshotDir/10_duo_share_card.png'),
      );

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
      await pumpFor(tester, const Duration(milliseconds: 5200));
      await expectLater(
        find.byType(PersonalityShareCard),
        matchesGoldenFile('$_snapshotDir/11_personality_share_card.png'),
      );
    });
  });
}
