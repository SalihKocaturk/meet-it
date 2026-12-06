import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meetit/core/constants/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

/// Standart iPhone 14 Pro ekran boyutu (mantıksal piksel).
const kPhoneSize = Size(393, 852);

/// Küçük ekran (iPhone SE) taşma / overflow kontrolü için.
const kSmallPhoneSize = Size(375, 667);

/// Diskteki `assets/translations/{locale}.json` dosyasını senkron yükler.
class DiskTranslationLoader extends AssetLoader {
  const DiskTranslationLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    final file = File('$path/${locale.languageCode}.json');
    if (!file.existsSync()) return {};
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }
}

bool _localizationReady = false;

/// Test ortamını hazırlar: fontlar, SharedPreferences mock ve EasyLocalization.
Future<void> ensureTestEnvironment(WidgetTester tester) async {
  await tester.runAsync(() async {
    await loadTestFonts();
    if (!_localizationReady) {
      SharedPreferences.setMockInitialValues({});
      EasyLocalization.logger.enableBuildModes = [];
      await EasyLocalization.ensureInitialized();
      _localizationReady = true;
    }
    // FontLoader.load() sonrası gelen sistem fontsChange mesajını boşalt.
    await Future<void>.delayed(Duration.zero);
  });
  await tester.pump();
}

/// Test ekran boyutunu ve DPR'ı ayarlar; test sonunda otomatik sıfırlar.
void setPhoneViewport(
  WidgetTester tester, {
  Size size = kPhoneSize,
  double devicePixelRatio = 2.0,
}) {
  tester.view.physicalSize = size * devicePixelRatio;
  tester.view.devicePixelRatio = devicePixelRatio;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Bir widget veya sayfayı gerçek MeetIt teması, Türkçe çeviriler ve
/// Riverpod `ProviderScope` ile sararak pompalar.
Future<void> pumpTestApp(
  WidgetTester tester,
  Widget child, {
  List<Override> overrides = const [],
  ThemeMode themeMode = ThemeMode.light,
  Size viewportSize = kPhoneSize,
  double devicePixelRatio = 2.0,
  Locale locale = const Locale('tr'),
}) async {
  await ensureTestEnvironment(tester);
  setPhoneViewport(
    tester,
    size: viewportSize,
    devicePixelRatio: devicePixelRatio,
  );

  await tester.pumpWidget(
    EasyLocalization(
      supportedLocales: const [Locale('tr'), Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('tr'),
      startLocale: locale,
      assetLoader: const DiskTranslationLoader(),
      saveLocale: false,
      child: ProviderScope(
        overrides: overrides,
        child: Builder(
          builder: (context) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: [
              ...GlobalMaterialLocalizations.delegates,
              ...context.localizationDelegates,
            ],
            // ignore: deprecated_member_use
            builder: (context, widget) => MaterialUiCompatibilityBridge(
              child: widget ?? const SizedBox.shrink(),
            ),
            home: child,
          ),
        ),
      ),
    ),
  );

  // EasyLocalization'ın DiskTranslationLoader microtask'inin tamamlanması için
  await tester.pump();
  await tester.pump();
}

/// Animasyonlu bir sahneyi [step] aralıklarla [total] süre boyunca ilerletir.
/// Sürekli `repeat()` animasyonları olan sayfalarda `pumpAndSettle` sonsuz
/// döngüye gireceği için bu yardımcı kullanılır.
Future<void> pumpFor(
  WidgetTester tester,
  Duration total, {
  Duration step = const Duration(milliseconds: 50),
}) async {
  var elapsed = Duration.zero;
  while (elapsed < total) {
    final next = total - elapsed < step ? total - elapsed : step;
    await tester.pump(next);
    elapsed += next;
  }
}
