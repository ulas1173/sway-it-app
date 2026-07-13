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
  final List<PollOption> options;

  const Poll({
    required this.id,
    required this.authorId,
    required this.pollType,
    required this.question,
    required this.categoryId,
    required this.isAnonymous,
    required this.closesAt,
    required this.closedAt,
    required this.options,
  });

  /// Anket sonuclanmis mi? (suresi dolmus VEYA sahibi erken kapatmis)
  bool get isConcluded => closedAt != null || DateTime.now().isAfter(closesAt);

  PollOption? get optionA => _byKey('A');
  PollOption? get optionB => _byKey('B');
  PollOption? get optionYes => _byKey('YES');
  PollOption? get optionNo => _byKey('NO');

  PollOption? _byKey(String key) =>
      options.where((o) => o.optionKey == key).cast<PollOption?>().firstOrNull;

  factory Poll.fromJson(Map<String, dynamic> json, List<PollOption> options) => Poll(
        id: json['id'] as String,
        authorId: json['author_id'] as String,
        pollType: json['poll_type'] as String,
        question: json['question'] as String,
        categoryId: json['category_id'] as String,
        isAnonymous: json['is_anonymous'] as bool,
        closesAt: DateTime.parse(json['closes_at'] as String),
        closedAt: json['closed_at'] == null ? null : DateTime.parse(json['closed_at'] as String),
        options: options,
      );
}

extension FirstOrNullX<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
