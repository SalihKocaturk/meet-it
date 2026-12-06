import 'dart:ui' show ImageFilter;

import 'package:duo_kit/duo_kit.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax/iconsax.dart';
import 'package:meetit/core/constants/app_colors.dart';
import 'package:meetit/core/constants/emerald_palette.dart';
import 'package:meetit/core/providers/network_provider.dart';
import 'package:meetit/features/friends/friends_page.dart';
import 'package:meetit/features/home/home_page.dart';
import 'package:meetit/features/match/match_page.dart';
import 'package:meetit/features/profile/profile_page.dart';

final mainTabIndexProvider = StateProvider<int>((ref) => 0);

/// Tablet breakpoint: bu genişlikten itibaren NavigationRail kullanılır.
const _kTabletBreakpoint = 720.0;

class MainPage extends ConsumerWidget {
  const MainPage({super.key});

  // Sekme sırası: Ana Sayfa, Buluşma, Arkadaşlar, Profil
  static const _pages = <Widget>[
    HomePage(),
    MatchPage(),
    FriendsPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = ref.watch(mainTabIndexProvider);
    final netStatus = ref.watch(networkStatusProvider);
    final isWide = MediaQuery.sizeOf(context).width >= _kTabletBreakpoint;
    // iPhone Duo: kapakta (dikey/yatay) ve iç ekran yatayken sistem
    // navigasyonu ekranın kenarındaki dikey şeride, kameranın yanına alır.
    // Şerit yalnızca Duo'da algılanır (bir yanda inset, üstte yok); diğer
    // iPhone/iPad'lerde null kalır ve düzen aynen sürer.
    final geometry = FoldGeometry.of(context);
    final hasVerticalBar =
        geometry.strip != null ||
        geometry.verticalBarEdge != FoldVerticalBarEdge.unspecified;

    // Bağlantı yoksa sayfa içi tüm dokunmalar engellenir;
    // nav bar/rail kapsam dışında kalır (tab geçişi yine çalışır).
    final isOffline =
        netStatus == NetworkStatus.noConnection ||
        netStatus == NetworkStatus.noInternet;

    final pageContent = AbsorbPointer(
      absorbing: isOffline,
      child: IndexedStack(index: currentIndex, children: _pages),
    );

    if (hasVerticalBar) {
      // ── iPhone Duo düzeni: kameranın yanındaki şeritte dikey cam kapsül ──
      // FoldScaffold şeridi ve kamera/durum adası boşluklarını hesaplar;
      // gövde şeridin yanında kalır. (Nadir bir geçiş anında şerit henüz
      // gelmemişse kapsül altta, yatay çizilir.)
      return Scaffold(
        backgroundColor: context.colors.scaffold,
        body: FoldScaffold(
          body: pageContent,
          navigationBuilder: (context, placement) => _MainBottomNavBar(
            currentIndex: currentIndex,
            axis: placement.axis,
          ),
        ),
      );
    }

    if (isWide) {
      // ── Tablet düzeni: solda NavigationRail ─────────────────────────────
      return Scaffold(
        backgroundColor: context.colors.scaffold,
        body: Row(
          children: [
            _SideRail(currentIndex: currentIndex),
            Container(width: 1, color: context.colors.border),
            Expanded(child: pageContent),
          ],
        ),
      );
    }

    // ── Telefon düzeni: altta yüzen cam kapsül ──────────────────────────
    // extendBody: içerik barın arkasına kayar (bulanıklık için şart).
    return Scaffold(
      backgroundColor: context.colors.scaffold,
      extendBody: true,
      body: pageContent,
      bottomNavigationBar: _MainBottomNavBar(currentIndex: currentIndex),
    );
  }
}

// ── Tablet: solda dikey navigasyon rayı ─────────────────────────────────────

class _SideRail extends ConsumerWidget {
  final int currentIndex;
  const _SideRail({required this.currentIndex});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NavigationRail(
      selectedIndex: currentIndex,
      onDestinationSelected: (i) =>
          ref.read(mainTabIndexProvider.notifier).state = i,
      labelType: NavigationRailLabelType.all,
      backgroundColor: context.colors.card,
      minWidth: 72,
      selectedIconTheme: IconThemeData(color: context.colors.primary, size: 24),
      unselectedIconTheme: IconThemeData(color: context.colors.hint, size: 24),
      selectedLabelTextStyle: TextStyle(
        color: context.colors.primary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: context.colors.hint,
        fontSize: 11,
        fontWeight: FontWeight.w400,
      ),
      indicatorColor: context.colors.primary.withValues(alpha: 0.12),
      destinations: [
        NavigationRailDestination(
          icon: const Icon(Iconsax.home_2),
          selectedIcon: const Icon(Iconsax.home),
          label: Text('nav.home'.tr()),
        ),
        NavigationRailDestination(
          icon: const Icon(Iconsax.location),
          selectedIcon: const Icon(Iconsax.location),
          label: Text('nav.meetup'.tr()),
        ),
        NavigationRailDestination(
          icon: const Icon(Iconsax.people),
          selectedIcon: const Icon(Iconsax.people),
          label: Text('nav.friends'.tr()),
        ),
        NavigationRailDestination(
          icon: const Icon(Iconsax.user),
          selectedIcon: const Icon(Iconsax.user),
          label: Text('nav.profile'.tr()),
        ),
      ],
    );
  }
}

// ── Telefon: altta yüzen "liquid glass" kapsül ──────────────────────────────
//
// Kick tarzı: ekranın altından ve kenarlarından içeride duran, yazısız,
// buzlu cam bir kapsül. Scaffold.extendBody: true sayesinde sayfa içeriği
// barın ARKASINA kayar; BackdropFilter onu bulanıklaştırıp hafif doygunluk
// ekler (iOS "liquid glass" hissi). Sayfalar alt boşluğu
// MediaQuery.paddingOf(context).bottom ile bırakır — extendBody bu değeri
// barın toplam yüksekliğine eşitler.

const _kNavHeight = 64.0;
const _kNavRadius = 28.0;
const _kNavSideInset = 22.0;

/// Aktif sekme ikonunun arkasındaki yuvarlak (ana sayfadaki ikon
/// rozetleriyle aynı dil).
const _kChip = 46.0;

class _NavSpec {
  final IconData icon;
  final IconData activeIcon;
  final String labelKey;
  const _NavSpec(this.icon, this.activeIcon, this.labelKey);
}

const _navItems = <_NavSpec>[
  // Uygulamanın geri kalanıyla aynı ikon seti (Iconsax)
  _NavSpec(Iconsax.home_2, Iconsax.home, 'nav.home'),
  _NavSpec(Iconsax.location, Iconsax.location, 'nav.meetup'),
  _NavSpec(Iconsax.people, Iconsax.people, 'nav.friends'),
  _NavSpec(Iconsax.user, Iconsax.user, 'nav.profile'),
];

/// Dikey kapsülde (iPhone Duo şeridi) her sekmenin kapladığı yükseklik.
const _kNavCellVertical = 60.0;

/// Sekme geçişi günde onlarca kez yapılır: kısa ve güçlü ease-out.
/// "Hareketi azalt" açıksa anında geçer.
const _kNavEase = Cubic(0.23, 1, 0.32, 1);
Duration _navDuration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class _MainBottomNavBar extends ConsumerWidget {
  final int currentIndex;

  /// horizontal: altta yüzen kapsül (normal telefon).
  /// vertical: iPhone Duo'da kameranın yanındaki şeritte dikey kapsül.
  final Axis axis;

  const _MainBottomNavBar({
    required this.currentIndex,
    this.axis = Axis.horizontal,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isVertical = axis == Axis.vertical;
    final padding = MediaQuery.paddingOf(context);
    final safeBottom = padding.bottom;
    // Home indicator'ı olan cihazlarda kapsül biraz aşağı oturur; düz
    // altlı cihazlarda sabit bir boşluk kalır.
    final bottomGap = safeBottom > 0 ? safeBottom * 0.6 + 4 : 14.0;
    final radius = BorderRadius.circular(_kNavRadius);

    void select(int i) {
      if (i == currentIndex) return;
      HapticFeedback.selectionClick();
      ref.read(mainTabIndexProvider.notifier).state = i;
    }

    // Şeritte: FoldScaffold'un verdiği üst boşluk kamera + durum adasını,
    // alt boşluk home indicator'ı aşar. Kapsül şeridin altına oturur
    // (başparmağa yakın; Apple'ın sekme çubuğunu koyduğu yer).
    final EdgeInsets outerPadding = isVertical
        ? EdgeInsets.only(top: padding.top + 12, bottom: bottomGap)
        : EdgeInsets.fromLTRB(_kNavSideInset, 0, _kNavSideInset, bottomGap);

    return Padding(
      padding: outerPadding,
      child: _BottomAlignIf(
        enabled: isVertical,
        child: SizedBox(
          width: isVertical ? _kNavHeight : null,
          height: isVertical
              ? _kNavCellVertical * _navItems.length + 8
              : _kNavHeight,
          child: CustomPaint(
            // Gölge yalnızca kapsülün DIŞINA çizilir; içeri sızsa yarı saydam
            // cam çamurlu görünürdü.
            painter: _OuterShadowPainter(
              radius: _kNavRadius,
              color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.10),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                // Sadece bulanıklık — renk/doygunluk filtresi yok.
                filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                child: DecoratedBox(
                  // Düz, renksiz cam: degrade yok, renk tonu yok; yalnızca
                  // ikonlar okunabilsin diye çok hafif nötr bir katman.
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.04)
                        : Colors.white.withValues(alpha: 0.30),
                  ),
                  child: LayoutBuilder(
                    builder: (context, c) {
                      // Kapsülün uzun ekseni boyunca hücre boyu; damla o
                      // eksende kayar, diğer eksende ortalanır.
                      final length = isVertical ? c.maxHeight : c.maxWidth;
                      final cross = isVertical ? c.maxWidth : c.maxHeight;
                      final cell = length / _navItems.length;
                      final along = cell * currentIndex + (cell - _kChip) / 2;
                      final across = (cross - _kChip) / 2;
                      return Stack(
                        children: [
                          // Aktif sekmenin arkasında kayan cam damla
                          AnimatedPositioned(
                            duration: _navDuration(context, 240),
                            curve: _kNavEase,
                            left: isVertical ? across : along,
                            top: isVertical ? along : across,
                            width: _kChip,
                            height: _kChip,
                            child: IgnorePointer(
                              child: _ActiveBlob(isDark: isDark),
                            ),
                          ),
                          Flex(
                            direction: axis,
                            children: [
                              for (var i = 0; i < _navItems.length; i++)
                                _NavItem(
                                  spec: _navItems[i],
                                  isSelected: currentIndex == i,
                                  isDark: isDark,
                                  onTap: () => select(i),
                                ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dikey şeritte kapsülü şeridin altına yaslar; yatay (normal) düzende
/// hiçbir şey eklemez ki mevcut alt bar birebir aynı kalsın.
class _BottomAlignIf extends StatelessWidget {
  final bool enabled;
  final Widget child;
  const _BottomAlignIf({required this.enabled, required this.child});

  @override
  Widget build(BuildContext context) =>
      enabled ? Align(alignment: Alignment.bottomCenter, child: child) : child;
}

class _ActiveBlob extends StatelessWidget {
  final bool isDark;
  const _ActiveBlob({required this.isDark});

  @override
  Widget build(BuildContext context) {
    // Ana sayfadaki "Kişiliğini Yönet" kartlarının ikon rozetiyle aynı:
    // kenarsız, zümrüt tonlu daire.
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Emerald.base.withValues(alpha: isDark ? 0.20 : 0.16),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _NavSpec spec;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _NavItem({
    required this.spec,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final active = isDark ? Emerald.light : Emerald.deep;
    final idle = isDark
        ? Colors.white.withValues(alpha: 0.72)
        : Colors.black.withValues(alpha: 0.55);

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: spec.labelKey.tr(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Center(
            child: AnimatedScale(
              duration: _navDuration(context, 200),
              curve: _kNavEase,
              scale: isSelected ? 1.0 : 0.94,
              child: AnimatedSwitcher(
                duration: _navDuration(context, 160),
                child: Icon(
                  isSelected ? spec.activeIcon : spec.icon,
                  key: ValueKey(isSelected),
                  size: 24,
                  color: isSelected ? active : idle,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kapsülün yalnızca dışına yumuşak gölge çizer.
class _OuterShadowPainter extends CustomPainter {
  final double radius;
  final Color color;
  const _OuterShadowPainter({required this.radius, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect((Offset.zero & size).inflate(60)),
      Path()..addRRect(rrect),
    );
    canvas.save();
    canvas.clipPath(outside);
    canvas.drawRRect(
      rrect.shift(const Offset(0, 8)),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) =>
      old.color != color || old.radius != radius;
}
