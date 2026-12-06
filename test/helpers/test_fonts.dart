import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:meetit/core/constants/app_theme.dart';
import 'package:meetit/features/personality/widgets/personality_character.dart';

bool _fontsLoaded = false;

/// Golden / görsel testlerde Ahem (siyah kutu) yerine gerçek okunabilir fontlar
/// (Türkçe karakter destekli Roboto + MaterialIcons + Iconsax) yükler.
///
/// Aynı zamanda `GoogleFonts` ağ isteklerini kapatır ve karakter animasyonlarını
/// deterministik hale getirir.
Future<void> loadTestFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  AppTheme.useTestFont = true;
  PersonalityCharacterWidget.debugFixedSeed = 0.0;

  if (_fontsLoaded) return;
  _fontsLoaded = true;

  // 1. Paket fontlarını (Iconsax, CupertinoIcons vb.) FontManifest'ten yükle
  try {
    final manifestRaw = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestRaw) as List<dynamic>;
    for (final entry in manifest) {
      final map = entry as Map<String, dynamic>;
      final family = map['family'] as String?;
      final fonts = map['fonts'] as List<dynamic>?;
      if (family == null || fonts == null) continue;

      final loader = FontLoader(family);
      var added = false;
      for (final f in fonts) {
        final asset = (f as Map<String, dynamic>)['asset'] as String?;
        if (asset == null) continue;
        try {
          loader.addFont(rootBundle.load(asset));
          added = true;
        } catch (_) {}
      }
      if (added) {
        await loader.load();
      }
    }
  } catch (_) {}

  // 2. Flutter SDK içindeki Roboto ve MaterialIcons fontlarını yükle
  final materialFontsDir = _findFlutterMaterialFontsDir();
  if (materialFontsDir == null) return;

  Future<void> loadFromDisk(String family, List<String> files) async {
    final loader = FontLoader(family);
    var count = 0;
    for (final name in files) {
      final file = File('${materialFontsDir.path}/$name');
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        count++;
      }
    }
    if (count > 0) {
      await loader.load();
    }
  }

  const robotoFiles = [
    'Roboto-Light.ttf',
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ];

  // Hem varsayılan Roboto hem de GoogleFonts.poppinsTextTheme fallback'i ('Poppins')
  await loadFromDisk('Roboto', robotoFiles);
  await loadFromDisk('Poppins', robotoFiles);
  await loadFromDisk('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

Directory? _findFlutterMaterialFontsDir() {
  // FLUTTER_ROOT env varsa doğrudan kullan
  final envRoot = Platform.environment['FLUTTER_ROOT'];
  if (envRoot != null && envRoot.isNotEmpty) {
    final dir = Directory('$envRoot/bin/cache/artifacts/material_fonts');
    if (dir.existsSync()) return dir;
  }

  // Platform.resolvedExecutable genellikle:
  // <flutter>/bin/cache/artifacts/engine/<platform>/flutter_tester
  // veya <flutter>/bin/cache/dart-sdk/bin/dart
  var current = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final candidate = Directory(
      '${current.path}/bin/cache/artifacts/material_fonts',
    );
    if (candidate.existsSync()) return candidate;
    final direct = Directory('${current.path}/material_fonts');
    if (direct.existsSync()) return direct;
    if (current.parent.path == current.path) break;
    current = current.parent;
  }
  return null;
}
