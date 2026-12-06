import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:meetit/features/auth/complete_profile_page.dart';
import 'package:meetit/features/auth/forgot_password_page.dart';
import 'package:meetit/features/auth/providers/auth_provider.dart';
import 'package:meetit/features/auth/session_restoring_page.dart';
import 'package:meetit/features/auth/sign_in_page.dart';
import 'package:meetit/features/auth/sign_up_page.dart';
import 'package:meetit/features/auth/splash_page.dart';
import 'package:meetit/features/auth/verification_page.dart';
import 'package:meetit/features/invite/invite_link.dart';
import 'package:meetit/features/invite/invite_provider.dart';
import 'package:meetit/features/main/main_page.dart';
import 'package:meetit/features/personality/quiz_page.dart';
import 'package:meetit/features/settings/change_password_page.dart';
import 'package:meetit/features/settings/edit_profile_page.dart';
import 'package:meetit/features/settings/delete_account_page.dart';
import 'package:meetit/features/settings/privacy_policy_page.dart';
import 'package:meetit/features/settings/settings_page.dart';
import 'package:meetit/features/settings/terms_page.dart';
import 'package:meetit/features/share_links/poll_detail_page.dart';
import 'package:meetit/features/share_links/web_links.dart';

import 'app_routes.dart';

/// Deep link / Universal Link ile gelen ama oturum henüz hazır olmadığı için
/// bekletilen grup oylaması kimliği. Kullanıcı giriş yapınca doğrudan açılır.
final pendingPollIdProvider = StateProvider<String?>((ref) => null);

/// GoRouter instance'ı sağlayan provider.
/// main.dart içinde `ref.watch(appRouterProvider)` ile kullanılır.
///
/// NOT: Burada KASITLI OLARAK `ref.watch(authProvider)` KULLANILMIYOR.
/// Önceden bu provider `authProvider`'ı watch ediyordu; bu da authProvider'ın
/// state'i HER değiştiğinde (sadece login/logout'ta değil, edit_profile'daki
/// gibi sadece `name`/`photoUrl` gibi alanlar güncellendiğinde de) bu
/// provider'ın yeniden çalışıp YEPYENİ bir GoRouter (ve dolayısıyla yeni bir
/// Navigator) oluşturmasına sebep oluyordu. Bu da, mesela Edit Profile'da
/// "Kaydet" sonrası açık olan başarı dialog'u (QuickAlert) tam o anda eski
/// Navigator'a referans tutarken sayfa pop edilmeye çalışıldığında hataya
/// (deactivated widget / nothing to pop) yol açıyordu.
///
/// Çözüm: GoRouter'ı bir kez oluştur, `refreshListenable` ile SADECE
/// routing'i gerçekten etkileyen alanlar (isSessionLoading, isAuthenticated,
/// hasPersonality, needsEmailVerification, needsProfileCompletion)
/// değiştiğinde haberdar ol. Diğer profil güncellemeleri router'ı hiç
/// etkilemesin.
final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();

  // authProvider'ı sadece DİNLE (watch değil) — routing'i etkileyen alanlar
  // değişmediği sürece refreshNotifier'ı tetiklemiyoruz.
  (bool, bool, bool, bool, bool, bool)? lastKey;
  ref.listen(authProvider, (previous, next) {
    final key = (
      next.isSessionLoading,
      next.isAwaitingFirebaseRestore,
      next.isAuthenticated,
      next.hasPersonality,
      next.needsEmailVerification,
      next.needsProfileCompletion,
    );
    if (lastKey != null && lastKey == key) return;
    lastKey = key;
    refreshNotifier.ping();
  }, fireImmediately: true);

  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: false,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      // En güncel auth state'i her redirect çağrısında taze okuyoruz.
      final authState = ref.read(authProvider);
      final isSessionLoading = authState.isSessionLoading;
      final isAwaitingFirebaseRestore = authState.isAwaitingFirebaseRestore;
      final isAuthenticated = authState.isAuthenticated;
      // NOT: hasPersonality artık burada kullanılmıyor — quiz zorunlu
      // yönlendirmesi kaldırıldı (bkz. yukarıdaki not).
      final needsEmailVerification = authState.needsEmailVerification;
      final needsProfileCompletion = authState.needsProfileCompletion;
      final location = state.matchedLocation;

      // Davet linki (App Link / Universal Link): davet edeni kaydet, sonra
      // normal akışa devam et. Oturum durumundan ÖNCE yakalanır ki splash /
      // giriş yönlendirmelerinde link parametresi kaybolmasın. Asıl işlem
      // (otomatik arkadaşlık, uyum ekranı) InviteHost'ta.
      if (InviteLink.isInvitePath(state.uri.path)) {
        final inviterUid = InviteLink.uidFromUri(state.uri);
        if (inviterUid != null) {
          final name = state.uri.queryParameters['n'];
          // Redirect build sırasında çalışabilir — state'i hemen değiştirme.
          Future.microtask(() => ref
              .read(inviteProvider.notifier)
              .setPending(InviteRef(inviterUid, name)));
        }
        if (isSessionLoading) return AppRoutes.splash;
        if (isAwaitingFirebaseRestore) return AppRoutes.restoring;
        return isAuthenticated ? AppRoutes.main : AppRoutes.signIn;
      }

      // Grup oylaması linki (Universal/App Link veya meetit://oylama?p={id}):
      // Oturum hazır değilse pollId'yi sakla; hazır olunca doğrudan PollDetailPage aç.
      if (WebLinks.isPollPath(state.uri.path) ||
          (state.uri.scheme == 'meetit' && state.uri.host == 'oylama')) {
        final pollId = WebLinks.pollIdFromUri(state.uri);
        if (pollId != null) {
          if (!isSessionLoading &&
              !isAwaitingFirebaseRestore &&
              isAuthenticated &&
              !needsEmailVerification &&
              !needsProfileCompletion) {
            return AppRoutes.pollPath(pollId);
          }
          Future.microtask(
            () => ref.read(pendingPollIdProvider.notifier).state = pollId,
          );
        }
        if (isSessionLoading) return AppRoutes.splash;
        if (isAwaitingFirebaseRestore) return AppRoutes.restoring;
        return isAuthenticated ? AppRoutes.main : AppRoutes.signIn;
      }

      // Oturum henüz SharedPreferences'tan yükleniyor → splash'te kal
      if (isSessionLoading) return AppRoutes.splash;

      // Local session var ama Firebase Auth henüz yüklenmedi (Samsung force-kill)
      // → restore ekranında bekle, Firebase gelince auto-restore olacak
      if (isAwaitingFirebaseRestore) return AppRoutes.restoring;

      // Auth gerektirmeyen rotalar
      const publicRoutes = [
        AppRoutes.splash,
        AppRoutes.signIn,
        AppRoutes.signUp,
        AppRoutes.forgotPassword,
        AppRoutes.verification,
        // Yasal metinler giriş yapmadan da açılabilmeli — App Store
        // incelemesi kayıt ekranındaki EULA linklerini test ediyor ve
        // buraya eklenmediğinde kullanıcı sign-in'e geri atılıyordu.
        AppRoutes.terms,
        AppRoutes.privacyPolicy,
      ];

      // Yasal metinler hiçbir zorunlu adımda engellenmemeli: kayıt ve profil
      // tamamlama ekranlarındaki onay kutuları bu sayfalara link veriyor.
      // Muaf tutulmadıklarında aşağıdaki yönlendirmeler kullanıcıyı geldiği
      // ekrana geri atıyordu.
      final isLegalRoute = location == AppRoutes.terms ||
          location == AppRoutes.privacyPolicy;

      // Giriş yapmamışsa public'e git (oylama linkiyle geldiyse ID'yi sakla)
      if (!isAuthenticated && !publicRoutes.contains(location)) {
        final pollId = WebLinks.pollIdFromUri(state.uri);
        if (pollId != null) {
          Future.microtask(
            () => ref.read(pendingPollIdProvider.notifier).state = pollId,
          );
        }
        return AppRoutes.signIn;
      }

      // Email/şifre ile kayıt olan ama henüz mailini doğrulamamış kullanıcı →
      // verification bekleme sayfasında tut. Router redirect burada güvenlik
      // ağı görevi görür: sign_up_page ve sign_in_page kendi context.go()'sunu
      // zaten yapıyor, ama uygulama herhangi bir yerden bu state'e düşerse
      // (session restore, deep link vb.) burada da yakalanır.
      // NOT: Google ile giriş yapanlar bu daldan GEÇMEZ — signInWithGoogle()
      // hiçbir zaman needsEmailVerification = true set etmiyor (Google hesapları
      // Google tarafından zaten doğrulanmış sayılır).
      if (isAuthenticated &&
          needsEmailVerification &&
          !isLegalRoute &&
          location != AppRoutes.verification) {
        return AppRoutes.verification;
      }

      // Google ile ilk kez giriş yapan ve konum/yaş/cinsiyet alanları eksik
      // kalan kullanıcı → profil tamamlama sayfasına git. Bu kontrol
      // KASITLI OLARAK quiz kontrolünden ÖNCE gelir — kullanıcı önce
      // temel bilgilerini girmeli, sonra kişilik testine geçmeli. Email
      // doğrulamasından farklı olarak burada bekleme YOK; Google
      // hesapları zaten doğrulanmış sayılıyor.
      if (isAuthenticated &&
          !needsEmailVerification &&
          needsProfileCompletion &&
          !isLegalRoute &&
          location != AppRoutes.completeProfile) {
        return AppRoutes.completeProfile;
      }

      // Oturum açık ama geçici bir sayfadaysa (restoring, signin, splash)
      // → ana sayfaya yönlendir.
      // Bu özellikle Samsung force-kill sonrası auto-restore için kritik:
      // _tryAutoRestoreFromLocal() isAuthenticated'ı true yapar ama
      // GoRouter'ın yalnızca "unauthenticated → login" yönlendirmesi varken
      // "authenticated → main" yönlendirmesi yoktu. ref.listen veya Google
      // re-auth olmadan navigasyon tetiklenmiyordu.
      const transitionalRoutes = [
        AppRoutes.restoring,
        AppRoutes.signIn,
        AppRoutes.splash,
      ];
      if (isAuthenticated &&
          !needsEmailVerification &&
          !needsProfileCompletion &&
          transitionalRoutes.contains(location)) {
        final pendingPollId = ref.read(pendingPollIdProvider);
        if (pendingPollId != null) {
          Future.microtask(
            () => ref.read(pendingPollIdProvider.notifier).state = null,
          );
          return AppRoutes.pollPath(pendingPollId);
        }
        return AppRoutes.main;
      }

      return null;
    },
    routes: [
      // ── Splash ───────────────────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashPage(),
      ),

      // ── Session Restore (Samsung force-kill) ─────────────────────────────
      GoRoute(
        path: AppRoutes.restoring,
        builder: (context, state) => const SessionRestoringPage(),
      ),

      // ── Auth ─────────────────────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.verification,
        builder: (context, state) {
          // sign_up/sign_in sayfalarından gelen extra'da email var.
          // Router redirect ile gelince extra boş kalır — auth state'ten al.
          final extraEmail = state.extra as String? ?? '';
          final email = extraEmail.isNotEmpty
              ? extraEmail
              : ref.read(authProvider).user?.email ?? '';
          return VerificationPage(email: email);
        },
      ),

      // ── Google sign-in profil tamamlama ─────────────────────────────────
      GoRoute(
        path: AppRoutes.completeProfile,
        builder: (context, state) => const CompleteProfilePage(),
      ),

      // ── Kişilik Testi ─────────────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.quiz,
        builder: (context, state) => const QuizPage(),
      ),

      // ── Ana uygulama ──────────────────────────────────────────────────────
      GoRoute(
        path: AppRoutes.main,
        builder: (context, state) => const MainPage(),
      ),

      // ── Settings sayfaları — düz mutlak yollar ───────────────────────────
      GoRoute(
        path: AppRoutes.editProfile,
        builder: (context, state) => const EditProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.changePassword,
        builder: (context, state) => const ChangePasswordPage(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.terms,
        builder: (context, state) => const TermsPage(),
      ),
      GoRoute(
        path: AppRoutes.privacyPolicy,
        builder: (context, state) => const PrivacyPolicyPage(),
      ),

      // Davet linki — yalnızca eşleşme için; redirect yukarıda yakalayıp
      // ana sayfaya / girişe yönlendirir.
      GoRoute(
        path: '/meet-it/davet',
        redirect: (_, _) => AppRoutes.main,
      ),

      // Grup oylaması — uygulama içi detay ve oy verme ekranı
      GoRoute(
        path: AppRoutes.poll,
        builder: (context, state) =>
            PollDetailPage(pollId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/meet-it/oylama',
        redirect: (_, state) {
          final id = WebLinks.pollIdFromUri(state.uri);
          return id != null ? AppRoutes.pollPath(id) : AppRoutes.main;
        },
      ),
      GoRoute(
        path: '/oylama',
        redirect: (_, state) {
          final id = WebLinks.pollIdFromUri(state.uri);
          return id != null ? AppRoutes.pollPath(id) : AppRoutes.main;
        },
      ),

      // Hesap silme — deep link meetit://delete-account → /delete-account
      GoRoute(
        path: AppRoutes.deleteAccount,
        builder: (context, state) => const DeleteAccountPage(),
      ),
    ],
  );
});

/// GoRouter'a `refreshListenable` olarak verilen basit yardımcı sınıf.
/// Sadece `ping()` çağrıldığında dinleyicilere haber verir; herhangi bir
/// değer taşımaz, sadece "redirect'i tekrar değerlendir" sinyali üretir.
class _RouterRefreshNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}
