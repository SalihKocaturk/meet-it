import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax/iconsax.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/friends_page.dart';
import 'package:meetit/features/history/meeting_history_detail_page.dart';
import 'package:meetit/features/history/meeting_history_page.dart';
import 'package:meetit/features/history/models/meeting_record.dart';
import 'package:meetit/features/main/main_page.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/reviews/models/venue_review_model.dart';
import 'package:meetit/features/reviews/venue_detail_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Model ───────────────────────────────────────────────────────────────────

class NotificationItem {
  final String id;
  final String type;
  final String fromName;
  final String fromUid;
  final bool read;
  final DateTime? createdAt;
  final Map<String, dynamic> extra;

  const NotificationItem({
    required this.id,
    required this.type,
    required this.fromName,
    required this.fromUid,
    required this.read,
    required this.createdAt,
    required this.extra,
  });

  factory NotificationItem.fromDoc(DocumentSnapshot doc) {
    final d = doc.data()! as Map<String, dynamic>;
    return NotificationItem(
      id: doc.id,
      type: d['type'] as String? ?? '',
      fromName: d['fromName'] as String? ?? '',
      fromUid: d['fromUid'] as String? ?? '',
      read: d['read'] as bool? ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      extra: Map<String, dynamic>.from(d['extra'] as Map? ?? {}),
    );
  }
}

// ── Providers ────────────────────────────────────────────────────────────────

/// Kullanıcının son 50 bildirimi (en yeni başta). Bildirimler sayfası ve
/// uygulama içi üstten açılan bildirim (InAppNotificationHost) kullanır.
final notificationsStreamProvider =
    StreamProvider.autoDispose<List<NotificationItem>>((ref) {
      final uid = ref.watch(authProvider).user?.uid;
      if (uid == null) return const Stream.empty();

      return FirebaseFirestore.instance
          .collection('notifications')
          .doc(uid)
          .collection('items')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots()
          .map((snap) => snap.docs.map(NotificationItem.fromDoc).toList());
    });

// ── Kalıcı "son görüntülenme" notifier'ı ────────────────────────────────────
//
// SharedPreferences'a yazılır; uygulama yeniden başlatılsa bile
// bir önceki oturumda görülen bildirimlerin sayacı sıfırlanmaz.

class _NotifLastOpenedNotifier extends Notifier<DateTime?> {
  static const _kKey = 'notif_last_opened_ms';

  @override
  DateTime? build() {
    _loadPersisted();
    return null;
  }

  Future<void> _loadPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_kKey);
    if (ms != null && state == null) {
      state = DateTime.fromMillisecondsSinceEpoch(ms);
    }
  }

  /// Sayfaya girildiğinde çağrılır. Hem provider'ı hem SharedPreferences'ı günceller.
  Future<void> markOpened() async {
    final now = DateTime.now();
    state = now;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kKey, now.millisecondsSinceEpoch);
  }
}

final notifLastOpenedProvider =
    NotifierProvider<_NotifLastOpenedNotifier, DateTime?>(
      _NotifLastOpenedNotifier.new,
    );

/// Okunmamış bildirim sayısı — menüde badge için.
final unreadNotifCountProvider = Provider.autoDispose<int>((ref) {
  final lastOpened = ref.watch(notifLastOpenedProvider);
  return ref
          .watch(notificationsStreamProvider)
          .whenData(
            (items) => items.where((n) {
              if (n.read) return false;
              if (lastOpened == null) return true;
              if (n.createdAt == null) return false;
              // Son açılış zamanından SONRA gelenleri say
              return n.createdAt!.isAfter(lastOpened);
            }).length,
          )
          .value ??
      0;
});

// ── Ortak yardımcılar (liste + uygulama içi bildirim) ───────────────────────

IconData notificationIcon(String type) {
  switch (type) {
    case 'review_liked':
      return Iconsax.heart5;
    case 'friend_request':
      return Iconsax.profile_add;
    case 'friend_accepted':
    case 'invite_joined':
      return Iconsax.profile_tick;
    case 'meetup_invite':
    case 'venue_found':
      return Iconsax.location;
    default:
      return Iconsax.notification;
  }
}

Color notificationColor(BuildContext context, String type) {
  switch (type) {
    case 'review_liked':
      return const Color(0xFFE53935);
    case 'friend_request':
    case 'friend_accepted':
    case 'invite_joined':
      return context.colors.primary;
    case 'meetup_invite':
    case 'venue_found':
      return const Color(0xFF43A047);
    default:
      return context.colors.textSecondary;
  }
}

/// Uygulama içi bildirimin kalın başlığı (örn. "Buluşma daveti 📍").
String notificationTitle(String type) {
  switch (type) {
    case 'review_liked':
    case 'friend_request':
    case 'friend_accepted':
    case 'meetup_invite':
    case 'venue_found':
    case 'invite_joined':
      return 'notifications.titles.$type'.tr();
    default:
      return 'MeetIt';
  }
}

String notificationText(NotificationItem item) {
  switch (item.type) {
    case 'review_liked':
      final venue = item.extra['venueName'] as String? ?? '';
      return 'notifications.review_liked'.tr(
        namedArgs: {'name': item.fromName, 'venue': venue},
      );
    case 'friend_request':
      return 'notifications.friend_request'.tr(
        namedArgs: {'name': item.fromName},
      );
    case 'friend_accepted':
      return 'notifications.friend_accepted'.tr(
        namedArgs: {'name': item.fromName},
      );
    case 'meetup_invite':
      return 'notifications.meetup_invite'.tr(
        namedArgs: {'name': item.fromName},
      );
    case 'venue_found':
      return 'notifications.venue_found'.tr(namedArgs: {'name': item.fromName});
    case 'invite_joined':
      final compat = item.extra['compat'];
      return compat is num
          ? 'notifications.invite_joined_compat'.tr(
              namedArgs: {'name': item.fromName, 'value': '${compat.round()}'},
            )
          : 'notifications.invite_joined'.tr(
              namedArgs: {'name': item.fromName},
            );
    default:
      return item.fromName;
  }
}

/// Bildirimin ilgili ekranını açar. [nav] kök navigator olmalı.
Future<void> openNotificationTarget(
  NavigatorState nav,
  WidgetRef ref,
  NotificationItem item,
) async {
  switch (item.type) {
    case 'friend_request':
      nav.popUntil((route) => route.isFirst);
      ref.read(mainTabIndexProvider.notifier).state = 2;
      ref.read(friendsTabIndexProvider.notifier).state = 1;
      break;

    case 'friend_accepted':
      nav.popUntil((route) => route.isFirst);
      ref.read(mainTabIndexProvider.notifier).state = 2;
      ref.read(friendsTabIndexProvider.notifier).state = 2; // Bağlantılarım
      break;

    case 'invite_joined':
      // Davetle katılan arkadaşla hemen ortak mekan aramaya geç.
      nav.popUntil((route) => route.isFirst);
      if (item.fromUid.isNotEmpty) {
        ref.read(selectedFriendUidProvider.notifier).state = item.fromUid;
      }
      ref.read(showVenuesProvider.notifier).state = false;
      ref.read(mainTabIndexProvider.notifier).state = 1;
      break;

    case 'meetup_invite':
    case 'venue_found':
      // Davet, hangi buluşma kaydına ait olduğunu taşıyorsa doğrudan o
      // buluşmanın mekanlarını aç; yoksa (eski bildirimler) geçmiş listesi.
      final meetingId = item.extra['meetingId'] as String? ?? '';
      if (meetingId.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('meetingHistory')
              .doc(meetingId)
              .get();
          if (doc.exists) {
            nav.push(
              MaterialPageRoute(
                builder: (_) => MeetingHistoryDetailPage(
                  record: MeetingRecord.fromDoc(doc),
                  myUid: ref.read(authProvider).user?.uid,
                ),
              ),
            );
            return;
          }
        } catch (_) {}
      }
      nav.push(MaterialPageRoute(builder: (_) => const MeetingHistoryPage()));
      break;

    case 'review_liked':
      final reviewId = item.extra['reviewId'] as String? ?? '';
      if (reviewId.isEmpty) return;
      final doc = await FirebaseFirestore.instance
          .collection('venue_reviews')
          .doc(reviewId)
          .get();
      if (!doc.exists) return;
      final review = VenueReviewModel.fromMap(reviewId, doc.data()!);
      nav.push(
        MaterialPageRoute(
          builder: (_) => VenueDetailPage(
            placeId: review.placeId,
            venueName: review.venueName,
            venueAddress: review.venueAddress,
            venuePhotoUrl: review.venuePhotoUrl,
          ),
        ),
      );
      break;
  }
}

/// Bildirimi Firestore'da okundu işaretler (sessizce).
Future<void> markNotificationRead(WidgetRef ref, NotificationItem item) async {
  final uid = ref.read(authProvider).user?.uid;
  if (uid == null) return;
  try {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .doc(item.id)
        .update({'read': true});
  } catch (_) {}
}

// ── Page ─────────────────────────────────────────────────────────────────────

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Badge + görünümü anlık temizle, SharedPreferences'a persist et
      ref.read(notifLastOpenedProvider.notifier).markOpened();
      // Firestore'u da arka planda güncelle
      _markAllRead();
    });
  }

  Future<void> _markAllRead() async {
    final uid = ref.read(authProvider).user?.uid;
    if (uid == null) return;

    final snap = await FirebaseFirestore.instance
        .collection('notifications')
        .doc(uid)
        .collection('items')
        .where('read', isEqualTo: false)
        .get();

    final batch = FirebaseFirestore.instance.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    if (snap.docs.isNotEmpty) await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    final stream = ref.watch(notificationsStreamProvider);

    return Scaffold(
      backgroundColor: context.colors.scaffold,
      appBar: AppBar(
        backgroundColor: context.colors.scaffold,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Iconsax.arrow_left_2,
            size: 18,
            color: context.colors.textPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'notifications.title'.tr(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: context.colors.textPrimary,
          ),
        ),
      ),
      body: stream.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Text(
            'common.error'.tr(),
            style: TextStyle(color: context.colors.textSecondary),
          ),
        ),
        data: (items) {
          if (items.isEmpty) return _EmptyState();
          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _NotifCard(item: items[i]),
          );
        },
      ),
    );
  }
}

// ── Bos durum ────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Iconsax.notification,
            size: 64,
            color: context.colors.hint.withValues(alpha: 0.35),
          ),
          const SizedBox(height: 16),
          Text(
            'notifications.empty'.tr(),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.colors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'notifications.empty_desc'.tr(),
            style: TextStyle(
              fontSize: 13,
              color: context.colors.textSecondary,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

// ── Bildirim karti ───────────────────────────────────────────────────────────

class _NotifCard extends ConsumerWidget {
  final NotificationItem item;
  const _NotifCard({required this.item});

  Future<void> _handleTap(BuildContext context, WidgetRef ref) async {
    final nav = Navigator.of(context);
    nav.pop();
    await openNotificationTarget(nav, ref, item);
  }

  String _timeAgo(BuildContext context) {
    if (item.createdAt == null) return '';
    final diff = DateTime.now().difference(item.createdAt!);
    if (diff.inMinutes < 1) return 'notifications.just_now'.tr();
    if (diff.inMinutes < 60) {
      return 'notifications.minutes_ago'.tr(
        namedArgs: {'n': '${diff.inMinutes}'},
      );
    }
    if (diff.inHours < 24) {
      return 'notifications.hours_ago'.tr(namedArgs: {'n': '${diff.inHours}'});
    }
    return DateFormat(
      'd MMM',
      context.locale.languageCode,
    ).format(item.createdAt!);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastOpened = ref.watch(notifLastOpenedProvider);
    // Okunmadı görünümü: Firestore'a değil, son açılış zamanına göre
    final unread =
        !item.read &&
        (lastOpened == null ||
            item.createdAt == null ||
            item.createdAt!.isAfter(lastOpened));
    return GestureDetector(
      onTap: () => _handleTap(context, ref),
      child: Container(
        decoration: BoxDecoration(
          color: unread
              ? context.colors.primary.withValues(alpha: 0.06)
              : context.colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: unread
                ? context.colors.primary.withValues(alpha: 0.2)
                : context.colors.border,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: notificationColor(
                  context,
                  item.type,
                ).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                notificationIcon(item.type),
                size: 18,
                color: notificationColor(context, item.type),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notificationText(item),
                    style: TextStyle(
                      fontSize: 13,
                      color: context.colors.textPrimary,
                      fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                      height: 1.4,
                    ),
                  ),
                  if (item.createdAt != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _timeAgo(context),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.colors.hint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (unread) ...[
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  color: context.colors.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
