import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/notifiers/friends_notifier.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/home/home_page.dart';
import 'package:meetit/features/home/providers/personalized_venues_provider.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/profile/profile_page.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/features/reviews/notifiers/review_notifier.dart';
import 'package:meetit/features/reviews/venue_detail_page.dart';
import 'package:meetit/features/share_links/poll.dart';
import 'package:meetit/features/share_links/poll_detail_page.dart';
import 'package:meetit/features/share_links/providers/polls_provider.dart';
import 'package:meetit/features/share_links/web_links.dart';

import '../helpers/fake_data.dart';
import '../helpers/test_app.dart';

final _samplePoll = Poll(
  id: 'PollTestId12345',
  ownerUid: fakeFriend.uid,
  ownerName: 'Ayşe',
  options: [
    PollOption.fromPlace(fakeVenues[0]),
    PollOption.fromPlace(fakeVenues[1]),
    PollOption.text('Bende film gecesi'),
  ],
  votes: {'user_ayse': 0, 'user_kerem': 0},
  voterNames: {'user_ayse': 'Ayşe', 'user_kerem': 'Kerem'},
  createdAt: DateTime(2026, 6, 1),
  expireAt: DateTime.now().add(const Duration(days: 5)),
  closed: false,
);

void main() {
  group('Ana Sayfa & Profil düzeltmeleri', () {
    testWidgets(
      'HomePage "Bugün nerede buluşuyoruz?" küçük ekranda bile tek satırda kalır',
      (tester) async {
        await pumpTestApp(
          tester,
          const HomePage(),
          viewportSize: kSmallPhoneSize,
          overrides: [
            authProvider.overrideWith(() => FakeAuthNotifier()),
            friendsProvider.overrideWith(
              () => FakeFriendsNotifier(
                FriendsState(connections: [fakeFriend, fakeSecondFriend]),
              ),
            ),
            topReviewsProvider.overrideWith((_) async => const []),
            venueReviewsProvider.overrideWith((_, _) async => const []),
            venuePhotosProvider.overrideWith((_, _) async => const []),
            venueGoogleRatingProvider.overrideWith(
              (_, _) async => (rating: null, count: null),
            ),
            personalizedVenuesProvider.overrideWith((_) async => fakeVenues),
          ],
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        final subtitleFinder = find.text('Bugün nerede buluşuyoruz?');
        expect(subtitleFinder, findsOneWidget);
        final subtitleWidget = tester.widget<Text>(subtitleFinder);
        expect(subtitleWidget.maxLines, 1);
        // Tek satır yüksekliği (< 36px — 2 satır olsaydı ~50px+ olurdu)
        final size = tester.getSize(subtitleFinder);
        expect(size.height, lessThan(36.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfilePage yorum varken "Profilin yorumlarınla dolsun" göstermez, unslop yorum kartını ve Yorum ekle hücresini gösterir',
      (tester) async {
        final myReview = VenueReviewModel(
          id: 'rev_mine',
          authorUid: fakeMe.uid,
          authorName: fakeMe.name,
          placeId: 'place_2',
          venueName: 'Kronotrop Coffee Roastery',
          venueAddress: 'Firuzağa, Cihangir',
          lat: 41.0315,
          lng: 28.9830,
          venueType: 'cafe',
          rating: 5,
          comment: 'Filtre kahvesi çok başarılı, sakin ortam.',
          likedBy: const ['user_ayse'],
          createdAt: DateTime(2026, 6, 2),
        );

        await pumpTestApp(
          tester,
          const ProfilePage(),
          overrides: [
            authProvider.overrideWith(() => FakeAuthNotifier()),
            friendsProvider.overrideWith(
              () => FakeFriendsNotifier(
                FriendsState(connections: [fakeFriend]),
              ),
            ),
            myReviewsProvider.overrideWith((_, _) async => [myReview]),
            venuePhotosProvider.overrideWith((_, _) async => const []),
            savedVenuesProvider.overrideWith(() => FakeSavedVenuesNotifier()),
            navigatedVenuesProvider.overrideWith(
              () => FakeNavigatedVenuesNotifier(),
            ),
          ],
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        // Eski boş durum mesajı kesinlikle görünmemeli
        expect(find.text('Profilin yorumlarınla dolsun'), findsNothing);
        // Unslop yorum metni kartı + Yorum ekle hücresi görünmeli
        expect(
          find.text('Filtre kahvesi çok başarılı, sakin ortam.'),
          findsOneWidget,
        );
        expect(find.text('Yorum ekle'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Oylama — uygulama içi oy verme & deep link ayrıştırma', () {
    test('WebLinks.isPollPath ve pollIdFromUri hem HTTPS hem meetit:// şemasını ayrıştırır', () {
      final httpsUri = WebLinks.poll('AbCdEfGhIj12345');
      expect(WebLinks.isPollPath(httpsUri.path), isTrue);
      expect(WebLinks.pollIdFromUri(httpsUri), 'AbCdEfGhIj12345');

      final schemeUri = WebLinks.appPoll('AbCdEfGhIj12345');
      expect(schemeUri.scheme, 'meetit');
      expect(schemeUri.host, 'oylama');
      expect(WebLinks.pollIdFromUri(schemeUri), 'AbCdEfGhIj12345');

      expect(
        WebLinks.pollIdFromUri(Uri.parse('/poll/AbCdEfGhIj12345')),
        'AbCdEfGhIj12345',
      );
      expect(
        WebLinks.pollIdFromUri(Uri.parse('https://example.com/oylama?p=short')),
        isNull,
      );
    });

    testWidgets(
      'PollDetailPage uygulama içinden oy vermeyi ve oyu değiştirmeyi destekler (UI + Golden)',
      (tester) async {
        final votedIndices = <int>[];

        await pumpTestApp(
          tester,
          PollDetailPage(
            pollId: _samplePoll.id,
            onVoteOverride: (idx) async {
              votedIndices.add(idx);
            },
          ),
          overrides: [
            authProvider.overrideWith(() => FakeAuthNotifier()),
            pollProvider.overrideWith((ref, id) => Stream.value(_samplePoll)),
          ],
        );
        await pumpFor(tester, const Duration(milliseconds: 400));

        // Henüz oy verilmedi
        expect(find.text('Oy vermek için bir seçeneğe dokun.'), findsOneWidget);
        expect(find.text('Senin oyun'), findsNothing);

        // 2. seçeneğe (Kronotrop Coffee Roastery) oy ver
        await tester.tap(find.text('Kronotrop Coffee Roastery'));
        await pumpFor(tester, const Duration(milliseconds: 300));

        expect(votedIndices, [1]);
        expect(find.text('Senin oyun'), findsOneWidget);
        expect(
          find.text('Oyun kaydedildi — değiştirmek için başka seçeneğe dokun.'),
          findsOneWidget,
        );

        // Golden ekran görüntüsü al
        await expectLater(
          find.byType(PollDetailPage),
          matchesGoldenFile('../goldens/polls/poll_detail_voting.png'),
        );

        // 3. seçeneğe (Bende film gecesi) oyu değiştir
        await tester.tap(find.text('Bende film gecesi'));
        await pumpFor(tester, const Duration(milliseconds: 300));
        expect(votedIndices, [1, 2]);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('kapalı oylamada seçeneğe dokununca oy gönderilmez', (
      tester,
    ) async {
      final votedIndices = <int>[];
      final closedPoll = Poll(
        id: 'ClosedPoll12345',
        ownerUid: fakeFriend.uid,
        ownerName: 'Ayşe',
        options: _samplePoll.options,
        votes: _samplePoll.votes,
        voterNames: _samplePoll.voterNames,
        createdAt: DateTime(2026, 6, 1),
        expireAt: DateTime.now().add(const Duration(days: 5)),
        closed: true,
      );

      await pumpTestApp(
        tester,
        PollDetailPage(
          pollId: closedPoll.id,
          onVoteOverride: (idx) async => votedIndices.add(idx),
        ),
        overrides: [
          authProvider.overrideWith(() => FakeAuthNotifier()),
          pollProvider.overrideWith((ref, id) => Stream.value(closedPoll)),
        ],
      );
      await pumpFor(tester, const Duration(milliseconds: 400));

      await tester.tap(find.text('Kronotrop Coffee Roastery'));
      await pumpFor(tester, const Duration(milliseconds: 200));
      expect(votedIndices, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
