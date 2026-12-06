import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:image_picker/image_picker.dart';
import 'package:meetit/features/auth/widgets/guest_upgrade.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/constants/emerald_palette.dart';
import 'package:meetit/core/utils/text_utils.dart';
import 'package:meetit/features/share_links/web_links.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meetit/core/widgets/app_alert.dart';
import 'package:meetit/core/widgets/circular_avatar.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/friend_profile_page.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/friends/widgets/block_dialogs.dart';
import 'package:meetit/features/match/models/place_result.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/match/services/places_service.dart';
import 'package:meetit/features/match/services/venue_rating_service.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/features/reviews/notifiers/review_notifier.dart';
import 'package:url_launcher/url_launcher.dart';

/// Bir mekanın placeId'sinden TÜM Google fotoğraflarını çeker.
///
/// VenueDetailPage hangi yoldan açılmış olursa olsun (arama sonucu, kendi/
/// arkadaş profili yorumu, kaydedilenler, ana sayfa carousel'i...) elde
/// genelde sadece TEK bir venuePhotoUrl bulunuyor — çünkü o veriler
/// Firestore'daki yorum dokümanında veya basitleştirilmiş PlaceResult'ta
/// tek foto olarak saklı. Galerinin gerçekten "galeri" olabilmesi için
/// placeId üzerinden Place Details ile ek fotoğraflar burada çekiliyor.
final venuePhotosProvider = FutureProvider.family<List<String>, String>((
  ref,
  placeId,
) {
  return PlacesService.fetchPhotoUrls(placeId);
});

/// Mekanın Google puanı — elde PlaceResult yokken (yorum kartları vb.)
/// kullanılır. Önce paylaşımlı önbellek, yoksa tek seferlik Google isteği
/// (bkz. VenueRatingService).
final venueGoogleRatingProvider =
    FutureProvider.family<VenueGoogleRating, String>((ref, placeId) {
      return VenueRatingService.fetch(placeId);
    });

/// Tek bir mekanın detay sayfası: fotoğraf + Google puanı + yorum listesi +
/// (ziyaret edilmişse) yorum ekleme aksiyonu.
///
/// Arama sonuçlarından (PlaceResult ile) veya carousel/yorum kartından
/// (sadece placeId + ad + adres + fotoğraf + opsiyonel puan bilgisiyle)
/// açılabilir — bu yüzden PlaceResult zorunlu değil, gerekli alanlar
/// doğrudan named parametre olarak da verilebilir.
class VenueDetailPage extends ConsumerWidget {
  final String placeId;
  final String venueName;
  final String? venueAddress;
  final String? venuePhotoUrl;
  // Mekanın TÜM resmi Google fotoğrafları (varsa). Tek `venuePhotoUrl`
  // (geriye dönük uyum için hâlâ tutuluyor) yerine bu doluysa galeri bunu
  // kullanır — bu sayede kullanıcı yorum fotoğrafı olmasa da mekanın
  // gerçek galerisi dönebiliyor.
  final List<String> venuePhotoUrls;
  final double? googleRating;
  final int? googleRatingCount;
  final double? lat;
  final double? lng;

  const VenueDetailPage({
    super.key,
    required this.placeId,
    required this.venueName,
    this.venueAddress,
    this.venuePhotoUrl,
    this.venuePhotoUrls = const [],
    this.googleRating,
    this.googleRatingCount,
    this.lat,
    this.lng,
  });

  /// PlaceResult'tan kolayca oluşturmak için yardımcı kurucu.
  factory VenueDetailPage.fromPlace(PlaceResult place, {Key? key}) {
    return VenueDetailPage(
      key: key,
      placeId: place.placeId,
      venueName: place.name,
      venueAddress: place.vicinity,
      venuePhotoUrl: place.photoUrl,
      venuePhotoUrls: place.photoUrls,
      googleRating: place.rating,
      googleRatingCount: place.userRatingsTotal,
      lat: place.lat,
      lng: place.lng,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Google puanı: sayfaya PlaceResult'la geldiyse o; gelmediyse (örn.
    // ana sayfadaki yorum kartından açıldıysa) önbellek/Google'dan tamamlanır.
    final fallbackRating = googleRating == null
        ? ref.watch(venueGoogleRatingProvider(placeId)).valueOrNull
        : null;
    final gRating = googleRating ?? fallbackRating?.rating;
    final gRatingCount = googleRatingCount ?? fallbackRating?.count;
    // Stream provider: beğeni/silme/yeni yorum tüm cihazlara anında yansır.
    final reviewsAsync = ref.watch(venueReviewsStreamProvider(placeId));
    final navigatedVenues = ref.watch(navigatedVenuesProvider);
    final hasVisited = navigatedVenues.any((v) => v.placeId == placeId);
    // Spam'i önlemek için bir kullanıcı bir mekana sadece BİR yorum
    // yapabilir — burada kullanıcının bu mekana zaten yorumu var mı
    // kontrol ediliyor (asıl yazma anındaki son kontrol review_notifier'da).
    final currentUser = ref.watch(currentUserProvider);
    final reviewsForCheck = reviewsAsync.value ?? const <VenueReviewModel>[];
    final hasOwnReview =
        currentUser != null &&
        reviewsForCheck.any((r) => r.authorUid == currentUser.uid);
    // placeId üzerinden Place Details'ten çekilen TÜM resmi fotoğraflar —
    // sayfa hangi yoldan açılmış olursa olsun (sadece tek venuePhotoUrl
    // elde olsa bile) çalışır, asıl çoklu-foto kaynağı bu.
    final fetchedPhotosAsync = ref.watch(venuePhotosProvider(placeId));
    final fetchedPhotos = fetchedPhotosAsync.value ?? const <String>[];

    // Mekan hakkındaki tüm fotoğraflar: Place Details'ten çekilenler +
    // (varsa) elimizdeki resmi mekan fotoğraf(lar)ı + kullanıcıların
    // yorumlarına eklediği fotoğraflar — tek statik foto yerine galeri
    // olarak gösterilir, tek foto amatör kaçtığı için birden fazlaysa
    // dönen bir carousel'e dönüştürüldü.
    // Engellenen / engelleyen kullanıcıların yorumları gösterilmez.
    final blockedUids = ref.watch(blockedUidsProvider);
    final reviews = (reviewsAsync.value ?? const <VenueReviewModel>[])
        .where((r) => !blockedUids.contains(r.authorUid))
        .toList();
    final galleryPhotos = <String>{
      ...fetchedPhotos,
      if (venuePhotoUrls.isNotEmpty) ...venuePhotoUrls else ?venuePhotoUrl,
      ...reviews.map((r) => r.photoUrl).whereType<String>(),
    }.toList();
    final hasPhotos = galleryPhotos.isNotEmpty;

    // Kaydet / Tarif Al butonları için minimal bir PlaceResult — sayfa hangi
    // yoldan açılmış olursa olsun (lat/lng bilinmiyorsa 0) çalışır, aynı
    // fallback "Yorum Ekle" akışında da kullanılıyor.
    final place = PlaceResult(
      placeId: placeId,
      name: venueName,
      vicinity: venueAddress,
      rating: gRating,
      userRatingsTotal: gRatingCount,
      lat: lat ?? 0,
      lng: lng ?? 0,
    );
    final savedVenues = ref.watch(savedVenuesProvider);
    final isSaved = savedVenues.any((p) => p.placeId == placeId);

    return Scaffold(
      backgroundColor: context.colors.scaffold,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: hasPhotos ? 260 : 0,
            pinned: true,
            backgroundColor: context.colors.card,
            foregroundColor: hasPhotos
                ? Colors.white
                : context.colors.textPrimary,
            leading: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: hasPhotos
                      ? Colors.black.withValues(alpha: 0.35)
                      : Colors.transparent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Iconsax.arrow_left_2,
                  color: hasPhotos ? Colors.white : context.colors.textPrimary,
                  size: 18,
                ),
              ),
            ),
            // Paylaş: geri butonuyla aynı yuvarlak stil, sağ üstte.
            actions: [
              Builder(
                builder: (btnContext) => GestureDetector(
                  onTap: () => _shareVenue(btnContext, place),
                  child: Container(
                    width: 40,
                    margin: const EdgeInsets.fromLTRB(0, 8, 12, 8),
                    decoration: BoxDecoration(
                      color: hasPhotos
                          ? Colors.black.withValues(alpha: 0.35)
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Iconsax.export_2,
                      color: hasPhotos
                          ? Colors.white
                          : context.colors.textPrimary,
                      size: 18,
                      semanticLabel: 'venue_detail.share'.tr(),
                    ),
                  ),
                ),
              ),
            ],
            flexibleSpace: hasPhotos
                ? FlexibleSpaceBar(
                    background: _VenuePhotoGallery(photos: galleryPhotos),
                  )
                : null,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    venueName,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  if (venueAddress != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      venueAddress!,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // Ana eylem "Yol tarifi" (dolu zümrüt, geniş); "Kaydet"
                  // ikincil (kart rengi, kayıtlıyken zümrüt tonlu).
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: _VenueActionButton(
                          icon: Iconsax.routing,
                          label: 'venue_detail.get_directions'.tr(),
                          style: _ActionStyle.primary,
                          onTap: () async {
                            unawaited(
                              ref
                                  .read(navigatedVenuesProvider.notifier)
                                  .add(place),
                            );
                            final uri = Uri.parse(
                              place.googleMapsDirectionsUrl,
                            );
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _VenueActionButton(
                          icon: isSaved ? Iconsax.save_2 : Iconsax.save_add,
                          label: isSaved
                              ? 'venue_detail.saved'.tr()
                              : 'venue_detail.save'.tr(),
                          style: isSaved
                              ? _ActionStyle.tinted
                              : _ActionStyle.neutral,
                          onTap: () => ref
                              .read(savedVenuesProvider.notifier)
                              .toggle(place),
                        ),
                      ),
                    ],
                  ),
                  if (gRating != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        RatingBarIndicator(
                          rating: gRating,
                          itemBuilder: (context, _) => const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFB800),
                          ),
                          itemCount: 5,
                          itemSize: 16,
                          unratedColor: Colors.grey.withValues(alpha: 0.3),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          gRating.toStringAsFixed(1),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        if (gRatingCount != null) ...[
                          const SizedBox(width: 4),
                          Text(
                            'venue_detail.rating_count'.tr(
                              namedArgs: {'count': '$gRatingCount'},
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                  Text(
                    'venue_detail.reviews_section'.tr(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: context.colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
          reviewsAsync.when(
            data: (reviews) {
              if (reviews.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'venue_detail.no_reviews'.tr(),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _ReviewTile(review: reviews[i]),
                    childCount: reviews.length,
                  ),
                ),
              );
            },
            loading: () => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(
                    color: context.colors.primary,
                  ),
                ),
              ),
            ),
            error: (err, _) => SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        color: context.colors.textSecondary,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Yorumlar yüklenemedi',
                        style: TextStyle(color: context.colors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            ref.invalidate(venueReviewsStreamProvider(placeId)),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Tekrar dene'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              // Üç durum: (1) zaten yorum yapılmış — spam'i önlemek için bir
              // kullanıcı bir mekana sadece BİR yorum yapabilir, buton yerine
              // bilgi notu gösterilir; (2) ziyaret edilmiş ve henüz yorum
              // yapılmamış — Yorum Ekle butonu; (3) hiç ziyaret edilmemiş —
              // "önce ziyaret et" notu.
              child: hasOwnReview
                  ? _InfoNote(
                      icon: Iconsax.check,
                      text: 'venue_detail.already_reviewed'.tr(),
                    )
                  : hasVisited
                  ? _VenueActionButton(
                      icon: Iconsax.message_add_1,
                      label: 'venue_detail.add_review'.tr(),
                      style: _ActionStyle.neutral,
                      onTap: () => showAddReviewSheet(
                        context,
                        ref,
                        PlaceResult(
                          placeId: placeId,
                          name: venueName,
                          vicinity: venueAddress,
                          // photoReference bilinmiyor (sadece hazır URL
                          // var); gerçek fotoğrafı venuePhotoUrlOverride
                          // ile veriyoruz.
                          photoReference: null,
                          rating: gRating,
                          userRatingsTotal: gRatingCount,
                          lat: lat ?? 0,
                          lng: lng ?? 0,
                        ),
                        overridePhotoUrl: venuePhotoUrl,
                      ),
                    )
                  : _InfoNote(
                      icon: Iconsax.info_circle,
                      text: 'venue_detail.must_visit_first'.tr(),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Mekan paylaşma ───────────────────────────────────────────────────────────
//
// Mekan adı + adres + Google Maps linki + uygulama indirme linki. [context]
// paylaş butonunun kendi context'i — iPad'de paylaşım penceresi oradan açılır.
Future<void> _shareVenue(BuildContext context, PlaceResult place) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final address = place.vicinity == null ? '' : '\n${place.vicinity}';
  await SharePlus.instance.share(
    ShareParams(
      text: 'venue_detail.share_text'.tr(
        namedArgs: {
          'name': place.name,
          'address': address,
          'maps': place.googleMapsUrl,
          'app': WebLinks.download().toString(),
        },
      ),
      sharePositionOrigin: origin,
    ),
  );
}

// ── Mekan Aksiyon Butonu ─────────────────────────────────────────────────────
//
// Mekan detayındaki tüm butonlar (Yol tarifi / Kaydet / Yorum Ekle) aynı
// şekil dilinde: 50 yükseklik, 16 köşe, çerçevesiz.
//  • primary — dolu zümrüt (ana eylem)
//  • tinted  — zümrüt tonlu (aktif durum, ör. kayıtlı)
//  • neutral — uygulamanın kart rengi, zümrüt ikon
enum _ActionStyle { primary, tinted, neutral }

class _VenueActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final _ActionStyle style;
  final VoidCallback onTap;

  const _VenueActionButton({
    required this.icon,
    required this.label,
    required this.style,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkTheme;
    final (Color bg, Color iconColor, Color textColor) = switch (style) {
      _ActionStyle.primary => (Emerald.base, Colors.white, Colors.white),
      _ActionStyle.tinted => (
        Emerald.base.withValues(alpha: isDark ? 0.20 : 0.16),
        context.accentStrong,
        context.accentStrong,
      ),
      _ActionStyle.neutral => (
        context.colors.card,
        context.accentStrong,
        context.colors.textPrimary,
      ),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 19, color: iconColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Bilgi Notu (ziyaret/yorum durum bildirimi) ────────────────────────────────
//
// "Önce ziyaret et" ve "zaten yorum yaptın" notları birebir aynı görünümü
// paylaşıyor; tekrarı önlemek için ortak widget'a çıkarıldı.
class _InfoNote extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoNote({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: context.colors.hint, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: context.colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Mekan Fotoğraf Galerisi ───────────────────────────────────────────────────
//
// Tek statik foto yerine: mekanın resmi fotoğrafı + kullanıcıların yorumlara
// eklediği fotoğraflardan oluşan, otomatik dönen (ve elle kaydırılabilen)
// bir carousel. Tek foto varsa sade şekilde gösterilir, dönmez.
class _VenuePhotoGallery extends StatefulWidget {
  final List<String> photos;
  const _VenuePhotoGallery({required this.photos});

  @override
  State<_VenuePhotoGallery> createState() => _VenuePhotoGalleryState();
}

class _VenuePhotoGalleryState extends State<_VenuePhotoGallery>
    with SingleTickerProviderStateMixin {
  late final PageController _controller = PageController();
  Timer? _timer;
  int _page = 0;

  // Tek foto kaldığında (kullanıcı yorum fotoğrafı yoksa ve mekanın
  // Google'da sadece 1 resmi varsa) sabit/durağan bir kare hoş durmuyordu.
  // Bu yüzden tek fotoda da yavaş, sürekli bir "Ken Burns" zoom efekti
  // uygulanıyor — hareket varmış gibi hissettirip statik görünümü kırıyor.
  late final AnimationController _zoomController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 8),
  )..repeat(reverse: true);
  late final Animation<double> _zoom = Tween<double>(
    begin: 1.0,
    end: 1.12,
  ).animate(CurvedAnimation(parent: _zoomController, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    if (widget.photos.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 4), (_) {
        if (!mounted) return;
        _page = (_page + 1) % widget.photos.length;
        _controller.animateToPage(
          _page,
          duration: const Duration(milliseconds: 500),
          // Ekran üstünde kayan foto: güçlü ease-in-out.
          curve: const Cubic(0.77, 0, 0.175, 1),
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _zoomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _controller,
          itemCount: widget.photos.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: _zoom,
            builder: (context, child) =>
                Transform.scale(scale: _zoom.value, child: child),
            child: CachedNetworkImage(
              imageUrl: widget.photos[i],
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(color: context.colors.border),
              errorWidget: (_, _, _) => Container(
                color: context.colors.primary.withValues(alpha: 0.1),
                child: Icon(
                  Iconsax.location,
                  size: 48,
                  color: context.colors.primary,
                ),
              ),
            ),
          ),
        ),
        // Alt kenara hafif koyu gradyan — fotoğrafın altı çok parlak/düz
        // olursa nokta göstergeleri ve geri butonu sırtı seçilmiyordu, bu
        // aynı zamanda görsele bir derinlik/"profesyonel" his katıyor.
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 90,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0x99000000)],
              ),
            ),
          ),
        ),
        if (widget.photos.length > 1)
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.photos.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        if (widget.photos.length > 1)
          Positioned(
            bottom: 14,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Iconsax.gallery, size: 12, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    '${_page + 1}/${widget.photos.length}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

// ── Yorum Satırı ──────────────────────────────────────────────────────────────

class _ReviewTile extends ConsumerStatefulWidget {
  final VenueReviewModel review;
  const _ReviewTile({required this.review});

  @override
  ConsumerState<_ReviewTile> createState() => _ReviewTileState();
}

class _ReviewTileState extends ConsumerState<_ReviewTile>
    with SingleTickerProviderStateMixin {
  // Instagram'daki gibi: yoruma çift dokununca kalp ikonu kısaca büyüyüp
  // kaybolur. Bu animasyon sadece görsel geri bildirim — beğeni durumunu
  // `reviewProvider` (Firestore) zaten ayrı yönetiyor.
  late final AnimationController _heartController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Animation<double> _heartScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.2,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 35,
    ),
    TweenSequenceItem(tween: ConstantTween(1.2), weight: 20),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.2,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeIn)),
      weight: 45,
    ),
  ]).animate(_heartController);

  VenueReviewModel get review => widget.review;

  @override
  void dispose() {
    _heartController.dispose();
    super.dispose();
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'time.just_now'.tr();
    if (diff.inMinutes < 60) return '${diff.inMinutes} ${'time.min_ago'.tr()}';
    if (diff.inHours < 24) return '${diff.inHours} ${'time.hr_ago'.tr()}';
    if (diff.inDays < 7) return '${diff.inDays} ${'time.days_ago'.tr()}';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  Future<void> _toggleLike(WidgetRef ref, String uid) async {
    // Stream provider otomatik güncellediği için invalidate'e gerek yok.
    await ref
        .read(reviewProvider.notifier)
        .toggleLike(
          reviewId: review.id,
          uid: uid,
          isCurrentlyLiked: review.isLikedBy(uid),
          authorUid: review.authorUid,
          venueName: review.venueName,
        );
  }

  // Çift dokunma: Instagram'da olduğu gibi SADECE beğenir, asla beğeniyi
  // geri almaz — yorum zaten beğenilmişse sadece kalp animasyonu oynar.
  Future<void> _doubleTapLike(WidgetRef ref, String? uid) async {
    _heartController.forward(from: 0);
    if (uid == null) return;
    if (!review.isLikedBy(uid)) {
      await _toggleLike(ref, uid);
    }
  }

  void _showReportSheet(
    BuildContext context,
    WidgetRef ref,
    String reporterUid,
  ) {
    final reasons = [
      (icon: Iconsax.slash, label: 'safety.reason_inappropriate'.tr()),
      (icon: Iconsax.information, label: 'safety.reason_spam_review'.tr()),
      (icon: Iconsax.danger, label: 'safety.reason_hate'.tr()),
      (icon: Iconsax.user_remove, label: 'safety.reason_bullying'.tr()),
      (icon: Iconsax.more_circle, label: 'safety.reason_other'.tr()),
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => Container(
        decoration: BoxDecoration(
          color: context.colors.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              // Handle
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              // Başlık satırı
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.colors.error.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Iconsax.warning_2,
                        color: context.colors.error,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'safety.report_review_title'.tr(),
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        Text(
                          'safety.report_choose_reason'.tr(),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Divider(color: context.colors.border, height: 1),
              const SizedBox(height: 8),
              ...reasons.map(
                (r) => InkWell(
                  onTap: () async {
                    Navigator.pop(context);
                    await ref
                        .read(reviewProvider.notifier)
                        .reportReview(
                          reviewId: review.id,
                          reporterUid: reporterUid,
                          reason: r.label,
                        );
                    // Şikâyetten sonra yorum sahibini engellemeyi teklif et.
                    if (context.mounted && review.authorUid != reporterUid) {
                      await showBlockUserDialog(
                        context,
                        ref,
                        uid: review.authorUid,
                        name: review.authorName,
                        afterReport: true,
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          r.icon,
                          size: 20,
                          color: context.colors.textSecondary,
                        ),
                        const SizedBox(width: 14),
                        Text(
                          r.label,
                          style: TextStyle(
                            fontSize: 14,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Iconsax.arrow_right_3,
                          size: 16,
                          color: context.colors.hint,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, String uid) {
    showAppAlert(
      context: context,
      type: AppAlertType.confirm,
      title: 'review.delete_review'.tr(),
      text: 'review.delete_review_confirm'.tr(),
      confirmBtnText: 'common.delete'.tr(),
      cancelBtnText: 'common.cancel'.tr(),
      confirmBtnColor: context.colors.error,
      onConfirmBtnTap: () async {
        Navigator.pop(context);
        await ref.read(reviewProvider.notifier).deleteReview(review.id);
        // venueReviewsStreamProvider stream olduğu için invalidate gerekmez.
        ref.invalidate(myReviewsProvider(uid));
        ref.invalidate(topReviewsProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final isOwn = user != null && user.uid == review.authorUid;
    // Yorumu bir arkadaşın yazdıysa avatarına/adına dokununca onun
    // profiline gidilir. Arkadaş olmayanlar ve kendi yorumun için
    // dokunma bir şey yapmaz.
    final friend = isOwn
        ? null
        : ref
              .watch(connectionsProvider)
              .where((f) => f.uid == review.authorUid)
              .firstOrNull;
    void openFriendProfile() {
      final f = friend;
      if (f == null) return;
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => FriendProfilePage(friend: f)));
    }

    // Yorumun her yerine (yıldız/sil ikonu hariç) çift dokununca beğen —
    // tek dokunmadaki kalp ikonu zaten ayrı bir GestureDetector ile toggle
    // ediyor, çift dokunma ise Instagram'daki gibi sadece beğenir ve kısa
    // bir kalp animasyonu gösterir.
    return GestureDetector(
      onDoubleTap: () => _doubleTapLike(ref, user?.uid),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.colors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: friend != null ? openFriendProfile : null,
                      child: CircularAvatar(
                        name: review.authorName,
                        photoUrl: review.authorPhotoUrl,
                        radius: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: friend != null ? openFriendProfile : null,
                            child: Text(
                              titleCaseName(review.authorName),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.colors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            _timeAgo(review.createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.colors.hint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    RatingBarIndicator(
                      rating: review.rating.toDouble(),
                      itemBuilder: (context, _) => const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFFFB800),
                      ),
                      itemCount: 5,
                      itemSize: 13,
                      unratedColor: Colors.grey.withValues(alpha: 0.3),
                    ),
                    if (isOwn) ...[
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => _confirmDelete(context, ref, user.uid),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Iconsax.note_remove,
                            size: 18,
                            color: context.colors.error,
                          ),
                        ),
                      ),
                    ] else if (user != null) ...[
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => _showReportSheet(context, ref, user.uid),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Iconsax.warning_2,
                            size: 17,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (review.comment != null && review.comment!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    review.comment!,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.colors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ],
                if (review.photoUrl != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(
                      imageUrl: review.photoUrl!,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: user == null ? null : () => _toggleLike(ref, user.uid),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        user != null && review.isLikedBy(user.uid)
                            ? Iconsax.heart
                            : Iconsax.heart,
                        size: 16,
                        color: user != null && review.isLikedBy(user.uid)
                            ? context.colors.error
                            : context.colors.hint,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${review.likeCount}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Çift dokunmada kısaca büyüyüp kaybolan kalp — gerçek kullanıcı
          // etkileşimini engellememesi için IgnorePointer ile sarılı.
          IgnorePointer(
            child: ScaleTransition(
              scale: _heartScale,
              child: Icon(
                Iconsax.heart,
                size: 90,
                color: Colors.white,
                shadows: [
                  Shadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Yorum Ekleme Bottom Sheet ─────────────────────────────────────────────────
//
// profile_page.dart'tan da (Tarifi Alınan Mekanlar > Yorum Ekle) doğrudan
// çağrılabilmesi için top-level fonksiyon olarak dışa açıldı.
Future<void> showAddReviewSheet(
  BuildContext context,
  WidgetRef ref,
  PlaceResult venue, {
  String? overridePhotoUrl,
}) async {
  // Yorum herkese açık içerik → misafirden önce hesap açması istenir.
  if (!await ensureFullAccount(context, ref)) return;
  if (!context.mounted) return;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) =>
        _AddReviewSheet(venue: venue, overridePhotoUrl: overridePhotoUrl),
  );
}

class _AddReviewSheet extends ConsumerStatefulWidget {
  final PlaceResult venue;
  final String? overridePhotoUrl;

  const _AddReviewSheet({required this.venue, this.overridePhotoUrl});

  @override
  ConsumerState<_AddReviewSheet> createState() => _AddReviewSheetState();
}

class _AddReviewSheetState extends ConsumerState<_AddReviewSheet> {
  final _commentCtrl = TextEditingController();
  int _rating = 0;
  File? _photo;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1000,
    );
    if (picked != null) setState(() => _photo = File(picked.path));
  }

  Future<void> _submit() async {
    if (_rating == 0) {
      showAppAlert(
        context: context,
        type: AppAlertType.warning,
        title: 'validation.missing_field'.tr(),
        text: 'review.select_rating_warning'.tr(),
        confirmBtnColor: context.colors.primary,
      );
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() => _isSubmitting = true);

    final added = await ref
        .read(reviewProvider.notifier)
        .addReview(
          authorUid: user.uid,
          authorName: user.name,
          authorPhotoUrl: user.photoUrl,
          venue: widget.venue,
          rating: _rating,
          comment: _commentCtrl.text.trim().isNotEmpty
              ? _commentCtrl.text.trim()
              : null,
          photo: _photo,
          venuePhotoUrlOverride: widget.overridePhotoUrl,
        );

    // venueReviewsStreamProvider stream olduğu için invalidate gerekmez;
    // yeni yorum Firestore'a yazıldı mı yazılmadı mı stream kendisi yakalıyor.
    ref.invalidate(myReviewsProvider(user.uid));
    ref.invalidate(topReviewsProvider);

    setState(() => _isSubmitting = false);

    if (!mounted) return;

    // Spam koruması: sayfa açıkken (örn. iki sekmeli/iki istek senaryosu)
    // kullanıcının bu mekana zaten bir yorumu oluşmuş olabilir — bu durumda
    // "eklendi" yerine "zaten yorum yaptın" bilgisi gösterilir.
    if (!added) {
      showAppAlert(
        context: context,
        type: AppAlertType.warning,
        title: 'review.already_reviewed_title'.tr(),
        text: 'review.already_reviewed_desc'.tr(),
        confirmBtnColor: context.colors.primary,
        onConfirmBtnTap: () {
          Navigator.pop(context); // alert kapat
          Navigator.pop(context); // sheet kapat
        },
      );
      return;
    }

    showAppAlert(
      context: context,
      type: AppAlertType.success,
      title: 'review.review_added'.tr(),
      text: 'review.review_added_desc'.tr(),
      confirmBtnColor: context.colors.primary,
      onConfirmBtnTap: () {
        Navigator.pop(context); // alert kapat
        Navigator.pop(context); // sheet kapat
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Klavye açıldığında viewInsets.bottom artıyor; bottom sheet'in
    // mainAxisSize.min Column'u bu durumda sığmayabiliyor (RenderFlex
    // overflow). Çözüm: içeriği SingleChildScrollView ile sarmalayıp
    // klavye açıkken aşağı kaydırılabilir hale getirmek — bu sayede
    // sabit yükseklikli yıldızlar/foto kutusu/buton hiçbir zaman taşmıyor.
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                'review.add_title'.tr(),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.venue.name,
                style: TextStyle(
                  fontSize: 13,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'review.rating_label'.tr(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              RatingBar.builder(
                initialRating: _rating.toDouble(),
                minRating: 0,
                direction: Axis.horizontal,
                allowHalfRating: false,
                itemCount: 5,
                itemSize: 36,
                itemPadding: const EdgeInsets.symmetric(horizontal: 3),
                unratedColor: Colors.grey.withValues(alpha: 0.3),
                itemBuilder: (context, _) =>
                    const Icon(Icons.star_rounded, color: Color(0xFFFFB800)),
                onRatingUpdate: (value) =>
                    setState(() => _rating = value.toInt()),
              ),
              const SizedBox(height: 16),
              Text(
                'review.comment_label'.tr(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _commentCtrl,
                maxLines: 3,
                maxLength: 280,
                decoration: InputDecoration(
                  hintText: 'review.comment_hint'.tr(),
                  hintStyle: TextStyle(
                    color: context.colors.hint,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: context.colors.card,
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.colors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: context.colors.primary,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'review.add_photo'.tr(),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _pickPhoto,
                child: _photo != null
                    ? Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              _photo!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: GestureDetector(
                              onTap: () => setState(() => _photo = null),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Iconsax.close_circle,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Container(
                        height: 100,
                        decoration: BoxDecoration(
                          color: context.colors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.colors.border),
                        ),
                        child: Center(
                          child: Icon(
                            Iconsax.image,
                            size: 32,
                            color: context.colors.hint,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'review.submit'.tr(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
