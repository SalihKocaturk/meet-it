import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax/iconsax.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/features/reviews/venue_detail_page.dart';

/// Profil / arkadaş profili / kaydedilenler ızgaralarında ortak yorum hücresi.
/// Yorum hücresinin görseli. Öncelik: kullanıcının kendi fotoğrafı →
/// mekanın güncel galeri fotoğrafı (detay sayfası ve ana sayfa ile aynı
/// önbellekli kaynak) → yorumda saklı eski referans → yazı kartı.
///
/// Yorumdaki saklı referans boş ya da süresi dolmuş olabildiği için tek
/// başına ona güvenilmiyor; aksi halde aynı mekan detayda fotoğraflı,
/// profilde fotoğrafsız görünüyordu.
class ReviewGridTile extends ConsumerWidget {
  final VenueReviewModel review;
  const ReviewGridTile({super.key, required this.review});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userPhoto = review.photoUrl;
    if (userPhoto != null) {
      return CachedNetworkImage(
        imageUrl: userPhoto,
        fit: BoxFit.cover,
        placeholder: (_, _) => Container(color: context.colors.border),
        errorWidget: (_, _, _) => _VenuePhoto(review: review),
      );
    }
    return _VenuePhoto(review: review);
  }
}

class _VenuePhoto extends ConsumerWidget {
  final VenueReviewModel review;
  const _VenuePhoto({required this.review});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fetched = ref.watch(venuePhotosProvider(review.placeId)).value;
    final fresh = fetched != null && fetched.isNotEmpty ? fetched.first : null;
    final url = fresh ?? review.displayPhotoUrl;
    if (url == null) return ReviewTextTile(review: review);
    return CachedNetworkImage(
      imageUrl: url,
      imageBuilder: (_, img) =>
          _VenuePhotoOverlayTile(review: review, image: img),
      placeholder: (_, _) => ReviewTextTile(review: review),
      errorWidget: (_, _, _) => ReviewTextTile(review: review),
    );
  }
}

/// Kullanıcının fotoğrafı yokken mekanın Google fotoğrafı: altta nötr
/// koyulaşma üstünde puan ve mekan adı.
class _VenuePhotoOverlayTile extends StatelessWidget {
  final VenueReviewModel review;
  final ImageProvider image;
  const _VenuePhotoOverlayTile({required this.review, required this.image});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image(image: image, fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.45, 1],
              colors: [Colors.transparent, Color(0xB3000000)],
            ),
          ),
        ),
        Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: i <= review.rating
                          ? ReviewTextTile._star
                          : Colors.white.withValues(alpha: 0.35),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                review.venueName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Fotoğrafsız yorum: yorumun kendisini gösteren sade yazı kartı.
/// Üstte puan, ortada yorum metni, altta mekan adı.
class ReviewTextTile extends StatelessWidget {
  final VenueReviewModel review;
  const ReviewTextTile({super.key, required this.review});

  static const _star = Color(0xFFFFC53D);

  @override
  Widget build(BuildContext context) {
    final comment = review.comment?.trim();
    final hasComment = comment != null && comment.isNotEmpty;
    return ColoredBox(
      color: context.colors.card,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(
                    Icons.star_rounded,
                    size: 12,
                    color: i <= review.rating
                        ? _star
                        : context.colors.textPrimary.withValues(alpha: 0.12),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: hasComment
                  ? LayoutBuilder(
                      builder: (context, c) {
                        final lineH =
                            12 *
                            1.35 *
                            MediaQuery.textScalerOf(context).scale(1);
                        final lines = (c.maxHeight / lineH).floor();
                        if (lines < 1) return const SizedBox.shrink();
                        return Text(
                          comment,
                          maxLines: lines,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: context.colors.textPrimary,
                          ),
                        );
                      },
                    )
                  : Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        review.venueName,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: context.colors.textPrimary,
                        ),
                      ),
                    ),
            ),
            if (hasComment) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Iconsax.location,
                    size: 12,
                    color: context.colors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      review.venueName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
