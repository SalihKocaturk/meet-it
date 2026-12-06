import 'dart:async';

import 'package:meetit/core/utils/travel_time_estimator.dart';
import 'package:meetit/features/auth/models/user_model.dart';
import 'package:meetit/features/auth/notifiers/auth_notifier.dart';
import 'package:meetit/features/friends/models/user_friend_model.dart';
import 'package:meetit/features/friends/notifiers/friends_notifier.dart';
import 'package:meetit/features/invite/invite_provider.dart';
import 'package:meetit/features/match/models/place_result.dart';
import 'package:meetit/features/match/notifiers/venue_search_notifier.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/personality/models/personality_model.dart';

/// Testlerde kullanılacak hazır kişilik profilleri.
class FakeProfiles {
  static final adventurer = PersonalityProfile(
    scores: const {
      PersonalityType.maceraperest: 0.48,
      PersonalityType.sosyalKelebek: 0.24,
      PersonalityType.gurme: 0.14,
      PersonalityType.entelektuel: 0.08,
      PersonalityType.sakinRuh: 0.06,
    },
    lastUpdated: DateTime(2026, 6, 1),
  );

  static final foodie = PersonalityProfile(
    scores: const {
      PersonalityType.gurme: 0.50,
      PersonalityType.sosyalKelebek: 0.22,
      PersonalityType.sakinRuh: 0.14,
      PersonalityType.entelektuel: 0.08,
      PersonalityType.maceraperest: 0.06,
    },
    lastUpdated: DateTime(2026, 6, 1),
  );

  static final intellectual = PersonalityProfile(
    scores: const {
      PersonalityType.entelektuel: 0.52,
      PersonalityType.sakinRuh: 0.25,
      PersonalityType.gurme: 0.11,
      PersonalityType.sosyalKelebek: 0.07,
      PersonalityType.maceraperest: 0.05,
    },
    lastUpdated: DateTime(2026, 6, 1),
  );

  static final social = PersonalityProfile(
    scores: const {
      PersonalityType.sosyalKelebek: 0.55,
      PersonalityType.maceraperest: 0.20,
      PersonalityType.gurme: 0.15,
      PersonalityType.entelektuel: 0.05,
      PersonalityType.sakinRuh: 0.05,
    },
    lastUpdated: DateTime(2026, 6, 1),
  );

  static final calm = PersonalityProfile(
    scores: const {
      PersonalityType.sakinRuh: 0.54,
      PersonalityType.entelektuel: 0.22,
      PersonalityType.gurme: 0.12,
      PersonalityType.sosyalKelebek: 0.07,
      PersonalityType.maceraperest: 0.05,
    },
    lastUpdated: DateTime(2026, 6, 1),
  );
}

final fakeMe = UserModel(
  uid: 'user_salih',
  name: 'Salih Kocatürk',
  email: 'salih@meetit.test',
  location: 'Kadıköy, İstanbul',
  age: 24,
  gender: 'erkek',
  createdAt: DateTime(2026, 1, 1),
  personalityProfile: FakeProfiles.adventurer,
  lat: 40.9903,
  lng: 29.0297,
  adultConfirmed: true,
);

final fakeFriendUser = UserModel(
  uid: 'user_ayse',
  name: 'Ayşe Yılmaz',
  email: 'ayse@meetit.test',
  location: 'Beşiktaş, İstanbul',
  age: 23,
  gender: 'kadın',
  createdAt: DateTime(2026, 1, 2),
  personalityProfile: FakeProfiles.foodie,
  lat: 41.0422,
  lng: 29.0067,
  adultConfirmed: true,
);

final fakeFriend = UserFriendModel(
  uid: fakeFriendUser.uid,
  name: fakeFriendUser.name,
  status: FriendStatus.accepted,
  addedAt: DateTime(2026, 2, 1),
  personalityProfile: FakeProfiles.foodie,
  lat: fakeFriendUser.lat,
  lng: fakeFriendUser.lng,
  meetCount: 4,
  gender: 'kadın',
);

final fakeSecondFriend = UserFriendModel(
  uid: 'user_kerem',
  name: 'Kerem Demir',
  status: FriendStatus.accepted,
  addedAt: DateTime(2026, 2, 15),
  personalityProfile: FakeProfiles.intellectual,
  lat: 41.0256,
  lng: 28.9744,
  meetCount: 2,
  gender: 'erkek',
);

final fakeVenues = <PlaceResult>[
  const PlaceResult(
    placeId: 'place_1',
    name: 'Karaköy Lokantası',
    vicinity: 'Kemankeş Cd. No:57, Beyoğlu',
    rating: 4.7,
    userRatingsTotal: 1240,
    types: ['restaurant', 'food'],
    lat: 41.0226,
    lng: 28.9765,
    isOpenNow: true,
    priceLevel: 2,
    communityLikes: 12,
  ),
  const PlaceResult(
    placeId: 'place_2',
    name: 'Kronotrop Coffee Roastery',
    vicinity: 'Firuzağa, Cihangir',
    rating: 4.6,
    userRatingsTotal: 890,
    types: ['cafe'],
    lat: 41.0315,
    lng: 28.9830,
    isOpenNow: true,
    priceLevel: 2,
    communityLikes: 5,
  ),
  const PlaceResult(
    placeId: 'place_3',
    name: 'İstanbul Modern',
    vicinity: 'Kılıçali Paşa, Beyoğlu',
    rating: 4.8,
    userRatingsTotal: 3420,
    types: ['museum', 'art_gallery'],
    lat: 41.0260,
    lng: 28.9832,
    isOpenNow: true,
    priceLevel: 1,
    communityLikes: 2,
  ),
];

final fakeTravelEstimates = <String, TravelEstimate>{
  'place_1': const TravelEstimate(
    carMinutes: 12,
    transitMinutes: 16,
    walkMinutes: 42,
    isApproximate: false,
  ),
  'place_2': const TravelEstimate(
    carMinutes: 15,
    transitMinutes: 20,
    walkMinutes: 50,
    isApproximate: false,
  ),
  'place_3': const TravelEstimate(
    carMinutes: 14,
    transitMinutes: 18,
    walkMinutes: 46,
    isApproximate: false,
  ),
};

// ── Firebase'siz sahte Notifier'lar ──────────────────────────────────────────

/// Gerçek Places API / Firestore'a gitmeden kontrollü arama yapan notifier.
class FakeVenueSearchNotifier extends VenueSearchNotifier {
  final VenueSearchState initialState;
  final Future<void> Function()? onSearch;
  int searchCalls = 0;

  FakeVenueSearchNotifier({
    this.initialState = const VenueSearchState(),
    this.onSearch,
  });

  @override
  VenueSearchState build() => initialState;

  @override
  Future<void> searchVenues({
    required PersonalityProfile userProfile,
    required PersonalityProfile friendProfile,
    required List<String> selectedActivities,
    String? friendUid,
    int? priceLevel,
    double? userLat,
    double? userLng,
    double? maxVenueDistanceKm,
  }) async {
    searchCalls++;
    state = state.copyWith(isLoading: true);
    if (onSearch != null) {
      await onSearch!();
    }
    state = VenueSearchState(
      midpointVenues: [fakeVenues.first],
      allVenues: fakeVenues,
      hasMidpoint: friendUid != null,
      searchLat: 41.016,
      searchLng: 29.018,
      myLat: fakeMe.lat,
      myLng: fakeMe.lng,
      friendLat: fakeFriend.lat,
      friendLng: fakeFriend.lng,
      travelEstimates: fakeTravelEstimates,
    );
  }

  @override
  void reset() {
    state = const VenueSearchState();
  }
}

/// Firestore / SharedPreferences'a dokunmayan sahte kayıtlı mekanlar notifier'ı.
class FakeSavedVenuesNotifier extends SavedVenuesNotifier {
  final List<PlaceResult> initial;
  FakeSavedVenuesNotifier([this.initial = const []]);

  @override
  List<PlaceResult> build() => initial;

  @override
  Future<void> toggle(PlaceResult place) async {
    if (state.any((p) => p.placeId == place.placeId)) {
      state = state.where((p) => p.placeId != place.placeId).toList();
    } else {
      state = [...state, place];
    }
  }
}

/// Firestore / SharedPreferences'a dokunmayan sahte gidilen mekanlar notifier'ı.
class FakeNavigatedVenuesNotifier extends NavigatedVenuesNotifier {
  @override
  List<PlaceResult> build() => const [];

  @override
  Future<void> add(PlaceResult place) async {
    state = [place, ...state.where((p) => p.placeId != place.placeId)];
  }
}

/// Firestore'a dokunmayan sahte davet notifier'ı.
class FakeInviteNotifier extends InviteNotifier {
  final InviteState initial;
  FakeInviteNotifier([this.initial = const InviteState(loaded: true)]);

  @override
  InviteState build() => initial;
}

/// Firestore'a dokunmayan sahte arkadaşlar notifier'ı.
class FakeFriendsNotifier extends FriendsNotifier {
  final FriendsState initial;
  FakeFriendsNotifier([this.initial = const FriendsState()]);

  @override
  FriendsState build() => initial;
}

/// Firebase Auth / Firestore'a dokunmayan sahte AuthNotifier.
class FakeAuthNotifier extends AuthNotifier {
  final AuthState initial;
  FakeAuthNotifier([AuthState? initial])
    : initial = initial ?? AuthState(user: fakeMe, isSessionLoading: false);

  @override
  AuthState build() => initial;

  @override
  Future<void> setPersonalityProfile(PersonalityProfile profile) async {
    if (state.user == null) return;
    state = state.copyWith(
      user: state.user!.copyWith(personalityProfile: profile),
    );
  }
}
