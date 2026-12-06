/// GitHub Pages üzerindeki web sayfalarının linkleri.
///
/// • Uygulama yüklüyse: Android App Links / iOS Universal Links `/meet-it/oylama`
///   bağlantısını doğrudan uygulama içinde (`PollDetailPage`) açar.
/// • Yüklü değilse: web oylama sayfası (`oylama/`) açılır; kullanıcı tarayıcıdan
///   oy verebilir ya da alttaki banner ile uygulamayı yükleyebilir.
abstract final class WebLinks {
  static const host = 'salihkocaturk.github.io';
  static const base = '/meet-it';

  static final _pollIdPattern = RegExp(r'^[A-Za-z0-9]{10,40}$');

  /// Uygulamayı indirme sayfası.
  static Uri download() => Uri.https(host, '$base/indir/');

  /// Grup oylama sayfası (Universal / App Link).
  static Uri poll(String pollId) =>
      Uri.https(host, '$base/oylama/', {'p': pollId});

  /// Uygulama özel şeması (web sayfasındaki "Uygulamada aç" butonu için).
  static Uri appPoll(String pollId) =>
      Uri(scheme: 'meetit', host: 'oylama', queryParameters: {'p': pollId});

  /// Gelen URI yolu bir grup oylama linki mi?
  static bool isPollPath(String path) =>
      path == '/meet-it/oylama' ||
      path.startsWith('/meet-it/oylama/') ||
      path == '/oylama' ||
      path.startsWith('/oylama/');

  /// Linkteki oylama kimliğini çıkarır (geçersizse null).
  /// Hem `?p={id}` hem de `/poll/{id}` biçimlerini destekler.
  static String? pollIdFromUri(Uri uri) {
    final fromQuery = uri.queryParameters['p']?.trim();
    if (fromQuery != null && _pollIdPattern.hasMatch(fromQuery)) {
      return fromQuery;
    }
    final segments = uri.pathSegments;
    if (segments.length >= 2 && segments[segments.length - 2] == 'poll') {
      final candidate = segments.last.trim();
      if (_pollIdPattern.hasMatch(candidate)) return candidate;
    }
    return null;
  }
}
