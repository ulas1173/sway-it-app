class PollOption {
  final String id;
  final String optionKey; // 'A' | 'B' | 'YES' | 'NO'
  final String? label;
  final String? imageUrl;

  const PollOption({
    required this.id,
    required this.optionKey,
    this.label,
    this.imageUrl,
  });

  factory PollOption.fromJson(Map<String, dynamic> json) => PollOption(
        id: json['id'] as String,
        optionKey: json['option_key'] as String,
        label: json['label'] as String?,
        imageUrl: json['image_url'] as String?,
      );
}

class Poll {
  final String id;
  final String authorId;
  final String pollType; // 'ab' | 'single'
  final String question;
  final String categoryId;
  final bool isAnonymous;
  final DateTime closesAt;
  final DateTime? closedAt;
  final DateTime createdAt;
  final String? authorUsername;
  final List<PollOption> options;

  /// Bu kullanicinin bu ankete daha once oy verip vermedigi. Varsayilan
  /// olarak false'tur; sadece swipe (Sway) akisinda, kullanici zaten
  /// oylanmis bir ankete Kesfet/Takip gridinden dokundugunda true olarak
  /// isaretlenir - boylece kart, oylama butonlari yerine sonuc cubuklarini
  /// gosterir (bkz. fetchCategoryScopedSwipeFeed).
  final bool isVoted;

  /// isVoted true ise, kullanicinin sectigi secenegin id'si (hangi cubugun
  /// "senin secimin" oldugunu vurgulamak icin kullanilir).
  final String? votedOptionId;

  /// Bu kullanici bu anketi favorilerine eklemis mi? Kart olusturulurken
  /// (veya swipe feed cekilirken) poll_favorites tablosundan onceden
  /// okunup buraya isaretlenir - boylece kalp butonu ekrana ilk geldiginde
  /// dogru (dolu/bos) durumda gorunur, sadece yerel/gecici bir Set'e
  /// guvenilmez.
  final bool isFavorited;

  const Poll({
    required this.id,
    required this.authorId,
    required this.pollType,
    required this.question,
    required this.categoryId,
    required this.isAnonymous,
    required this.closesAt,
    required this.closedAt,
    required this.createdAt,
    required this.options,
    this.authorUsername,
    this.isVoted = false,
    this.votedOptionId,
    this.isFavorited = false,
  });

  /// Anket sonuclanmis mi? (suresi dolmus VEYA sahibi erken kapatmis)
  bool get isConcluded => closedAt != null || DateTime.now().isAfter(closesAt);

  /// Kartta gosterilecek yazar adi: anonimse ya da bilinmiyorsa "Biri".
  String get displayAuthorName =>
      isAnonymous ? 'Anonim' : (authorUsername ?? 'Biri');

  PollOption? get optionA => _byKey('A');
  PollOption? get optionB => _byKey('B');
  PollOption? get optionYes => _byKey('YES');
  PollOption? get optionNo => _byKey('NO');

  PollOption? _byKey(String key) =>
      options.where((o) => o.optionKey == key).cast<PollOption?>().firstOrNull;

  factory Poll.fromJson(
    Map<String, dynamic> json,
    List<PollOption> options, {
    String? authorUsername,
    bool isVoted = false,
    String? votedOptionId,
    bool isFavorited = false,
  }) =>
      Poll(
        id: json['id'] as String,
        authorId: json['author_id'] as String,
        pollType: json['poll_type'] as String,
        question: json['question'] as String,
        categoryId: json['category_id'] as String,
        isAnonymous: json['is_anonymous'] as bool,
        closesAt: DateTime.parse(json['closes_at'] as String),
        closedAt: json['closed_at'] == null ? null : DateTime.parse(json['closed_at'] as String),
        createdAt: DateTime.parse(json['created_at'] as String),
        authorUsername: authorUsername,
        options: options,
        isVoted: isVoted,
        votedOptionId: votedOptionId,
        isFavorited: isFavorited,
      );

  /// Ayni Poll'un sadece favori durumu degismis bir kopyasini uretir -
  /// kalp butonuna basildiginda yerel state'i (optimistic update) Poll
  /// nesnesinin kendisi uzerinden tutmak icin kullanilir.
  Poll copyWithFavorited(bool favorited) => Poll(
        id: id,
        authorId: authorId,
        pollType: pollType,
        question: question,
        categoryId: categoryId,
        isAnonymous: isAnonymous,
        closesAt: closesAt,
        closedAt: closedAt,
        createdAt: createdAt,
        options: options,
        authorUsername: authorUsername,
        isVoted: isVoted,
        votedOptionId: votedOptionId,
        isFavorited: favorited,
      );

  /// Ayni Poll'un sadece oy bilgisi (isVoted/votedOptionId) degismis bir
  /// kopyasini uretir - Profil sekmelerindeki "Swaylediklerim" onizlemesi,
  /// hangi secenegin secildigini PollResultBars'a (feed'deki AYNI bilesen)
  /// bildirmek icin kullanir.
  Poll copyWithVote({required bool isVoted, String? votedOptionId}) => Poll(
        id: id,
        authorId: authorId,
        pollType: pollType,
        question: question,
        categoryId: categoryId,
        isAnonymous: isAnonymous,
        closesAt: closesAt,
        closedAt: closedAt,
        createdAt: createdAt,
        options: options,
        authorUsername: authorUsername,
        isVoted: isVoted,
        votedOptionId: votedOptionId,
        isFavorited: isFavorited,
      );
}

/// "2dk", "3sa", "1g" gibi kisa goreli zaman metni uretir.
String formatRelativeTime(DateTime dateTime) {
  final diff = DateTime.now().difference(dateTime);
  if (diff.inMinutes < 1) return 'şimdi';
  if (diff.inMinutes < 60) return '${diff.inMinutes}dk';
  if (diff.inHours < 24) return '${diff.inHours}sa';
  return '${diff.inDays}g';
}

extension FirstOrNullX<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
