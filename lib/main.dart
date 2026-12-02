import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:duo_kit/duo_kit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:meetit/core/constants/app_theme.dart';
import 'package:meetit/core/providers/theme_provider.dart';
import 'package:meetit/core/router/app_router.dart';
import 'package:meetit/core/services/firestore_seed_service.dart';
import 'package:meetit/core/services/ad_service.dart';
import 'package:meetit/core/services/network_service.dart';
import 'package:meetit/core/services/notification_service.dart';
import 'package:meetit/features/invite/invite_host.dart';
import 'package:meetit/features/notifications/widgets/in_app_notification_host.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Google Maps renderer'i acikca baslat
  if (!kIsWeb) {
    final mapsImpl = GoogleMapsFlutterPlatform.instance;
    if (mapsImpl is GoogleMapsFlutterAndroid) {
      try {
        await mapsImpl.initializeWithRenderer(AndroidMapRenderer.latest);
      } catch (_) {}
    }
  }

  await EasyLocalization.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check: debug modda debug provider, release'de Play Integrity.
  // Takılırsa açılışı bekletmesin (beyaz ekranda kalmasın).
  try {
    await FirebaseAppCheck.instance
        .activate(
          androidProvider: kDebugMode
              ? AndroidProvider.debug
              : AndroidProvider.playIntegrity,
          appleProvider: kDebugMode
              ? AppleProvider.debug
              : AppleProvider.deviceCheck,
        )
        .timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('[main] App Check başlatılamadı: $e');
  }

  // AdMob SDK burada BAŞLATILMIYOR — bkz. runApp'ten sonraki
  // addPostFrameCallback. Sebep: iOS'taki ATT izin diyaloğu ancak uygulama
  // ekrana gelip aktif olduktan sonra açılabiliyor; main() içinde
  // çağrılırsa diyalog hiç görünmez, izin sonsuza kadar notDetermined kalır.

  // 3-katmanli ag izleyiciyi baslat
  NetworkService.instance.init();

  // NOT: Bildirim izni ve Firestore seed artık runApp'ten SONRA. iOS 27
  // UIScene yaşam döngüsünde sistem izin diyaloğu ancak sahne aktif olup
  // ilk kare çizildikten sonra açılabiliyor — runApp'ten önce
  // `await requestPermission()` beklenirse uygulama beyaz ekranda kalıyordu.
  // FoldBridge: iPhone Duo'nun kamera / durum adası ve kıvrım bölgelerini
  // MediaQuery'ye aktarır (bkz. MainPage'deki dikey navigasyon şeridi).
  // Diğer cihazlarda child'ı olduğu gibi geçirir.
  runApp(
    FoldBridge(
      child: EasyLocalization(
        supportedLocales: const [Locale('tr'), Locale('en')],
        path: 'assets/translations',
        fallbackLocale: const Locale('tr'),
        startLocale: const Locale('tr'),
        child: const ProviderScope(child: MyApp()),
      ),
    ),
  );

  // İlk kare çizildikten sonra: önce ATT izni, sonra AdMob SDK.
  // Sıra önemli — AdMob bir kez IDFA'sız başlarsa izin sonradan verilse
  // bile o oturumda kişiselleştirme yapılmaz.
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    // Önce bildirim izni (diyalog cevaplanınca devam eder), sonra ATT + AdMob.
    try {
      await NotificationService.initialize();
    } catch (e) {
      debugPrint('[main] Bildirim servisi başlatılamadı: $e');
    }
    AdService.initialize();
    // Firestore boşsa örnek kullanıcıları ekle — açılışı bekletmez.
    FirestoreSeedService.seedIfEmpty().ignore();
  });
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Firebase'in gönderdiği doğrulama / şifre sıfırlama maillerinin dili
    // uygulamanın seçili diliyle aynı olsun (aksi halde İngilizce gidiyor).
    // Dil değişince EasyLocalization bu widget'ı yeniden kurar.
    FirebaseAuth.instance.setLanguageCode(context.locale.languageCode);

    return MaterialApp.router(
      title: 'MeetIt',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      // material_ui widget'ları (TextField, DatePicker vb.) kendi
      // MaterialLocalizations sınıfını arar; easy_localization'ın verdiği
      // delegate'ler eski flutter_localizations'tan geldiği için yetmez.
      localizationsDelegates: [
        ...GlobalMaterialLocalizations.delegates,
        ...context.localizationDelegates,
      ],
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      // Uygulama içi bildirim: yeni bildirim gelince tüm sayfaların üstünden
      // kayarak açılan kart (bkz. InAppNotificationHost). InviteHost davet
      // linkiyle gelenleri otomatik arkadaş yapar ve uyum ekranını açar.
      //
      // MaterialUiCompatibilityBridge: quickalert, awesome_snackbar_content,
      // flutter_rating_bar vb. paketler hâlâ package:material_ui/material_ui.dart
      // kullanıyor. Bridge, material_ui temasını ve lokalizasyonunu bu eski
      // widget'lara aktarır. Paketler material_ui'ye geçince kaldırılabilir.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: InviteHost(
          child: InAppNotificationHost(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}
