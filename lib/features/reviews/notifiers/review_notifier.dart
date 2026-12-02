import 'package:meetit/core/utils/content_filter.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meetit/core/constants/app_config.dart';
import 'package:meetit/core/utils/geo_utils.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/match/models/place_result.dart';
import 'package:meetit/features/match/services/places_service.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/core/services/notification_service.dart';
import 'package:meetit/features/match/services/venue_rating_service.dart';

/// Belirli bir mekana ait yorumların durumu (yüklenen/yükleniyor/hata).
class ReviewState {
  final List<VenueReviewModel> reviews;
  final bool isLoading;
  final String? errorMessage;

  const ReviewState({
    this.reviews = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  ReviewState copyWith({
    List<VenueReviewModel>? reviews,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) => ReviewState(
    reviews: reviews ?? this.reviews,
    isLoading: isLoading ?? this.isLoading,
    errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
  );
}

/// `venue_reviews` koleksiyonu için CRUD + beğeni işlemleri.
///
/// FeedNotifier'dan farklı olarak burada genel bir stream dinlenmiyor —
/// yorumlar placeId/uid bazlı sorgularla istek üzerine (loadReviewsForVenue/
/// loadMyReviews) çekiliyor; ekranlar bu metodları FutureProvider.family
/// aracılığıyla tetikliyor (aşağıya bakınız).
class ReviewNotifier extends Notifier<ReviewState> {
  final _db = FirebaseFirestore.instance;

  @override
  ReviewState build() => const ReviewState();

  /// Belirli bir mekana ait yorumları getirir (en yeniden eskiye).
  //
  // NOT: Firestore'da where('placeId', ...) + orderBy('createdAt', ...)
  // birlikte kullanılınca composite index gerekiyor (oluşturulmamışsa
  // FAILED_PRECONDITION hatası verip sorgu tamamen başarısız oluyor —
  // canlı loglarda da bu hata görüldü). Index oluşturmayı beklemek yerine
  // sorguyu sade where'e indirip sıralamayı client-side yapıyoruz; bu hem
  // index'siz çalışır hem de ek bir Firebase Console adımı gerektirmez.
  Future<List<VenueReviewModel>> loadReviewsForVenue(String placeId) async {
    try {
      final snap = await _db
          .collection('venue_reviews')
          .where('placeId', isEqualTo: placeId)
          .get();
      final reviews =
          snap.docs
              .map((d) => VenueReviewModel.fromMap(d.id, d.data()))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      state = state.copyWith(reviews: reviews, isLoading: false);
      return reviews;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Yorumlar yüklenirken hata oluştu.');
      return [];
    }
  }

  /// Bir kullanıcının yazdığı tüm yorumları getirir (en yeniden eskiye).
  //
  // Aynı composite-index sorunu burada da var (authorUid + createdAt),
  // aynı çözüm uygulanıyor: client-side sıralama.
  Future<List<VenueReviewModel>> loadMyReviews(String uid) async {
    try {
      final snap = await _db
          .collection('venue_reviews')
          .where('authorUid', isEqualTo: uid)
          .get();
      final reviews =
          snap.docs
              .map((d) => VenueReviewModel.fromMap(d.id, d.data()))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return reviews;
    } catch (e) {
      return [];
    }
  }

  /// Bir kullanıcı bir mekana zaten yorum yapmış mı? Spam'i önlemek için
  /// hem UI katmanında (buton gizleme) hem de burada (asıl yazma anında,
  /// UI state'i bayatlamış olsa bile) kontrol ediliyor.
  Future<bool> hasReviewed(String placeId, String authorUid) async {
    try {
      final snap = await _db
          .collection('venue_reviews')
          .where('placeId', isEqualTo: placeId)
          .where('authorUid', isEqualTo: authorUid)
          .limit(1)
          .get();
      return snap.docs.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Yeni yorum ekler. Ziyaret edilmiş mekan kontrolü UI katmanında yapılır —
  /// burada Firestore'a yazma ve fotoğraf yükleme işinin yanında, bir
  /// kullanıcının aynı mekana birden fazla yorum yazmasını (spam) önlemek
  /// için son bir kontrol daha yapılır.
  ///
  /// Döndürülen değer: true ise yorum eklendi, false ise kullanıcı bu
  /// mekana zaten yorum yapmış olduğu için EKLENMEDİ (çağıran taraf bunu
  /// kullanıcıya bildirmeli).
  Future<bool> addReview({
    required String authorUid,
    required String authorName,
    String? authorPhotoUrl,
    required PlaceResult venue,
    required int rating,
    String? comment,
    File? photo,
    // venue.photoUrl, photoReference üzerinden hesaplanır; çağıran taraf
    // (örn. VenueDetailPage) elinde zaten bilinen bir venuePhotoUrl varsa
    // bunu doğrudan iletip venue.photoUrl hesaplamasının ezilmesini sağlar.
    String? venuePhotoUrlOverride,
  }) async {
    try {
      // Aynı kullanıcı + aynı mekan için zaten bir yorum varsa burada
      // engelle — UI butonu zaten gizliyor olmalı ama bu, state bayatsa
      // veya iki istek aynı anda gönderilirse son güvenlik ağı.
      if (await hasReviewed(venue.placeId, authorUid)) {
        return false;
      }

      final photoUrl = await _uploadPhoto(authorUid, photo);

      // App Store 1.2: uygunsuz içerik filtresi — kaydetmeden önce maskele.
      final safeComment = (comment == null || comment.trim().isEmpty)
          ? comment
          : ContentFilter.mask(comment);

      final review = VenueReviewModel(
        id: '',
        authorUid: authorUid,
        authorName: authorName,
        authorPhotoUrl: authorPhotoUrl,
        placeId: venue.placeId,
        venueName: venue.name,
        venueAddress: venue.vicinity,
        venuePhotoUrl: venuePhotoUrlOverride ?? venue.photoUrl,
        // override verilmediyse (yeni, gerçek bir PlaceResult'tan ekleniyorsa)
        // ham photo_reference de saklanır — gösterimde URL her zaman GÜNCEL
        // API key ile yeniden üretilebilsin diye (bkz. VenueReviewModel.
        // displayPhotoUrl açıklaması — key rotasyonunda eski URL'ler kırılıyordu).
        venuePhotoReference: venuePhotoUrlOverride == null
            ? venue.photoReference
            : null,
        lat: venue.lat,
        lng: venue.lng,
        venueType: venue.primaryType,
        rating: rating,
        // Mekanın Google puanı da yorumla birlikte saklanıyor — ana sayfa
        // kartları ve detay sayfası bunu ek API çağrısı olmadan gösterir.
        googleRating: venue.rating,
        googleRatingCount: venue.userRatingsTotal,
        comment: safeComment,
        photoUrl: photoUrl,
        createdAt: DateTime.now(),
      );

      final docRef = _db.collection('venue_reviews').doc();
      await docRef.set(review.toMap());
      // Bilinen Google puanını paylaşımlı önbelleğe de yaz (ücretsiz).
      VenueRatingService.remember(
        venue.placeId,
        rating: venue.rating,
        count: venue.userRatingsTotal,
      ).ignore();

      // 💸 MALİYET DÜŞÜRME (2026-06-28): Bir mekana yorum yapıldı demek, bu
      // mekan ARTIK görece "popüler"/tekrar görüntülenecek bir mekan demektir
      // (kendi profilinde, arkadaşların feed'inde, yorum listesinde vb. defalarca
      // gösterilecek). Bu yüzden fotoğraflarını burada PROAKTİF olarak
      // önbelleğe alıyoruz (en fazla 3 — bkz. PlacesService._maxGalleryPhotos):
      // `fetchPhotoUrls` zaten cache-first çalıştığı için bu çağrı, mekan
      // daha önce hiç ziyaret edilmemişse SADECE BİR KERE Google'a gidecek;
      // bundan sonra bu mekanın fotoğrafları için (yorum kartları, detay
      // sayfası, kart önizlemeleri) bir DAHA Google'a gidilmeyecek.
      // `await` edilmiyor — yorum ekleme akışını bu arka plan işine
      // bağlamak istemediğimiz için "fire and forget" + sessiz hata yutma.
      unawaited(
        PlacesService.fetchPhotoUrls(venue.placeId).catchError((e) {
          // ignore: avoid_print
          return <String>[];
        }),
      );

      // ── Kişilik profilini ziyaret edilen mekana göre evrilt ──────────────
      //
      // Statik quiz sonucu yerine, kullanıcı bir mekana yorum bıraktıkça
      // (= orayı ziyaret ettikçe) profil küçük adımlarla o mekanın Google
      // Places kategorilerine doğru kayar. Bu sayede profil zamanla
      // kullanıcının gerçek alışkanlıklarını yansıtır. Henüz quiz
      // tamamlanmamışsa (personalityProfile == null) dokunulmaz — evrim,
      // var olan bir temel profili güncellemek için var, sıfırdan
      // oluşturmak için değil.
      final currentUser = ref.read(authProvider).user;
      final currentProfile = currentUser?.personalityProfile;
      if (currentUser != null && currentProfile != null) {
        final evolved = currentProfile.evolvedWith(venue.types, rating: rating);
        if (evolved != currentProfile) {
          await ref.read(authProvider.notifier).setPersonalityProfile(evolved);
        }
      }

      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: 'Yorum eklenirken hata oluştu.');
      return false;
    }
  }

  Future<String?> _uploadPhoto(String uid, File? photo) async {
    if (photo == null) return null;
    try {
      final ref = FirebaseStorage.instance.ref().child(
        'review_photos/$uid/${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await ref.putFile(photo);
      return await ref.getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteReview(String id) async {
    try {
      await _db.collection('venue_reviews').doc(id).delete();
      state = state.copyWith(
        reviews: state.reviews.where((r) => r.id != id).toList(),
      );
    } catch (_) {}
  }

  /// Yorumu şikayet et — Firestore'a `reports` koleksiyonuna yazar.
  /// Apple review şartı: kullanıcılar uygunsuz içeriği bildirebilmeli.
  Future<void> reportReview({
    required String reviewId,
    required String reporterUid,
    required String reason,
  }) async {
    try {
      await _db.collection('reports').add({
        'type': 'review',
        'targetId': reviewId,
        'reporterUid': reporterUid,
        'reason': reason,
        'createdAt': FieldValue.serverTimestamp(),
        'resolved': false,
      });
    } catch (e) {
      debugPrint('[reportReview] error: $e');
    }
  }

  /// UI [venueReviewsStreamProvider] kullandığı için state.reviews boş kalır
  /// — review stream'den geliyor. Bu yüzden review nesnesini doğrudan alıyoruz.
  Future<void> toggleLike({
    required String reviewId,
    required String uid,
    required bool isCurrentlyLiked,
    required String authorUid,
    required String venueName,
  }) async {
    try {
      await _db.collection('venue_reviews').doc(reviewId).update({
        'likedBy': isCurrentlyLiked
            ? FieldValue.arrayRemove([uid])
            : FieldValue.arrayUnion([uid]),
      });

      // Beğeni EKLENDİĞİNDE bildirim gönder (kendi yorumuna değil)
      if (!isCurrentlyLiked && authorUid != uid) {
        final myName = ref.read(authProvider).user?.name ?? '';
        unawaited(
          NotificationService.sendNotification(
            toUid: authorUid,
            type: 'review_liked',
            fromName: myName,
            fromUid: uid,
            extra: {'venueName': venueName, 'reviewId': reviewId},
          ),
        );
      }
    } catch (e) {
      debugPrint('[toggleLike] Firestore yazma hatası: $e');
    }
  }
}

final reviewProvider = NotifierProvider<ReviewNotifier, ReviewState>(
  ReviewNotifier.new,
);

// ── Mekana göre yorumlar (tek seferlik, geriye dönük uyumluluk) ──────────────
final venueReviewsProvider =
    FutureProvider.family<List<VenueReviewModel>, String>((ref, placeId) async {
      return ref.read(reviewProvider.notifier).loadReviewsForVenue(placeId);
    });

// ── Mekana göre yorumlar — GERÇEK ZAMANLI STREAM (otomatik yeniden deneme) ────
//
// `.snapshots()` ile Firestore'daki her değişikliği (beğeni ekleme/kaldırma,
// yorum silme, yeni yorum) tüm cihazlara anında yansıtır.
//
// Sayfa ilk açıldığında (özellikle Firestore bağlantısı kurulmadan önce) stream
// geçici bir hata alabiliyordu — bu durumda VenueDetailPage hata durumuna
// düşüyor ve kullanıcı "Tekrar dene" tuşuna basmak zorunda kalıyordu. Çözüm:
// StreamController + otomatik yeniden deneme: ilk 3 hatada 2sn bekleyip yeniden
// abone olur; spinner göstererek beklediği için kullanıcı müdahalesi gerekmez.
// 3 deneme sonunda da hata alınırsa controller'a hata iletilir (gerçek hata UI).
final venueReviewsStreamProvider =
    StreamProvider.family<List<VenueReviewModel>, String>((ref, placeId) {
      final controller = StreamController<List<VenueReviewModel>>();
      int retries = 0;
      const maxRetries = 3;
      StreamSubscription<List<VenueReviewModel>>? sub;

      void startStream() {
        sub?.cancel();
        sub = FirebaseFirestore.instance
            .collection('venue_reviews')
            .where('placeId', isEqualTo: placeId)
            .snapshots()
            .map(
              (snap) =>
                  snap.docs
                      .map((d) => VenueReviewModel.fromMap(d.id, d.data()))
                      .toList()
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
            )
            .listen(
              (data) {
                retries = 0; // başarılı alım → sayacı sıfırla
                if (!controller.isClosed) controller.add(data);
              },
              onError: (Object e) async {
                if (controller.isClosed) return;
                if (retries < maxRetries) {
                  retries++;
                  await Future.delayed(const Duration(seconds: 2));
                  if (!controller.isClosed) startStream();
                } else {
                  controller.addError(e); // 3 denemede başarısız → hatayı ilet
                }
              },
              cancelOnError: true,
            );
      }

      startStream();

      ref.onDispose(() {
        sub?.cancel();
        controller.close();
      });

      return controller.stream;
    });

// ── Kullanıcının kendi yorumları ──────────────────────────────────────────────
final myReviewsProvider = FutureProvider.family<List<VenueReviewModel>, String>(
  (ref, uid) async {
    return ref.read(reviewProvider.notifier).loadMyReviews(uid);
  },
);

// ── Ana sayfa carousel'i için "yakınınızdaki beğenilen mekanlar" ─────────────
//
// SADECE gerçek kullanıcı yorumları gösterilir — sahte/bot yorum YOK.
// Henüz hiç yorum yoksa liste boş döner; home_page.dart bu durumda
// 'home.no_reviews_hint' mesajını gösteriyor (carousel'i sahte içerikle
// doldurmak yerine dürüstçe "henüz yorum yok" demek tercih edildi).
//
// NOT (konum filtresi): Önceden bu bölüm TÜM kullanıcıların TÜM yorumlarını
// konumdan bağımsız, sadece puana göre sıralayıp gösteriyordu — bu yüzden
// örn. İstanbul'da yaşayan birine Kocaeli'deki bir mekanın yorumu "öne
// çıkan" olarak gösterilebiliyordu (kullanıcının gerçekte gidemeyeceği bir
// mesafe). Artık kullanıcının kayıtlı konumu (UserModel.lat/lng) biliniyorsa
// sadece [AppConfig.nearbyLikedVenuesRadiusKm] (10km) çapındaki yorumlar
// dikkate alınıyor — konum henüz kayıtlı değilse (örn. profil tamamlanmadan
// önce), boş bir carousel göstermek yerine eski davranışa (filtresiz) geri
// dönülüyor.
//
// NOT: orderBy('rating',...).orderBy('createdAt',...) çift sıralaması
// Firestore'da composite index gerektiriyor; index oluşturulmadığı için
// sorgu FAILED_PRECONDITION ile tamamen başarısız oluyordu (canlı loglarda
// görüldü) — bu da eklenen yorumların ana sayfada hiç görünmemesinin asıl
// sebebiydi. Çözüm: index gerektirmeyen basit bir sorgu + client-side sort.
final topReviewsProvider = FutureProvider<List<VenueReviewModel>>((ref) async {
  try {
    final snap = await FirebaseFirestore.instance
        .collection('venue_reviews')
        .limit(50)
        .get();
    var reviews = snap.docs
        .map((d) => VenueReviewModel.fromMap(d.id, d.data()))
        .toList();

    final blocked = ref.watch(blockedUidsProvider);
    reviews = reviews.where((r) => !blocked.contains(r.authorUid)).toList();

    final me = ref.watch(currentUserProvider);
    final myLat = me?.lat;
    final myLng = me?.lng;
    if (myLat != null && myLng != null) {
      reviews = reviews.where((r) {
        if (r.lat == null || r.lng == null) return false;
        final distanceKm = GeoUtils.haversineKm(myLat, myLng, r.lat!, r.lng!);
        return distanceKm <= AppConfig.nearbyLikedVenuesRadiusKm;
      }).toList();
    }

    reviews.sort((a, b) {
      final ratingCmp = b.rating.compareTo(a.rating);
      if (ratingCmp != 0) return ratingCmp;
      return b.createdAt.compareTo(a.createdAt);
    });
    return reviews.take(15).toList();
  } catch (e) {
    return [];
  }
});
