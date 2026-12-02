import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/utils/travel_time_estimator.dart';
import 'package:meetit/features/match/models/place_result.dart';
import 'package:meetit/features/match/providers/saved_venues_provider.dart';
import 'package:meetit/features/match/providers/venue_search_provider.dart';
import 'package:meetit/features/match/widgets/travel_chip.dart';
import 'package:url_launcher/url_launcher.dart';

// ── Mekan Kartı (Places API) ──────────────────────────────────────────────────

class VenueCard extends ConsumerWidget {
  final PlaceResult place;
  final int rank;
  // ignore: avoid_field_initializers_in_const_classes
  final BuildContext context;
  const VenueCard({
    super.key,
    required this.place,
    required this.rank,
    required this.context,
  });

  Color _rankColor(BuildContext ctx) {
    if (rank == 1) return const Color(0xFFFFD700);
    if (rank == 2) return const Color(0xFFC0C0C0);
    if (rank == 3) return const Color(0xFFCD7F32);
    return ctx.colors.border;
  }

  Future<void> _openInMaps(WidgetRef ref) async {
    // 📍 GECİKME DÜZELTMESİ (2026-06-28): bkz. attempt_meet_page.dart'taki
    // aynı düzeltme — bu kayıt artık AWAIT EDİLMİYOR, harita anında açılır.
    unawaited(ref.read(navigatedVenuesProvider.notifier).add(place));
    final uri = Uri.parse(place.googleMapsDirectionsUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: rank <= 3
              ? _rankColor(context).withValues(alpha: 0.5)
              : context.colors.border,
        ),
        boxShadow: rank == 1
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Fotoğraf ────────────────────────────────────────────────────────
          if (place.photoUrl != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: CachedNetworkImage(
                imageUrl: place.photoUrl!,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (_, _) => Container(
                  height: 160,
                  color: context.colors.primary.withValues(alpha: 0.06),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: context.colors.primary,
                      strokeWidth: 2,
                    ),
                  ),
                ),
                errorWidget: (_, _, _) => Container(
                  height: 100,
                  color: context.colors.primary.withValues(alpha: 0.06),
                  child: Center(
                    child: Icon(
                      Iconsax.gallery_slash,
                      color: context.colors.hint,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ),

          // ── İçerik ──────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Üst satır: rozet + isim
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sıralama rozeti
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: rank <= 3
                            ? _rankColor(context).withValues(alpha: 0.15)
                            : Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '$rank',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: rank <= 3 ? _rankColor(context) : null,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: context.colors.textPrimary,
                            ),
                          ),
                          if (place.vicinity != null)
                            Text(
                              place.vicinity!,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.colors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ── MeetIt community badge ───────────────────────────────────
                if (place.communityLikes >= 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: context.colors.primary.withValues(
                                alpha: 0.35,
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.favorite_rounded,
                                size: 12,
                                color: context.colors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "MeetIt'te ${place.communityLikes} beğeni",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: context.colors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                SizedBox(height: 10),

                // Alt satır: tip etiketi + puan + durum + harita butonu
                Row(
                  children: [
                    // Tip etiketi
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        place.primaryTypeLabel,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.colors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Rating
                    if (place.rating != null) ...[
                      RatingBarIndicator(
                        rating: place.rating!,
                        itemBuilder: (context, _) => const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFB800),
                        ),
                        itemCount: 5,
                        itemSize: 10,
                        unratedColor: Colors.grey.withValues(alpha: 0.3),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        place.ratingText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: context.colors.textPrimary,
                        ),
                      ),
                      if (place.userRatingsTotal != null)
                        Text(
                          ' (${place.userRatingsTotal})',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.colors.textSecondary,
                          ),
                        ),
                    ],

                    // Fiyat etiketi
                    if (place.priceLabelText != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4CAF50).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          place.priceLabelText!,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4CAF50),
                          ),
                        ),
                      ),
                    ],

                    const Spacer(),

                    // Haritada Gör (küçük link)
                    GestureDetector(
                      onTap: () async {
                        final uri = Uri.parse(place.googleMapsUrl);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Iconsax.export_2,
                            size: 12,
                            color: context.colors.hint,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'match.open_maps'.tr(),
                            style: TextStyle(
                              fontSize: 11,
                              color: context.colors.hint,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ── Ulaşım süresi (GERÇEK — Google Distance Matrix API) ──────
                // NOT (güncelleme): Önceden kuş uçuşu mesafe + ortalama hız
                // varsayımıyla TAHMİN ediliyordu. Kullanıcı bunun gerçekliği
                // yansıtmadığını belirtti (örn. boğaz/köprü girince tahmin çok
                // sapıyor) — artık asıl veri kaynağı `venueSearchProvider`
                // üzerinden önceden (notifier içinde) hesaplanmış GERÇEK API
                // verisi. Süreler arama sonrası arka planda çekildiği için ilk
                // anda bu map boş olabilir; o sırada chip'ler gösterilmez,
                // veri gelince otomatik belirir (Consumer zaten dinliyor).
                // API'ye ulaşılamazsa o mekan için `isApproximate: true` ile
                // kuş uçuşu fallback'i kullanılır ve chip'te "~" öneki çıkar;
                // gerçek API verisinde "~" YOKTUR.
                Consumer(
                  builder: (ctx, ref, _) {
                    final estimate = ref.watch(
                      venueSearchProvider.select(
                        (s) => s.travelEstimates[place.placeId],
                      ),
                    );
                    if (estimate == null) {
                      return const SizedBox.shrink();
                    }
                    final prefix = estimate.isApproximate ? '~' : '';
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (estimate.carMinutes != null)
                            TravelChip(
                              icon: Iconsax.car,
                              label:
                                  '$prefix${formatTravelMinutes(estimate.carMinutes!)}',
                            ),
                          if (estimate.transitMinutes != null)
                            TravelChip(
                              icon: Iconsax.bus,
                              label:
                                  '$prefix${formatTravelMinutes(estimate.transitMinutes!)}',
                            ),
                          if (estimate.walkMinutes != null)
                            TravelChip(
                              icon: Iconsax.routing_2,
                              label:
                                  '$prefix${formatTravelMinutes(estimate.walkMinutes!)}',
                            ),
                        ],
                      ),
                    );
                  },
                ),

                // ── Kaydet + Gitmeye Başla ───────────────────────────────────
                const SizedBox(height: 10),
                Consumer(
                  builder: (ctx, ref, _) {
                    final isSaved = ref.watch(
                      savedVenuesProvider.select(
                        (list) => list.any((p) => p.placeId == place.placeId),
                      ),
                    );
                    return Row(
                      children: [
                        // Kaydet butonu
                        Expanded(
                          child: GestureDetector(
                            onTap: () => ref
                                .read(savedVenuesProvider.notifier)
                                .toggle(place),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isSaved
                                    ? context.colors.primary.withValues(
                                        alpha: 0.12,
                                      )
                                    : context.colors.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSaved
                                      ? context.colors.primary
                                      : context.colors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isSaved ? Iconsax.save_add : Iconsax.save_2,
                                    size: 16,
                                    color: isSaved
                                        ? context.colors.primary
                                        : context.colors.textSecondary,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    isSaved
                                        ? 'match.saved'.tr()
                                        : 'match.save'.tr(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isSaved
                                          ? context.colors.primary
                                          : context.colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Gitmeye Başla butonu
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _openInMaps(ref),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: context.colors.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Iconsax.send_2,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'match.navigate'.tr(),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                // Açık mı?
                if (place.isOpenNow) ...[
                  SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Color(0xFF3FB950),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'match.now_open'.tr(),
                        style: TextStyle(
                          fontSize: 11,
                          color: context.colors.success,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
