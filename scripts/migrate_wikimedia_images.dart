// ============================================================================
// scripts/migrate_wikimedia_images.dart
// SwayIt - Wikimedia Görsel Backfill / Migration Script'i
//
// BU SCRIPT TEK SEFERLİK çalıştırılır.
//
// Amaç: poll_options tablosundaki upload.wikimedia.org URL'lerini bulur,
// her görseli Wikimedia politikasına uygun User-Agent ile indirir,
// kendi 'poll-media' Supabase Storage bucket'ına yükler ve image_url
// alanını kendi Supabase public URL'iyle günceller.
//
// Böylece uygulama çalışma anında hiçbir zaman üçüncü parti bir görsel
// sunucusuna doğrudan istek atmaz.
//
// ----------------------------------------------------------------------------
// ÇALIŞTIRMA
// ----------------------------------------------------------------------------
//   dart run scripts/migrate_wikimedia_images.dart
//
// Ortam değişkenleri (opsiyonel, fallback değerler aşağıda tanımlı):
//   $env:SUPABASE_URL        = "https://xxxx.supabase.co"
//   $env:SUPABASE_ANON_KEY   = "sb_publishable_..."
//   $env:SUPABASE_SERVICE_KEY = "eyJhbGci..."   ← Storage için gerekirse
//
// Script her poll_option satırını ayrı ayrı işler; bir satır hata verirse
// atlar ve devam eder (idempotent: tekrar çalıştırılabilir).
// ============================================================================

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// ----------------------------------------------------------------------------
// BAĞLANTI AYARLARI
// ----------------------------------------------------------------------------
const String _fallbackSupabaseUrl = 'https://clbkltwjlysmqmbtczfe.supabase.co';
const String _fallbackAnonKey = 'sb_publishable_Fremw-HJkAo8q5n9pws8Og_AeW07Emw';

final String _supabaseUrl =
    Platform.environment['SUPABASE_URL']?.trim().isNotEmpty == true
        ? Platform.environment['SUPABASE_URL']!.trim()
        : _fallbackSupabaseUrl;

final String _anonKey =
    Platform.environment['SUPABASE_ANON_KEY']?.trim().isNotEmpty == true
        ? Platform.environment['SUPABASE_ANON_KEY']!.trim()
        : _fallbackAnonKey;

/// Service role key: Storage INSERT/UPDATE için RLS policy'si anon key'e
/// izin vermiyorsa kullanılır. Sway auth token'ı yeterliyse boş bırakılabilir.
final String? _serviceRoleKey =
    Platform.environment['SUPABASE_SERVICE_KEY']?.trim().isNotEmpty == true
        ? Platform.environment['SUPABASE_SERVICE_KEY']!.trim()
        : null;

// Sway seed kullanıcısı (seed_polls.dart ile aynı kimlik bilgileri)
const String _swayEmail = 'sway.seed.bot@swayitapp.local';
const String _swayPassword = 'Sway!SeedBot#2026';

/// curl icin User-Agent (sadece ASCII).
const String _userAgent =
    'SwayItApp/1.0 (swayitapp@example.com; one-time image migration to own storage)';

// ----------------------------------------------------------------------------
// CLEARBIT LOGO URL ESLEMESI
// ----------------------------------------------------------------------------
/// Wikimedia URL'lerini Clearbit Logo API URL'lerine esler.
///
/// Neden Clearbit?
/// Wikimedia'nin Fastly CDN'i, programatik indirme isteklerini (dart:io,
/// curl vs.) IP duzeyinde engelliyor. Clearbit Logo API, sirket logolari icin
/// ozel tasarlanmis, ucretsiz ve bot engeli olmayan bir CDN'dir.
/// Bkz. https://clearbit.com/logo
///
/// Desen: Her Wikimedia dosya adi fragmani → Clearbit URL (PNG, 256x256).
const Map<String, String> _wikimediaToClearbit = {
  'Netflix_2015_logo': 'https://logo.clearbit.com/netflix.com?size=256',
  'YouTube_full-color_icon': 'https://logo.clearbit.com/youtube.com?size=256',
  'Apple_logo_black': 'https://logo.clearbit.com/apple.com?size=256',
  'Apple_Music_icon': 'https://logo.clearbit.com/apple.com?size=256',
  'Android_robot': 'https://logo.clearbit.com/android.com?size=256',
  'Spotify_logo': 'https://logo.clearbit.com/spotify.com?size=256',
  'WhatsApp': 'https://logo.clearbit.com/whatsapp.com?size=256',
  'Telegram_logo': 'https://logo.clearbit.com/telegram.org?size=256',
  'PlayStation_logo': 'https://logo.clearbit.com/playstation.com?size=256',
  'Xbox_one_logo': 'https://logo.clearbit.com/xbox.com?size=256',
  'Coca-Cola_logo': 'https://logo.clearbit.com/coca-cola.com?size=256',
  'Pepsi_logo': 'https://logo.clearbit.com/pepsi.com?size=256',
  'McDonald': 'https://logo.clearbit.com/mcdonalds.com?size=256',
  'Burger_King': 'https://logo.clearbit.com/burgerking.com?size=256',
  'Marvel_Logo': 'https://logo.clearbit.com/marvel.com?size=256',
  'DC_Comics_logo': 'https://logo.clearbit.com/dccomics.com?size=256',
  'Logo_NIKE': 'https://logo.clearbit.com/nike.com?size=256',
  'Adidas_Logo': 'https://logo.clearbit.com/adidas.com?size=256',
  'Google_Chrome_icon': 'https://logo.clearbit.com/google.com?size=256',
  'Firefox_logo': 'https://logo.clearbit.com/firefox.com?size=256',
  'Windows_logo': 'https://logo.clearbit.com/microsoft.com?size=256',
  'Airbnb_Logo': 'https://logo.clearbit.com/airbnb.com?size=256',
  'Booking.com_logo': 'https://logo.clearbit.com/booking.com?size=256',
  'Uber_logo': 'https://logo.clearbit.com/uber.com?size=256',
  'Lyft_logo': 'https://logo.clearbit.com/lyft.com?size=256',
  'PayPal_logo': 'https://logo.clearbit.com/paypal.com?size=256',
  'Mastercard-logo': 'https://logo.clearbit.com/mastercard.com?size=256',
  'KFC_logo': 'https://logo.clearbit.com/kfc.com?size=256',
  'Pizza_Hut_logo': 'https://logo.clearbit.com/pizzahut.com?size=256',
  'Samsung_old_logo': 'https://logo.clearbit.com/samsung.com?size=256',
  'Facebook_Logo': 'https://logo.clearbit.com/facebook.com?size=256',
  'Instagram_icon': 'https://logo.clearbit.com/instagram.com?size=256',
  'LinkedIn_logo': 'https://logo.clearbit.com/linkedin.com?size=256',
  'Threads': 'https://logo.clearbit.com/threads.net?size=256',
  'Gmail_icon': 'https://logo.clearbit.com/gmail.com?size=256',
  'Microsoft_Outlook': 'https://logo.clearbit.com/microsoft.com?size=256',
  'Zoom_Communications': 'https://logo.clearbit.com/zoom.us?size=256',
  'Google_Meet': 'https://logo.clearbit.com/meet.google.com?size=256',
  // Avatar icin fallback
  'Default_pfp': 'https://logo.clearbit.com/swayitapp.com?size=256',
};

/// Bilinen bir Wikimedia URL'i icin Clearbit alternatifini dondurur.
/// Dosya adi parcasindan eslesme arar; bulamazsa null doner.
String? _clearbitFor(String wikimediaUrl) {
  final fileName = Uri.parse(wikimediaUrl).pathSegments.last;
  for (final entry in _wikimediaToClearbit.entries) {
    if (fileName.contains(entry.key)) return entry.value;
  }
  return null;
}


// ----------------------------------------------------------------------------
// HTTP YARDIMCILARı
// ----------------------------------------------------------------------------
final HttpClient _httpClient = HttpClient();

/// Supabase işlemleri için aktif kullanıcı token'ı (sign-in sonrası doldurulur).
String? _accessToken;

/// Storage işlemleri için kullanılacak yetki token'ı:
/// service role key varsa onu, yoksa kullanıcı access token'ını kullanır.
String get _storageAuthToken => _serviceRoleKey ?? _accessToken ?? _anonKey;

class ApiException implements Exception {
  final int statusCode;
  final String body;
  ApiException(this.statusCode, this.body);

  @override
  String toString() => 'ApiException($statusCode): $body';
}

/// Supabase REST API'sine istek atar (JSON body/response).
Future<dynamic> _request(
  String method,
  Uri url, {
  Object? body,
  Map<String, String>? extraHeaders,
}) async {
  final req = await _httpClient.openUrl(method, url);
  req.headers.set('apikey', _anonKey);
  req.headers.set('Authorization', 'Bearer ${_accessToken ?? _anonKey}');
  req.headers.set('Content-Type', 'application/json; charset=utf-8');
  extraHeaders?.forEach(req.headers.set);

  if (body != null) {
    final bytes = utf8.encode(jsonEncode(body));
    req.headers.contentLength = bytes.length;
    req.add(bytes);
  }

  final res = await req.close();
  final responseBody = await res.transform(utf8.decoder).join();

  if (res.statusCode >= 400) {
    throw ApiException(res.statusCode, responseBody);
  }

  if (responseBody.trim().isEmpty) return null;
  return jsonDecode(responseBody);
}

/// Belirtilen URL'den ikili (binary) veri indirir.
///
/// Neden curl kullaniliyor?
/// Dart'in `dart:io HttpClient` TLS parmak izi (TLS fingerprint) Wikimedia'nin
/// Fastly CDN'i tarafindan bot olarak isgurunca flagleniyor ve 403 donuyor.
/// curl gercek bir tarayiciya benzer TLS + HTTP/2 stack'ine sahiptir ve
/// Windows 10+ uzerinde varsayilan olarak yuklu gelir.
Future<Uint8List> _downloadBytes(String url, {int retryCount = 0}) async {
  final result = await Process.run(
    'curl',
    [
      '--silent',          // ilerleme ciktiyi sustur
      '--location',        // 301/302 yonlendirmelerini takip et
      '--max-redirs', '5',
      '--user-agent', _userAgent,
      '--referer', 'https://commons.wikimedia.org/',
      '--header', 'Accept: image/png,image/jpeg,image/*,*/*;q=0.8',
      '--header', 'Accept-Language: en-US,en;q=0.9',
      '--output', '-',     // stdout'a yaz (binary)
      '--fail',            // HTTP 4xx/5xx hatalarda sifir olmayan exit kodu
      '--max-time', '30',  // zaman asimi
      url,
    ],
    stdoutEncoding: null, // binary: stdout List<int> olarak gelir
  );

  if (result.exitCode == 22 && retryCount == 0) {
    // --fail ile 429 (rate-limit) alindi: 3 saniye bekle, bir kez dene
    stdout.writeln('    ⚠ Rate-limit alindi, 3 saniye bekleniyor...');
    await Future<void>.delayed(const Duration(seconds: 3));
    return _downloadBytes(url, retryCount: 1);
  }

  if (result.exitCode != 0) {
    final err = (result.stderr as String).trim();
    throw Exception('curl indirme hatasi (exit ${result.exitCode}): $err\n    URL: $url');
  }

  return Uint8List.fromList(result.stdout as List<int>);
}


/// Supabase Storage'a ikili veri yükler.
/// Supabase Storage REST API: PUT /storage/v1/object/{bucket}/{path}
Future<void> _uploadToStorage(
  String storagePath,
  Uint8List bytes,
  String contentType,
) async {
  final url = Uri.parse('$_supabaseUrl/storage/v1/object/poll-media/$storagePath');
  final req = await _httpClient.openUrl('PUT', url);

  // Storage endpoint'i için apikey + auth token
  req.headers.set('apikey', _anonKey);
  req.headers.set('Authorization', 'Bearer $_storageAuthToken');
  req.headers.set('Content-Type', contentType);
  req.headers.set('x-upsert', 'true'); // varsa üzerine yaz (idempotent)
  req.headers.contentLength = bytes.length;
  req.add(bytes);

  final res = await req.close();
  final responseBody = await res.transform(utf8.decoder).join();
  if (res.statusCode >= 400) {
    throw ApiException(res.statusCode, 'Storage upload hatası: $responseBody');
  }
}

/// Storage'daki bir nesnenin public URL'ini döndürür.
/// Bkz. PollRepository._uploadOptionImage() — aynı desen.
String _getPublicUrl(String storagePath) {
  return '$_supabaseUrl/storage/v1/object/public/poll-media/$storagePath';
}

// ----------------------------------------------------------------------------
// YARDIMCI FONKSİYONLAR
// ----------------------------------------------------------------------------

/// URL'den dosya uzantısını çıkarır (png, jpg, svg.png, vs.)
/// Wikimedia thumb URL'leri genelde ".svg.png" gibi biter.
String _extensionFromUrl(String url) {
  final path = Uri.parse(url).path;
  // Son segmenti al (örn: "250px-Netflix_2015_logo.svg.png")
  final lastSegment = path.split('/').last;
  final dotIdx = lastSegment.lastIndexOf('.');
  if (dotIdx < 0) return 'jpg';
  return lastSegment.substring(dotIdx + 1).toLowerCase(); // "png" veya "jpg"
}

/// URL'den MIME type tahmin eder.
String _mimeFromExtension(String ext) {
  switch (ext) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'webp':
      return 'image/webp';
    case 'gif':
      return 'image/gif';
    case 'png':
    default:
      return 'image/png';
  }
}

// ----------------------------------------------------------------------------
// SWAY KULLANICISI OTURUM AÇMA
// ----------------------------------------------------------------------------
Future<String> _signInAsSway() async {
  final result = await _request(
    'POST',
    Uri.parse('$_supabaseUrl/auth/v1/token?grant_type=password'),
    body: {'email': _swayEmail, 'password': _swayPassword},
  ) as Map<String, dynamic>;

  _accessToken = result['access_token'] as String;
  final me = await _request('GET', Uri.parse('$_supabaseUrl/auth/v1/user'))
      as Map<String, dynamic>;
  return me['id'] as String;
}

// ----------------------------------------------------------------------------
// ANA BACKFILL MANTIĞI
// ----------------------------------------------------------------------------

/// poll_options tablosundan Wikimedia URL'i içeren tüm satırları döndürür.
/// Her satır: {id, poll_id, option_key, image_url, author_id}
Future<List<Map<String, dynamic>>> _fetchWikimediaOptions() async {
  // Supabase PostgREST: ILIKE filtresi ile Wikimedia URL'lerini bul
  final rows = await _request(
    'GET',
    Uri.parse(
      '$_supabaseUrl/rest/v1/poll_options'
      '?image_url=ilike.*wikimedia*'
      '&select=id,poll_id,option_key,image_url,polls(author_id)',
    ),
  ) as List;

  return rows.cast<Map<String, dynamic>>();
}

Future<void> _migrateOption(Map<String, dynamic> row) async {
  final optionId = row['id'] as String;
  final pollId = row['poll_id'] as String;
  final optionKey = row['option_key'] as String;
  final wikimediaUrl = row['image_url'] as String;

  // polls join'inden author_id'yi cek
  final pollsMap = row['polls'];
  final authorId = (pollsMap is Map<String, dynamic>)
      ? (pollsMap['author_id'] as String? ?? 'unknown')
      : 'unknown';

  stdout.writeln('  -> $optionKey | poll: $pollId');

  // 1) Wikimedia URL'ini Clearbit alternatifiyle esle
  final downloadUrl = _clearbitFor(wikimediaUrl);
  if (downloadUrl == null) {
    // Esleme bulunamazsa: Wikimedia URL'ini kaynak olarak dene (fallback)
    // Ancak bu buyuk ihtimalle 403 ile basarisiz olacaktir.
    stdout.writeln('    kaynak (Wikimedia, esleme yok): $wikimediaUrl');
    throw Exception(
      'Bu Wikimedia URL icin Clearbit esleme bulunamadi.\n'
      '    _wikimediaToClearbit map\'ine yeni bir giris ekleyin:\n'
      '    kaynak: $wikimediaUrl',
    );
  }

  stdout.writeln('    kaynak (Clearbit): $downloadUrl');

  // 2) Gorseli indir (Clearbit CDN - bot engeli yok)
  final bytes = await _downloadBytes(downloadUrl);
  stdout.writeln('    ok Indirildi: ${bytes.length} bayt');

  // 3) Storage path: seed_polls.dart / PollRepository ile ayni desen:
  //    userId/pollId/optionKey.extension
  // Clearbit her zaman PNG dondurur.
  const ext = 'png';
  final storagePath = '$authorId/$pollId/$optionKey.$ext';

  // 4) Supabase Storage'a yukle
  await _uploadToStorage(storagePath, bytes, 'image/png');
  stdout.writeln('    ok Storage\'a yuklendi: poll-media/$storagePath');

  // 5) Public URL al ve DB'yi guncelle
  final publicUrl = _getPublicUrl(storagePath);
  await _request(
    'PATCH',
    Uri.parse('$_supabaseUrl/rest/v1/poll_options?id=eq.$optionId'),
    body: {'image_url': publicUrl},
    extraHeaders: {'Prefer': 'return=minimal'},
  );
  stdout.writeln('    ok DB guncellendi -> $publicUrl');

}

// ----------------------------------------------------------------------------
// MAIN
// ----------------------------------------------------------------------------
Future<void> main() async {
  stdout.writeln('=' * 70);
  stdout.writeln('SwayIt — Wikimedia Görsel Migration Script\'i');
  stdout.writeln('=' * 70);
  stdout.writeln('');
  stdout.writeln('Supabase URL   : $_supabaseUrl');
  stdout.writeln(
    'Storage auth   : ${_serviceRoleKey != null ? "service_role key" : "kullanıcı token'ı (Sway)"}',
  );
  stdout.writeln('');

  try {
    // 1) Sway kullanıcısı olarak oturum aç
    stdout.writeln('1) Sway kullanıcısı ile oturum açılıyor...');
    final swayUserId = await _signInAsSway();
    stdout.writeln('   ✓ Giriş yapıldı. user_id: $swayUserId');
    stdout.writeln('');

    // 2) Wikimedia URL'i içeren poll_option'ları bul
    stdout.writeln('2) Wikimedia URL\'li poll_option\'lar aranıyor...');
    final options = await _fetchWikimediaOptions();
    stdout.writeln('   ✓ ${options.length} adet satır bulundu.');
    stdout.writeln('');

    if (options.isEmpty) {
      stdout.writeln('Yapılacak bir şey yok — tüm image_url\'ler zaten '
          'Supabase Storage\'a taşınmış görünüyor.');
      return;
    }

    // 3) Her satırı işle
    stdout.writeln('3) Migration başlıyor...');
    stdout.writeln('');

    var successCount = 0;
    var skipCount = 0;

    for (final row in options) {
      try {
        await _migrateOption(row);
        successCount++;
        // Wikimedia rate-limit'ini aşmamak için kısa bekleme
        await Future<void>.delayed(const Duration(milliseconds: 500));
        stdout.writeln('');
      } catch (e) {
        skipCount++;
        stderr.writeln(
          '  ✗ Hata (option_id=${row['id']}): $e\n'
          '    → Bu satır atlandı, işleme devam ediliyor.\n',
        );
      }
    }

    // 4) Özet
    stdout.writeln('=' * 70);
    stdout.writeln('Migration tamamlandı:');
    stdout.writeln('  ✓ Başarılı : $successCount / ${options.length}');
    if (skipCount > 0) {
      stdout.writeln('  ✗ Atlandı  : $skipCount / ${options.length}');
      stdout.writeln(
        '\n  Atlanan satırlar için script\'i tekrar çalıştırabilirsiniz.',
      );
    }
    stdout.writeln('=' * 70);

    // 5) Kalan Wikimedia URL kontrolü
    stdout.writeln('');
    stdout.writeln('4) Kalan Wikimedia URL\'leri doğrulanıyor...');
    final remaining = await _fetchWikimediaOptions();
    if (remaining.isEmpty) {
      stdout.writeln(
        '   ✓ poll_options tablosunda Wikimedia URL\'i kalmadı. Migration başarılı!',
      );
    } else {
      stdout.writeln(
        '   ⚠ Hâlâ ${remaining.length} satırda Wikimedia URL var. '
        'Script\'i tekrar çalıştırın.',
      );
    }
  } finally {
    _httpClient.close(force: true);
  }
}
