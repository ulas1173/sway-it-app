// ============================================================================
// scripts/seed_polls.dart
// Sway Up - Test/Seed Scripti
//
// Bu script, Supabase veritabanina test amacli 20 adet A/B anketi ekler.
// Tum anketler "Sway" adinda tek bir test kullanicisi tarafindan olusturulur
// (kullanici yoksa otomatik olarak yaratilir, varsa mevcut olan kullanilir).
//
// Konu basligi: teknoloji, yasam ve populer kulturde en cok "kararsiz
// kalinan" ikilemler (Netflix mi YouTube mu?, iOS mu Android mi? vb.)
//
// ----------------------------------------------------------------------------
// CALISTIRMA
// ----------------------------------------------------------------------------
//   dart run scripts/seed_polls.dart
//
// Bu script tamamen bagimsizdir (dart:io + dart:convert disinda hicbir
// paket gerektirmez) ve Supabase Auth + REST API'lerini dogrudan HTTP
// istekleriyle kullanir.
//
// ----------------------------------------------------------------------------
// SUPABASE BAGLANTI AYARLARI
// ----------------------------------------------------------------------------
// Bu script, uygulamanin kendisinin de kullandigi ANON (publishable) anahtari
// kullanir - service_role gibi gizli bir anahtara ihtiyaci YOKTUR. "Sway"
// kullanicisi olarak gercek bir Supabase Auth oturumu acar (sign up/sign in)
// ve tum ekleme islemlerini bu kullanicinin kendi oturumuyla (RLS'e uygun
// sekilde, auth.uid() = author_id kontrolunu gecerek) yapar.
//
// Asagidaki iki sabit varsayilan olarak projenizin gercek URL/anon key
// degerleriyle doldurulmustur. Farkli bir Supabase projesi kullanmak
// isterseniz ortam degiskeni tanimlayabilirsiniz (tanimlanirsa sabitlerin
// onune gecer):
//
//   Windows PowerShell:
//     $env:SUPABASE_URL = "https://xxxx.supabase.co"
//     $env:SUPABASE_ANON_KEY = "sb_publishable_..."
//     dart run scripts/seed_polls.dart
// ============================================================================

import 'dart:convert';
import 'dart:io';

/// Proje baglanti bilgileri (ortam degiskeni tanimlanmamissa bu sabitler
/// kullanilir). Anon/publishable anahtar herkese acik oldugu icin kodda
/// sabit olarak tutulmasi guvenlidir (service_role farkli olarak GIZLI
/// tutulmalidir ve bu script'te hic kullanilmaz).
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

// ----------------------------------------------------------------------------
// 1) SWAY TEST PROFILI
// ----------------------------------------------------------------------------
const String _swayUsername = 'Sway';
const String _swayEmail = 'sway.seed.bot@swayitapp.local';
const String _swayPassword = 'Sway!SeedBot#2026';
const String _swayAvatarUrl =
    'https://upload.wikimedia.org/wikipedia/commons/thumb/a/ac/Default_pfp.jpg/250px-Default_pfp.jpg';

// ----------------------------------------------------------------------------
// 2) ANKET MODELI
// ----------------------------------------------------------------------------
class SeedPoll {
  final String question;
  final String categorySlug; // public.categories.slug ile eslesir
  final String optionALabel;
  final String optionAImageUrl;
  final String optionBLabel;
  final String optionBImageUrl;

  const SeedPoll({
    required this.question,
    required this.categorySlug,
    required this.optionALabel,
    required this.optionAImageUrl,
    required this.optionBLabel,
    required this.optionBImageUrl,
  });
}

// ----------------------------------------------------------------------------
// 3) 20 ANKET - teknoloji, yasam ve populer kulturde en cok kararsiz
// kalinan ikilemler. Gorseller Wikimedia Commons'tan sabit .png/.jpg
// uzantili, calisan thumbnail linkleridir.
// ----------------------------------------------------------------------------
final List<SeedPoll> _seedPolls = [
  const SeedPoll(
    question: 'Akşamları dizi/film keyfi: Netflix mi YouTube mu?',
    categorySlug: 'elektronik',
    optionALabel: 'Netflix',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/08/Netflix_2015_logo.svg/250px-Netflix_2015_logo.svg.png',
    optionBLabel: 'YouTube',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/09/YouTube_full-color_icon_%282017%29.svg/250px-YouTube_full-color_icon_%282017%29.svg.png',
  ),
  const SeedPoll(
    question: 'Telefon işletim sistemi: iOS mu Android mi?',
    categorySlug: 'elektronik',
    optionALabel: 'iOS',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fa/Apple_logo_black.svg/250px-Apple_logo_black.svg.png',
    optionBLabel: 'Android',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d7/Android_robot.svg/250px-Android_robot.svg.png',
  ),
  const SeedPoll(
    question: 'Müzik akışı (streaming): Spotify mı Apple Music mi?',
    categorySlug: 'elektronik',
    optionALabel: 'Spotify',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/1/19/Spotify_logo_without_text.svg/250px-Spotify_logo_without_text.svg.png',
    optionBLabel: 'Apple Music',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/5/5f/Apple_Music_icon.svg/250px-Apple_Music_icon.svg.png',
  ),
  const SeedPoll(
    question: 'Mesajlaşma uygulaması: WhatsApp mı Telegram mı?',
    categorySlug: 'elektronik',
    optionALabel: 'WhatsApp',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6b/WhatsApp.svg/250px-WhatsApp.svg.png',
    optionBLabel: 'Telegram',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/82/Telegram_logo.svg/250px-Telegram_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Konsol tercihi: PlayStation mı Xbox mu?',
    categorySlug: 'elektronik',
    optionALabel: 'PlayStation',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/00/PlayStation_logo.svg/250px-PlayStation_logo.svg.png',
    optionBLabel: 'Xbox',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f9/Xbox_one_logo.svg/250px-Xbox_one_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Kola savaşı: Coca-Cola mı Pepsi mi?',
    categorySlug: 'yemek',
    optionALabel: 'Coca-Cola',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/ce/Coca-Cola_logo.svg/250px-Coca-Cola_logo.svg.png',
    optionBLabel: 'Pepsi',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0f/Pepsi_logo_2014.svg/250px-Pepsi_logo_2014.svg.png',
  ),
  const SeedPoll(
    question: 'Fast food: McDonald\'s mı Burger King mı?',
    categorySlug: 'yemek',
    optionALabel: 'McDonald\'s',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/36/McDonald%27s_Golden_Arches.svg/250px-McDonald%27s_Golden_Arches.svg.png',
    optionBLabel: 'Burger King',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/cc/Burger_King_2020.svg/250px-Burger_King_2020.svg.png',
  ),
  const SeedPoll(
    question: 'Sinematik evren: Marvel mı DC mi?',
    categorySlug: 'diger',
    optionALabel: 'Marvel',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b9/Marvel_Logo.svg/250px-Marvel_Logo.svg.png',
    optionBLabel: 'DC',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/3d/DC_Comics_logo.svg/250px-DC_Comics_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Spor giyim markası: Nike mı Adidas mı?',
    categorySlug: 'giyim',
    optionALabel: 'Nike',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a6/Logo_NIKE.svg/250px-Logo_NIKE.svg.png',
    optionBLabel: 'Adidas',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/2/20/Adidas_Logo.svg/250px-Adidas_Logo.svg.png',
  ),
  const SeedPoll(
    question: 'İnternet tarayıcısı: Chrome mu Firefox mu?',
    categorySlug: 'elektronik',
    optionALabel: 'Chrome',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e1/Google_Chrome_icon_%28February_2022%29.svg/250px-Google_Chrome_icon_%28February_2022%29.svg.png',
    optionBLabel: 'Firefox',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a0/Firefox_logo%2C_2019.svg/250px-Firefox_logo%2C_2019.svg.png',
  ),
  const SeedPoll(
    question: 'Bilgisayar işletim sistemi: Windows mu macOS mu?',
    categorySlug: 'elektronik',
    optionALabel: 'Windows',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Windows_logo_-_2021.svg/250px-Windows_logo_-_2021.svg.png',
    optionBLabel: 'macOS',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fa/Apple_logo_black.svg/250px-Apple_logo_black.svg.png',
  ),
  const SeedPoll(
    question: 'Tatil planı yaparken: Airbnb mı Booking.com mu?',
    categorySlug: 'yasam',
    optionALabel: 'Airbnb',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/6/69/Airbnb_Logo_B%C3%A9lo.svg/250px-Airbnb_Logo_B%C3%A9lo.svg.png',
    optionBLabel: 'Booking.com',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/be/Booking.com_logo.svg/250px-Booking.com_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Ulaşım uygulaması: Uber mı Lyft mı?',
    categorySlug: 'yasam',
    optionALabel: 'Uber',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/5/58/Uber_logo_2018.svg/250px-Uber_logo_2018.svg.png',
    optionBLabel: 'Lyft',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a0/Lyft_logo.svg/250px-Lyft_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Online ödeme: PayPal mı Mastercard mı?',
    categorySlug: 'diger',
    optionALabel: 'PayPal',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/39/PayPal_logo.svg/250px-PayPal_logo.svg.png',
    optionBLabel: 'Mastercard',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2a/Mastercard-logo.svg/250px-Mastercard-logo.svg.png',
  ),
  const SeedPoll(
    question: 'Fast food 2: KFC mi Pizza Hut mu?',
    categorySlug: 'yemek',
    optionALabel: 'KFC',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/bf/KFC_logo.svg/250px-KFC_logo.svg.png',
    optionBLabel: 'Pizza Hut',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d2/Pizza_Hut_logo.svg/250px-Pizza_Hut_logo.svg.png',
  ),
  const SeedPoll(
    question: 'Telefon markası: Samsung mı Apple mı?',
    categorySlug: 'elektronik',
    optionALabel: 'Samsung',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/6/61/Samsung_old_logo_before_year_2015.svg/250px-Samsung_old_logo_before_year_2015.svg.png',
    optionBLabel: 'Apple',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fa/Apple_logo_black.svg/250px-Apple_logo_black.svg.png',
  ),
  const SeedPoll(
    question: 'Sosyal medya: Facebook mı Instagram mı?',
    categorySlug: 'yasam',
    optionALabel: 'Facebook',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/0/05/Facebook_Logo_%282019%29.png/250px-Facebook_Logo_%282019%29.png',
    optionBLabel: 'Instagram',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a5/Instagram_icon.png/250px-Instagram_icon.png',
  ),
  const SeedPoll(
    question: 'Gündem paylaşımı için: LinkedIn mi Threads mı?',
    categorySlug: 'yasam',
    optionALabel: 'LinkedIn',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/c/ca/LinkedIn_logo_initials.png/250px-LinkedIn_logo_initials.png',
    optionBLabel: 'Threads',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9d/Threads_%28app%29_logo.svg/250px-Threads_%28app%29_logo.svg.png',
  ),
  const SeedPoll(
    question: 'E-posta servisi: Gmail mi Outlook mu?',
    categorySlug: 'elektronik',
    optionALabel: 'Gmail',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7e/Gmail_icon_%282020%29.svg/250px-Gmail_icon_%282020%29.svg.png',
    optionBLabel: 'Outlook',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/Microsoft_Outlook_logo_%282024%E2%80%932025%29.svg/250px-Microsoft_Outlook_logo_%282024%E2%80%932025%29.svg.png',
  ),
  const SeedPoll(
    question: 'Görüntülü görüşme: Zoom mu Google Meet mi?',
    categorySlug: 'elektronik',
    optionALabel: 'Zoom',
    optionAImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7b/Zoom_Communications_Logo.svg/250px-Zoom_Communications_Logo.svg.png',
    optionBLabel: 'Google Meet',
    optionBImageUrl:
        'https://upload.wikimedia.org/wikipedia/commons/thumb/9/9b/Google_Meet_icon_%282020%29.svg/250px-Google_Meet_icon_%282020%29.svg.png',
  ),
];

// ----------------------------------------------------------------------------
// 4) HTTP YARDIMCILARI (Supabase Auth + REST API)
// ----------------------------------------------------------------------------
final HttpClient _httpClient = HttpClient();

/// Kullanici oturum acinca doldurulur; REST istekleri icin Authorization
/// header'inda kullanilir (boylece auth.uid() dogru kullaniciyi gosterir).
String? _accessToken;

class ApiException implements Exception {
  final int statusCode;
  final String body;
  ApiException(this.statusCode, this.body);

  /// Supabase Auth hatalarinda govde genelde {"error_code": "...", ...} icerir.
  String get errorCode {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        return (decoded['error_code'] ?? decoded['code'] ?? '').toString();
      }
    } catch (_) {/* govde json degilse yut */}
    return '';
  }

  @override
  String toString() => 'ApiException($statusCode): $body';
}

Future<dynamic> _request(
  String method,
  Uri url, {
  Object? body,
  Map<String, String>? extraHeaders,
}) async {
  final req = await _httpClient.openUrl(method, url);
  req.headers.set('apikey', _anonKey);
  req.headers.set(
    'Authorization',
    'Bearer ${_accessToken ?? _anonKey}',
  );
  // charset=utf-8 acikca belirtilmezse HttpClientRequest.write() varsayilan
  // olarak Latin-1 kullanir; Turkce karakterler (ş, ı, ğ, ü, ö, İ) bu
  // kodlamanin disinda kaldigi icin "Contains invalid characters" hatasi
  // firlatir. Bu yuzden govdeyi kendimiz UTF-8 byte'larina cevirip yaziyoruz.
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

// ----------------------------------------------------------------------------
// 5) SWAY TEST KULLANICISI - GERÇEK AUTH OTURUMU (sign in / sign up)
// ----------------------------------------------------------------------------
Future<void> _signInAsSway() async {
  final result = await _request(
    'POST',
    Uri.parse('$_supabaseUrl/auth/v1/token?grant_type=password'),
    body: {'email': _swayEmail, 'password': _swayPassword},
  ) as Map<String, dynamic>;

  _accessToken = result['access_token'] as String;
}

Future<void> _signUpAsSway() async {
  final result = await _request(
    'POST',
    Uri.parse('$_supabaseUrl/auth/v1/signup'),
    body: {
      'email': _swayEmail,
      'password': _swayPassword,
      'data': {'username': _swayUsername},
    },
  ) as Map<String, dynamic>;

  final token = result['access_token'] as String?;
  if (token == null) {
    stderr.writeln(
      '"Sway" hesabı oluşturuldu ama e-posta doğrulaması bekleniyor.\n'
      'Supabase Dashboard > Authentication > Providers > Email bölümünden '
      '"Confirm email" seçeneğini kapatın (test/seed amaçlı projelerde '
      'yaygın bir ayardır) ya da Authentication > Users kısmından '
      '"$_swayEmail" kullanıcısını elle onaylayın, ardından bu scripti '
      'tekrar çalıştırın.',
    );
    exit(1);
  }
  _accessToken = token;
}

Future<String> _ensureSwaySession() async {
  try {
    await _signInAsSway();
  } on ApiException catch (e) {
    if (e.errorCode == 'email_not_confirmed') {
      stderr.writeln(
        '"Sway" hesabı zaten var ama e-postası onaylı değil.\n'
        'Supabase Dashboard > Authentication > Users kısmından '
        '"$_swayEmail" kullanıcısını elle onaylayın ya da '
        'Authentication > Providers > Email > "Confirm email" ayarını '
        'kapatıp tekrar deneyin.',
      );
      exit(1);
    }
    // Kullanıcı henüz yoksa (invalid_credentials) kayıt ol.
    await _signUpAsSway();
  }

  final me = await _request(
    'GET',
    Uri.parse('$_supabaseUrl/auth/v1/user'),
  ) as Map<String, dynamic>;
  final userId = me['id'] as String;

  final profileRows = await _request(
    'GET',
    Uri.parse('$_supabaseUrl/rest/v1/profiles?id=eq.$userId&select=avatar_url'),
  ) as List;

  final avatarUrl = profileRows.isNotEmpty
      ? (profileRows.first as Map<String, dynamic>)['avatar_url'] as String?
      : null;

  if (avatarUrl == null || avatarUrl.isEmpty) {
    await _request(
      'PATCH',
      Uri.parse('$_supabaseUrl/rest/v1/profiles?id=eq.$userId'),
      body: {'avatar_url': _swayAvatarUrl},
      extraHeaders: {'Prefer': 'return=minimal'},
    );
  }

  return userId;
}

// ----------------------------------------------------------------------------
// 6) KATEGORİLERİ (slug -> id) OLARAK YÜKLE
// ----------------------------------------------------------------------------
Future<Map<String, String>> _fetchCategoryIdsBySlug() async {
  final rows = await _request(
    'GET',
    Uri.parse('$_supabaseUrl/rest/v1/categories?select=id,slug'),
  ) as List;

  return {
    for (final row in rows.cast<Map<String, dynamic>>())
      row['slug'] as String: row['id'] as String,
  };
}

// ----------------------------------------------------------------------------
// 7) YAPILANDIRMA KONTROLÜ
// ----------------------------------------------------------------------------
void _assertConfigured() {
  final missing = <String>[];
  if (_supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
  if (_anonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
  if (missing.isNotEmpty) {
    stderr.writeln(
      'HATA: ${missing.join(", ")} tanımlanmamış.\n'
      'Ortam değişkeni olarak ayarlayın ya da scripts/seed_polls.dart '
      'içindeki _fallbackSupabaseUrl / _fallbackAnonKey sabitlerini '
      'kendi Supabase projenizin bilgileriyle doldurun.',
    );
    exit(1);
  }
}

// ----------------------------------------------------------------------------
// 8) ANA AKIŞ
// ----------------------------------------------------------------------------
Future<void> main() async {
  _assertConfigured();

  try {
    stdout.writeln('"Sway" test kullanıcısı ile oturum açılıyor...');
    final swayUserId = await _ensureSwaySession();
    stdout.writeln('  ✓ Sway kullanıcı id: $swayUserId');

    stdout.writeln('Kategoriler yükleniyor...');
    final categoryIdBySlug = await _fetchCategoryIdsBySlug();
    stdout.writeln('  ✓ ${categoryIdBySlug.length} kategori bulundu.');

    stdout.writeln('${_seedPolls.length} anket Supabase\'e yazılıyor...\n');

    var successCount = 0;

    // Tek bir döngüde: her anket için polls satırı + iki poll_options
    // satırı (A/B) ekleniyor.
    for (final poll in _seedPolls) {
      final categoryId = categoryIdBySlug[poll.categorySlug];
      if (categoryId == null) {
        stderr.writeln(
          '  ✗ Kategori bulunamadı ("${poll.categorySlug}"), atlandı: '
          '${poll.question}',
        );
        continue;
      }

      try {
        // Script birden fazla kez calistirilabilir: ayni soruyu Sway zaten
        // eklemisse tekrar eklemek yerine atla (yinelenen anket olusmasin).
        final alreadyExists = await _request(
          'GET',
          Uri.parse(
            '$_supabaseUrl/rest/v1/polls'
            '?author_id=eq.$swayUserId'
            '&question=eq.${Uri.encodeQueryComponent(poll.question)}'
            '&select=id',
          ),
        ) as List;

        if (alreadyExists.isNotEmpty) {
          stdout.writeln('  • (zaten var, atlandı) ${poll.question}');
          continue;
        }

        final pollRows = await _request(
          'POST',
          Uri.parse('$_supabaseUrl/rest/v1/polls'),
          body: {
            'author_id': swayUserId,
            'poll_type': 'ab',
            'question': poll.question,
            'category_id': categoryId,
            'is_anonymous': false,
          },
          extraHeaders: {'Prefer': 'return=representation'},
        ) as List;

        final pollId = (pollRows.first as Map<String, dynamic>)['id'] as String;

        await _request(
          'POST',
          Uri.parse('$_supabaseUrl/rest/v1/poll_options'),
          body: [
            {
              'poll_id': pollId,
              'option_key': 'A',
              'label': poll.optionALabel,
              'image_url': poll.optionAImageUrl,
            },
            {
              'poll_id': pollId,
              'option_key': 'B',
              'label': poll.optionBLabel,
              'image_url': poll.optionBImageUrl,
            },
          ],
          extraHeaders: {'Prefer': 'return=minimal'},
        );

        successCount++;
        stdout.writeln('  ✓ ${poll.question}');
      } catch (e) {
        stderr.writeln('  ✗ "${poll.question}" eklenemedi: $e');
      }
    }

    stdout.writeln(
      '\nTamamlandı: $successCount / ${_seedPolls.length} anket eklendi.',
    );
  } finally {
    _httpClient.close(force: true);
  }
}
