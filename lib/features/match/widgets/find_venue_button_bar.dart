import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iconsax/iconsax.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meetit/core/services/analytics_service.dart';
import 'package:meetit/core/constants/emerald_palette.dart';
import 'package:meetit/core/utils/important_action_guard.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/match/providers/match_provider.dart';
import 'package:meetit/features/match/providers/venue_search_provider.dart';
import 'package:meetit/features/match/pages/venue_search_loading_page.dart';
import 'package:meetit/features/match/widgets/location_field.dart';
import 'package:meetit/features/personality/models/personality_model.dart';
import 'package:meetit/features/personality/quiz_nudge.dart';

// ── "Mekan Bul" Sabit (Asılı) Alt Bar ────────────────────────────────────────
//
// Kullanıcı talebi: buton liste içinde EN ALTTA bir sliver olduğu için tüm
// filtreler eklenince ekranın çok aşağısına gidiyordu, kullanıcı görmek
// için tamamen sona kadar kaydırmak zorunda kalıyordu. Artık MatchPage'in
// build()'inde bir Stack ile ekranın en altına SABİTLENDİ (diğer
// filtreler bunun ÜZERİNDEN/ALTINDAN kayar) — eski mantık (guard'lar,
// arama çağrısı, navigasyon, hata mesajı) burada AYNEN korunuyor, sadece
// bir SliverToBoxAdapter içinden bağımsız bir widget'a taşındı. Mesafe
// filtresi (maxVenueDistanceKm) artık searchVenues() çağrısına da
// iletiliyor (bkz. venue_search_notifier.dart).
//
// Kullanıcı talebi (#160): buton arkasındaki arka plan/gölge panel VE
// butonun altındaki "solo_hint" metni tamamen kaldırıldı — artık SADECE
// buton kendisi ekranda yüzüyor, altında hiçbir panel/yazı yok.
/// 🎬 Yükleniyor border'ı: buton etrafındaki yuvarlatılmış dikdörtgenin
/// kenarını bir `Path` olarak alıp, sadece `progress` (0..1) kadarlık bir
/// kısmını çizer. Dışta hafif bulanık (glow) bir kopya + üstte net bir
/// çizgi ile "parlayan" bir görünüm elde edilir. Gerçek bir ilerleme
/// yüzdesi bilinmediğinden (ağ gecikmesi değişken), `progress` sürekli
/// 0→1 arası döngüye giren bir animasyondan besleniyor — kullanıcı arama
/// sürerken "hâlâ çalışıyor" hissini görsel olarak takip edebiliyor.
class _LoadingBorderPainter extends CustomPainter {
  final double progress;
  final double radius;
  final Color color;

  _LoadingBorderPainter({
    required this.progress,
    required this.radius,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(1.5, 1.5, size.width - 3, size.height - 3),
      // Kapsül butonda yarıçap yüksekliğin yarısını geçmesin.
      Radius.circular(
        radius > size.height / 2 ? size.height / 2 : radius,
      ),
    );
    final fullPath = Path()..addRRect(rrect);
    final metrics = fullPath.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final total = metric.length;

    // 📍 SİLME YÖNÜ DÜZELTMESİ (2026-06-28): Kullanıcı talebi — eskiden
    // (reverse:true ile) segment HER ZAMAN sabit `0` noktasından başlayıp
    // (`extractPath(0, visibleLength)`) sadece UCU büyüyüp küçülüyordu;
    // yani "boşalma" sırasında uç geri çekiliyordu — kullanıcı bunu
    // "alttan silinme" olarak tarif etti ve bunun TERSİNİ istedi: boşalma
    // sırasında BAŞLANGIÇ noktası (kuyruk) İLERİ doğru hareket etsin, uç
    // (baş) ise YERİNDE sabit kalsın — çizgi sanki "devam ediyormuş gibi
    // görünüp arkadan silinsin" ("üstten silinme"). Bunu `progress`
    // (0→1, controller artık DÜZ döngü — `..repeat()`, reverse YOK) tek bir
    // periyodu iki faza bölerek elde ediyoruz:
    //   • Faz 1 (0.0-0.5, "dolma"): kuyruk sabit 0'da, baş 0→total büyür.
    //   • Faz 2 (0.5-1.0, "boşalma"): baş sabit total'de, kuyruk 0→total
    //     ilerleyerek başa yetişir — görünen kısım hep İLERİ doğru "kayar",
    //     asla geriye doğru küçülmez.
    double startLength;
    double endLength;
    if (progress < 0.5) {
      final p = progress / 0.5;
      startLength = 0;
      endLength = total * p;
    } else {
      final p = (progress - 0.5) / 0.5;
      startLength = total * p;
      endLength = total;
    }
    if (endLength - startLength <= 0) return;
    final segment = metric.extractPath(startLength, endLength);

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(segment, glowPaint);

    final corePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(segment, corePaint);
  }

  @override
  bool shouldRepaint(covariant _LoadingBorderPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

class FindVenueButtonBar extends ConsumerStatefulWidget {
  const FindVenueButtonBar({super.key});

  @override
  ConsumerState<FindVenueButtonBar> createState() => _FindVenueButtonBarState();
}

class _FindVenueButtonBarState extends ConsumerState<FindVenueButtonBar>
    with SingleTickerProviderStateMixin {
  // Animasyon kontrolcüsü SADECE bu widget'ın görsel (UI-local) loading
  // efekti için — arama/iş mantığı state'i hâlâ tamamen Riverpod
  // (venueSearchProvider) üzerinden yönetiliyor, burada değişen bir şey
  // yok. AnimationController'ın bir TickerProvider'a (vsync) bağlı olması
  // gerektiğinden bu tek istisna StatefulWidget olarak kalıyor.
  late final AnimationController _borderController;

  @override
  void initState() {
    super.initState();
    _borderController = AnimationController(
      vsync: this,
      // Bir periyot = dolma + boşalma (her biri yaklaşık yarı süre) —
      // bkz. _LoadingBorderPainter.paint() içindeki faz mantığı. Kullanıcı
      // talebi (2026-06-28): efekt çok hızlı hissettiriliyordu — `duration`
      // büyütüldükçe animasyon DAHA YAVAŞ oynar (1600ms → 7000ms), çünkü
      // bu süre periyodun TAMAMINI (dolma+boşalma) kapsıyor; her faz bu
      // sürenin yarısını kullanıyor.
      duration: const Duration(milliseconds: 7000),
      // 📍 SİLME YÖNÜ DÜZELTMESİ (2026-06-28): Kullanıcı talebi — `reverse:
      // true` border'ı YUMUŞAK dolup-boşaltıyordu ama boşalma sırasında uç
      // GERİ çekiliyordu ("alttan silinme"). Artık bu animasyon DÜZ bir
      // döngü (`..repeat()`, reverse YOK) — dolma/boşalma fazlarının
      // YÖNÜNÜ artık `_LoadingBorderPainter` kendi içinde `progress`
      // değerine göre hesaplıyor (0.0-0.5 dolma, 0.5-1.0 boşalma), böylece
      // boşalma sırasında kuyruk İLERİ kayıyor, uç sabit kalıyor
      // ("üstten silinme").
    );
    // 📍 RESET DÜZELTMESİ (2026-06-29): Kullanıcı talebi — önceden
    // `..repeat()` burada (initState'te) SÜREKLİ çalışıyordu; widget hiç
    // kaybolmasa bile arka planda dönmeye devam ediyordu. Bu yüzden bir
    // arama bitip yeni arama başladığında animasyon HER ZAMAN bir önceki
    // aramanın bittiği `progress` değerinden devam ediyordu, asla 0'dan
    // başlamıyordu. Artık controller'ı BURADA başlatmıyoruz — sadece
    // build()'teki `ref.listen` (aşağıda) her arama başladığında
    // `reset()+repeat()`, her arama bittiğinde `stop()+reset()` çağırıyor.
  }

  @override
  void dispose() {
    _borderController.dispose();
    super.dispose();
  }

  // NOT: ConsumerState'te build SADECE (BuildContext context) alır — eski
  // ConsumerWidget'taki gibi 'WidgetRef ref' ikinci parametre OLARAK
  // gelmiyor. 'ref', ConsumerState'in miras alınan bir ÜYESİ (property) —
  // doğrudan 'ref.watch(...)' / 'ref.read(...)' şeklinde erişiliyor.
  @override
  Widget build(BuildContext context) {
    final selectedFriend = ref.watch(selectedFriendProvider);
    final isSearchLoading = ref.watch(
      venueSearchProvider.select((s) => s.isLoading),
    );

    // 📍 RESET DÜZELTMESİ (2026-06-29): `isSearchLoading` false→true
    // (yeni arama başladı) olduğunda border animasyonu SIFIRDAN başlasın
    // (`reset()` + `repeat()`); true→false (mekan(lar) bulundu/arama
    // bitti) olduğunda da DURUP sıfırlansın (`stop()` + `reset()`) — bir
    // sonraki arama asla önceki aramanın bıraktığı `progress` değerinden
    // devam etmesin.
    ref.listen(venueSearchProvider.select((s) => s.isLoading), (
      previous,
      next,
    ) {
      if (next) {
        _borderController
          ..reset()
          ..repeat();
      } else {
        _borderController
          ..stop()
          ..reset();
      }
    });

    // Arkadaş seçilmese de tek başına mekan arama yapılabilsin — buton
    // her zaman aktif.
    const isEnabled = true;

    // Alttaki cam navigasyon barıyla aynı dil: aynı kenar boşluğu, kapsül
    // şekli, arkasında zemin bandı yok — içerik ikisinin de arkasından akar.
    return DecoratedBox(
      decoration: const BoxDecoration(),
      child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
      // Alt boşluğu MatchPage veriyor (cam navigasyon barının hemen
      // üstüne konumlanıyor) — burada ayrıca alt SafeArea eklenirse
      // buton ile bar arasında koca bir boşluk kalıyordu.
      child: SafeArea(
        top: false,
        bottom: false,
        child: SizedBox(
          width: double.infinity,
          child: Stack(
            children: [
              // ⚠️ Stack varsayılan olarak (StackFit.loose) non-positioned
              // çocuklarına GEVŞEK (loose) genişlik kısıtı verir — yani
              // ElevatedButton, SizedBox(width: double.infinity) içinde
              // olsa bile artık tam genişliğe ZORLANMIYOR, sadece kendi
              // içeriğine (ikon+yazı) göre dar bir genişlik alıyor. Bu da
              // butonun "yarısı görünüyor" hissini ve etrafındaki
              // Positioned.fill border'ın (tam Stack genişliğinde) butona
              // OTURMAMASINI açıklıyor. Çözüm: butonu burada AYRICA bir
              // SizedBox(width: double.infinity) ile sarıp tam genişliğe
              // ZORLUYORUZ.
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isEnabled && !isSearchLoading
                      ? () async {
                          // Önemli işlem koruması: e-posta doğrulanmamışsa
                          // burada engellenir (bkz. important_action_guard.dart).
                          // Kişilik testi artık ZORUNLU DEĞİL — çözülmemişse
                          // sonuçlardan sonra ara sıra öneri çıkar
                          // (bkz. quiz_nudge.dart).
                          final container = ProviderScope.containerOf(context);
                          final canProceed =
                              await ensureEmailVerified(context, ref);
                          if (!canProceed || !context.mounted) return;

                          final currentUser = ref.read(currentUserProvider);
                          final activities = ref.read(
                            selectedActivitiesProvider,
                          );
                          // Test çözülmemişse (misafir / testi atlayan)
                          // tarafsız profil — öneriler tek tipe kaymaz.
                          final userProfile =
                              currentUser?.personalityProfile ??
                              PersonalityProfile.neutral();
                          // Arkadaş seçilmediyse kendi profili kullanılır
                          // (tek başına buluşma modu).
                          final friendProfile =
                              selectedFriend?.personalityProfile ?? userProfile;
                          final priceLevel = ref.read(
                            selectedPriceLevelProvider,
                          );
                          // Konum yoksa (ör. misafir hesap) önce haritadan
                          // seçtir — GPS izni/konum seçimi arama ekranının
                          // içinde açılınca arama takılıyordu.
                          var userLoc = ref.read(userLocationProvider);
                          if (userLoc == null || !userLoc.hasCoords) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('match.pick_location_first'.tr()),
                              ),
                            );
                            userLoc = await pickUserLocation(context, ref);
                            if (!context.mounted ||
                                userLoc == null ||
                                !userLoc.hasCoords) {
                              return;
                            }
                          }
                          final maxDistanceKm = ref.read(
                            selectedMaxDistanceKmProvider,
                          );

                          final searchMode =
                              selectedFriend != null ? 'friend' : 'solo';
                          AnalyticsService.venueSearch(searchMode).ignore();

                          // Loading sayfasını aç — arama kendi içinde yapılır,
                          // tamamlanınca otomatik pop olur.
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              fullscreenDialog: true,
                              builder: (_) => VenueSearchLoadingPage(
                                userProfile: userProfile,
                                friendProfile: friendProfile,
                                selectedActivities: activities.toList(),
                                friendUid: selectedFriend?.uid,
                                priceLevel: priceLevel,
                                userLat: userLoc?.lat,
                                userLng: userLoc?.lng,
                                maxVenueDistanceKm: maxDistanceKm,
                              ),
                            ),
                          );

                          if (!context.mounted) return;

                          // ── Artık varsayılan görünüm HARİTA: tek buton
                          // hem aramayı yapıyor hem de sonuçları haritada
                          // gösteriyor. Liste/harita geçişi ARTIK
                          // Navigator.push/pop İLE YAPILMIYOR — sadece iki
                          // state (showVenuesProvider + showMapViewProvider)
                          // değişiyor ve MatchPage'in gövdesi buna göre
                          // yeniden çiziliyor. Bu sayede "geri" tuşu her
                          // zaman tek basışta doğrudan forma döner — eskiden
                          // (push/pop kullanılırken) bir ara ekrana (önceki
                          // görünüme) gidip ikinci bir geri basışı
                          // gerektiriyordu.
                          final result = ref.read(venueSearchProvider);
                          if (!result.hasResults) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  result.errorMessage ??
                                      'match.no_venues_found'.tr(),
                                ),
                              ),
                            );
                            return;
                          }

                          ref.read(showMapViewProvider.notifier).state = true;
                          ref.read(showVenuesProvider.notifier).state = true;
                          AnalyticsService.venuesShown(
                            result.allVenues.length +
                                result.midpointVenues.length,
                            searchMode,
                          ).ignore();
                          // Bu widget sonuç görünümünde kapanır; container
                          // önceden alındığı için güvenle kullanılır.
                          maybeShowQuizNudge(container).ignore();
                        }
                      : null,
                  icon: isSearchLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Iconsax.search_normal_1, color: Colors.white),
                  label: Text(
                    'match.see_venues'.tr(),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Emerald.base,
                    disabledBackgroundColor: Emerald.base.withValues(alpha: 0.35),
                    minimumSize: const Size.fromHeight(54),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    // Alt barın köşesiyle (28 / 64 yükseklik) aynı oranda
                    // yuvarlak — 54 yükseklikte ≈ 24.
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 6,
                    shadowColor: Emerald.deep.withValues(alpha: 0.45),
                  ),
                ),
              ),

              // ── Aranıyorken: butonun kenarını yavaş yavaş kaplayan
              // parlak yeşil border animasyonu ────────────────────────
              if (isSearchLoading)
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _borderController,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _LoadingBorderPainter(
                            progress: _borderController.value,
                            radius: 24,
                            color: Emerald.pale,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
