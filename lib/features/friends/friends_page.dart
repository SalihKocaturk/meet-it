import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meetit/features/auth/widgets/guest_upgrade.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/constants/emerald_palette.dart';
import 'package:meetit/core/widgets/circular_avatar.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/friends/friend_code_page.dart';
import 'package:meetit/features/friends/friend_profile_page.dart';
import 'package:meetit/features/friends/models/user_friend_model.dart';
import 'package:meetit/features/friends/providers/friends_provider.dart';
import 'package:meetit/features/friends/widgets/block_dialogs.dart';
import 'package:meetit/features/main/main_page.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/personality/models/personality_model.dart';
import 'package:meetit/core/widgets/app_alert.dart';
import 'package:meetit/core/widgets/network_status_banner.dart';
import 'package:meetit/features/share_links/poll_composer_page.dart';
import 'package:meetit/features/share_links/poll_management_page.dart';
import 'package:meetit/features/share_links/providers/polls_provider.dart';

// Arkadaşlar sekmesindeki arama metni için provider
final friendsSearchProvider = StateProvider.autoDispose<String>((ref) => '');

// Tab controller için index provider (Öneri / İstekler / Arkadaşlarım)
final friendsTabIndexProvider = StateProvider.autoDispose<int>((ref) => 0);

class FriendsPage extends ConsumerWidget {
  const FriendsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabIndex = ref.watch(friendsTabIndexProvider);
    final invitationsCount = ref.watch(invitationsCountProvider);
    final sentCount = ref.watch(sentRequestsProvider).length;
    final connectionsCount = ref.watch(connectionsCountProvider);
    final requestsBadge = invitationsCount + sentCount;

    // Misafir: arkadaşlık hesap gerektirir.
    if (ref.watch(authProvider).isGuest) {
      return Scaffold(
        backgroundColor: context.colors.scaffold,
        body: SafeArea(
          child: GuestLockedPanel(
            icon: Iconsax.people,
            title: 'guest.friends_title'.tr(),
            description: 'guest.friends_desc'.tr(),
          ),
        ),
      );
    }

    // Alt kısım cam navigasyon barının arkasına kayar; listeler kendi alt
    // boşluklarını bırakır (bkz. _listPadding).
    return Scaffold(
      backgroundColor: context.colors.scaffold,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const NetworkStatusBanner(),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'friends.title'.tr(),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const FriendCodePage(),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Iconsax.profile_add,
                                size: 12,
                                color: context.accentStrong,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'friends.invite_friends'.tr(),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.accentStrong,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Arkadaş kodu butonu (oylamalar artık sekmede)
                  GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const FriendCodePage()),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: context.colors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Iconsax.hashtag,
                            size: 14,
                            color: context.colors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'friends.my_code'.tr(),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: context.colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Arama çubuğu — dokunulunca FriendCodePage'e git
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FriendCodePage()),
                ),
                child: AbsorbPointer(
                  child: _SearchBar(
                    onChanged: (v) =>
                        ref.read(friendsSearchProvider.notifier).state = v,
                  ),
                ),
              ),
            ),

            // Tabs: Öneri / İstekler / Arkadaşlarım — tek kapsül
            // içinde segmented control; kart rengindeki zemin, seçili olmayan
            // sekmelerin de tıklanabilir olduğunu belli eder.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: context.colors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.border),
                ),
                child: Row(
                  children: [
                    _TabButton(
                      label: 'friends.tab_suggestions'.tr(),
                      isSelected: tabIndex == 0,
                      onTap: () =>
                          ref.read(friendsTabIndexProvider.notifier).state = 0,
                    ),
                    _TabButton(
                      label: requestsBadge > 0
                          ? 'friends.tab_requests_badge'.tr(
                              namedArgs: {'count': '$requestsBadge'},
                            )
                          : 'friends.tab_requests'.tr(),
                      isSelected: tabIndex == 1,
                      onTap: () =>
                          ref.read(friendsTabIndexProvider.notifier).state = 1,
                      hasBadge: invitationsCount > 0,
                    ),
                    _TabButton(
                      label: 'friends.tab_my_friends'.tr(
                        namedArgs: {'count': '$connectionsCount'},
                      ),
                      isSelected: tabIndex == 2,
                      onTap: () =>
                          ref.read(friendsTabIndexProvider.notifier).state = 2,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // İçerik
            Expanded(
              child: RefreshIndicator(
                color: context.colors.primary,
                backgroundColor: context.colors.card,
                onRefresh: () async {
                  final uid = ref.read(currentUserProvider)?.uid ?? '';
                  ref.invalidate(myPollsProvider);
                  await Future.wait([
                    if (uid.isNotEmpty)
                      ref.read(friendsProvider.notifier).loadAll(uid),
                    Future.delayed(const Duration(milliseconds: 700)),
                  ]);
                },
                child: switch (tabIndex) {
                  0 => const _SuggestionsTab(),
                  1 => const _RequestsTab(),
                  _ => _ConnectionsTab(connectionsCount: connectionsCount),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Arama Çubuğu ──────────────────────────────────────────────────────────────
class _SearchBar extends ConsumerWidget {
  final ValueChanged<String> onChanged;

  const _SearchBar({required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextField(
      onChanged: (v) {
        onChanged(v);
        ref.read(friendsProvider.notifier).updateSearchQuery(v);
      },
      decoration: InputDecoration(
        hintText: 'friends.search_hint'.tr(),
        hintStyle: TextStyle(color: context.colors.hint, fontSize: 14),
        prefixIcon: Icon(Iconsax.search_normal_1, color: context.colors.hint),
        filled: true,
        fillColor: context.colors.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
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
          borderSide: BorderSide(color: context.colors.primary, width: 1.5),
        ),
      ),
    );
  }
}

// ── Tab Butonu ────────────────────────────────────────────────────────────────
class _TabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final bool hasBadge;

  const _TabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.hasBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isSelected ? Emerald.base : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Dar ekranda "Arkadaşlarım (4)" kesilmesin: sığmazsa metin
              // biraz küçülür, asla taşmaz.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white
                        : context.colors.textPrimary.withValues(alpha: 0.75),
                  ),
                ),
              ),
              if (hasBadge && !isSelected)
                Positioned(
                  top: -4,
                  right: -8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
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

// ── Öneriler Sekmesi ──────────────────────────────────────────────────────────
class _SuggestionsTab extends ConsumerWidget {
  const _SuggestionsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestions = ref.watch(filteredSuggestionsProvider);
    final isLoading = ref.watch(friendsLoadingProvider);

    if (isLoading) {
      return Center(
        child: CircularProgressIndicator(color: context.colors.primary),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: _listPadding(context),
      children: [
        _SectionHeader(
          title: 'friends.suggestions_section'.tr(
            namedArgs: {'count': '${suggestions.length}'},
          ),
        ),
        ...suggestions.map((f) => _SuggestionTile(friend: f)),
        if (suggestions.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
            child: Center(
              child: ref.watch(friendsProvider).searchQuery.trim().length >= 2
                  ? Text(
                      'common.no_result'.tr(),
                      style: TextStyle(color: context.colors.textSecondary),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'friends.no_suggestions'.tr(),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'friends.no_suggestions_desc'.tr(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        const SizedBox(height: 12),
        const _PollsSection(),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ── İstekler Sekmesi ─────────────────────────────────────────────────────────
class _RequestsTab extends ConsumerWidget {
  const _RequestsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incoming = ref.watch(pendingInvitationsProvider);
    final sent = ref.watch(sentRequestsProvider);

    if (incoming.isEmpty && sent.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Iconsax.people, size: 56, color: context.colors.hint),
            SizedBox(height: 12),
            Text(
              'friends.no_requests'.tr(),
              style: TextStyle(
                color: context.colors.textSecondary,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: _listPadding(context),
      children: [
        // Gelen istekler
        if (incoming.isNotEmpty) ...[
          _SectionHeader(
            title: 'friends.incoming_section'.tr(
              namedArgs: {'count': '${incoming.length}'},
            ),
          ),
          ...incoming.map((f) => _InvitationTile(friend: f)),
          const SizedBox(height: 16),
        ],
        // Gönderilen istekler
        if (sent.isNotEmpty) ...[
          _SectionHeader(
            title: 'friends.sent_section'.tr(
              namedArgs: {'count': '${sent.length}'},
            ),
          ),
          ...sent.map((f) => _SentRequestTile(friend: f)),
          const SizedBox(height: 16),
        ],
        const SizedBox(height: 20),
      ],
    );
  }
}

// ── Bağlantılar Sekmesi ───────────────────────────────────────────────────────
class _ConnectionsTab extends ConsumerWidget {
  final int connectionsCount;

  const _ConnectionsTab({required this.connectionsCount});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connections = ref.watch(connectionsProvider);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: _listPadding(context),
      children: [
        _SectionHeader(
          title: 'friends.my_friends_section'.tr(
            namedArgs: {'count': '$connectionsCount'},
          ),
        ),
        ...connections.map((f) => _ConnectionTile(friend: f)),
        if (connections.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'friends.no_friends_desc'.tr(),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.colors.textSecondary),
              ),
            ),
          ),
        const SizedBox(height: 12),
        const _PollsSection(),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ── Grup Oylamaları ──────────────────────────────────────────────────────────
//
// Öneri ve Arkadaşlarım listelerinin altında: başlık + "Tümünü gör",
// oylamaların özet kartı ve sıfırdan oylama açma butonu. Ayrıntılı liste
// (filtreler, canlı sonuçlar) PollManagementPage'de.
class _PollsSection extends ConsumerWidget {
  const _PollsSection();

  void _openAll(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const PollManagementPage()));

  void _openComposer(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const PollComposerPage()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final polls = ref.watch(myPollsProvider).valueOrNull ?? const [];
    final total = polls.length;
    final live = polls.where((p) => p.isActive).length;

    final title = total == 0
        ? 'poll.summary_empty_title'.tr()
        : 'poll.summary_count'.tr(namedArgs: {'count': '$total'});
    final subtitle = total == 0
        ? 'poll.summary_empty_desc'.tr()
        : live > 0
        ? 'poll.summary_live'.tr(namedArgs: {'count': '$live'})
        : 'poll.summary_all_closed'.tr();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'poll.manage_title'.tr(),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
              if (total > 0)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openAll(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'poll.see_all'.tr(),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.accentStrong,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Iconsax.arrow_right_3,
                        size: 14,
                        color: context.accentStrong,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        // Özet kart
        Material(
          color: context.colors.card,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () =>
                total == 0 ? _openComposer(context) : _openAll(context),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.colors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Emerald.base.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Iconsax.chart_21,
                      size: 20,
                      color: context.accentStrong,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Iconsax.arrow_right_3,
                    size: 18,
                    color: context.colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // Sıfırdan oylama aç — mekan aramasına gerek yok.
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openComposer(context),
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: context.colors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.colors.border),
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Iconsax.add,
                    size: 18,
                    color: context.colors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'poll.create_new'.tr(),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Section Header ────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: context.colors.textPrimary,
        ),
      ),
    );
  }
}

// ── Öneri Tile ────────────────────────────────────────────────────────────────
class _SuggestionTile extends ConsumerWidget {
  final UserFriendModel friend;

  const _SuggestionTile({required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircularAvatar(
            name: friend.name,
            photoUrl: friend.photoUrl,
            radius: 24,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
                Builder(
                  builder: (context) {
                    // Her satırda aynı biçim: "Kişilik tipi · N ortak arkadaş"
                    // (olanlar). Eskiden bazılarında ortak arkadaş, bazılarında
                    // @kullaniciadi yazıyordu — dikey taramada dağınık duruyordu.
                    final mutual =
                        ref.watch(friendsProvider).mutualCounts[friend.uid] ??
                        0;
                    final parts = [
                      if (mutual > 0)
                        'friends.mutual_count'.tr(
                          namedArgs: {'count': '$mutual'},
                        ),
                      if (friend.personalityProfile != null)
                        friend.personalityProfile!.dominantType.displayName,
                    ];
                    return Text(
                      parts.isEmpty
                          ? 'friends.suggestion_new'.tr()
                          : parts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.textSecondary,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          // Sade, nötr "Ekle": listede alt alta tekrarlandığı için vurgu
          // rengini taşımaz; zümrüt ekranın asıl seçimine kalır.
          Material(
            color: context.colors.textPrimary.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => ref
                  .read(friendsProvider.notifier)
                  .sendFriendRequest(friend.uid),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  'friends.add_short'.tr(),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          // Kapat: 40×40 dokunma alanı (ikon küçük kalsa da kolay basılır).
          SizedBox.square(
            dimension: 40,
            child: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'friends.dismiss_suggestion'.tr(),
              onPressed: () => ref
                  .read(friendsProvider.notifier)
                  .dismissSuggestion(friend.uid),
              icon: Icon(
                Iconsax.close_circle,
                size: 20,
                color: context.colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Davet Tile ────────────────────────────────────────────────────────────────
class _InvitationTile extends ConsumerWidget {
  final UserFriendModel friend;

  const _InvitationTile({required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daysAgo = DateTime.now().difference(friend.addedAt).inDays;
    final timeText = daysAgo == 0
        ? 'friends.today'.tr()
        : '$daysAgo ${'time.days_ago'.tr()}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircularAvatar(
            name: friend.name,
            photoUrl: friend.photoUrl,
            radius: 24,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
                Text(
                  timeText,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'safety.block'.tr(),
            icon: Icon(
              Iconsax.slash,
              size: 20,
              color: context.colors.textSecondary,
            ),
            onPressed: () => _confirmBlock(context, ref),
          ),
          IconButton(
            icon: Icon(
              Iconsax.close_circle,
              size: 22,
              color: context.colors.textSecondary,
            ),
            onPressed: () =>
                ref.read(friendsProvider.notifier).rejectInvitation(friend.uid),
          ),
          IconButton(
            icon: Icon(
              Iconsax.tick_circle,
              size: 22,
              color: context.colors.primary,
            ),
            onPressed: () =>
                ref.read(friendsProvider.notifier).acceptInvitation(friend.uid),
          ),
        ],
      ),
    );
  }
}

extension on _InvitationTile {
  void _confirmBlock(BuildContext context, WidgetRef ref) {
    showBlockUserDialog(context, ref, uid: friend.uid, name: friend.name);
  }
}

// ── Gönderilen İstek Tile ─────────────────────────────────────────────────────
class _SentRequestTile extends ConsumerWidget {
  final UserFriendModel friend;

  const _SentRequestTile({required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          CircularAvatar(
            name: friend.name,
            photoUrl: friend.photoUrl,
            radius: 24,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  friend.name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.colors.textPrimary,
                  ),
                ),
                if (friend.personalityProfile != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        friend.personalityProfile!.dominantType.iconsaxIcon,
                        size: 12,
                        color: context.colors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        friend.personalityProfile!.dominantType.displayName,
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
          // Bekliyor etiketi
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: context.colors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: context.colors.primary.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Iconsax.clock_1, size: 12, color: context.colors.primary),
                SizedBox(width: 4),
                Text(
                  'friends.pending'.tr(),
                  style: TextStyle(
                    fontSize: 11,
                    color: context.colors.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // İptal butonu
          GestureDetector(
            onTap: () {
              showAppAlert(
                context: context,
                type: AppAlertType.confirm,
                title: 'friends.cancel_request'.tr(),
                text: 'friends.cancel_request_confirm'.tr(
                  namedArgs: {'name': friend.name},
                ),
                confirmBtnText: 'friends.cancel_btn'.tr(),
                cancelBtnText: 'common.cancel'.tr(),
                confirmBtnColor: Colors.red,
                onConfirmBtnTap: () {
                  Navigator.pop(context);
                  ref
                      .read(friendsProvider.notifier)
                      .cancelSentRequest(friend.uid);
                },
              );
            },
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Iconsax.close_circle,
                size: 16,
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Bağlantı Tile ─────────────────────────────────────────────────────────────
class _ConnectionTile extends ConsumerWidget {
  final UserFriendModel friend;

  const _ConnectionTile({required this.friend});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          // Avatar + isim: dokununca arkadaşın profil sayfasına geç.
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FriendProfilePage(friend: friend),
                ),
              ),
              child: Row(
                children: [
                  CircularAvatar(
                    name: friend.name,
                    photoUrl: friend.photoUrl,
                    radius: 24,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          friend.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.colors.textPrimary,
                          ),
                        ),
                        if (friend.personalityProfile != null)
                          Row(
                            children: [
                              Icon(
                                friend
                                    .personalityProfile!
                                    .dominantType
                                    .iconsaxIcon,
                                size: 12,
                                color: context.colors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                friend
                                    .personalityProfile!
                                    .dominantType
                                    .displayName,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Buluşma yeri bul butonu — match sayfasına yönlendir
          GestureDetector(
            onTap: () {
              // Arkadaşı match provider'da seç
              ref.read(selectedFriendUidProvider.notifier).state = friend.uid;
              // Buluşma sekmesine geç (yeni sıralamada index 1)
              ref.read(mainTabIndexProvider.notifier).state = 1;
              // Buluş sayısını artır — ana sayfadaki "Arkadaşların" listesi
              // bu sayıma göre en çok buluşulan kişiye öncelik verir.
              ref.read(friendsProvider.notifier).incrementMeetCount(friend.uid);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.colors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.colors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'friends.meet'.tr(),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Arkadaşlıktan çıkar butonu — onay alıp removeFriend çağırır
          GestureDetector(
            onTap: () {
              showAppAlert(
                context: context,
                type: AppAlertType.confirm,
                title: 'friends.unfriend_title'.tr(),
                text: 'friends.unfriend_confirm'.tr(
                  namedArgs: {'name': friend.name},
                ),
                confirmBtnText: 'friends.unfriend'.tr(),
                cancelBtnText: 'common.cancel'.tr(),
                confirmBtnColor: Colors.red,
                onConfirmBtnTap: () {
                  Navigator.pop(context);
                  ref.read(friendsProvider.notifier).removeFriend(friend.uid);
                },
              );
            },
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Iconsax.profile_remove,
                size: 16,
                color: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste kenar boşluğu — altta yüzen cam navigasyon barı kadar ek boşluk.
EdgeInsets _listPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.paddingOf(context).bottom + 16);
