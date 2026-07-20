class Profile {
  final String id;
  final String username;
  final String? avatarUrl;
  final bool hideFavorites;

  const Profile({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.hideFavorites = false,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        username: json['username'] as String,
        avatarUrl: json['avatar_url'] as String?,
        hideFavorites: json['hide_favorites'] as bool? ?? false,
      );

  /// Gecmis aramalari yerel diskte (SharedPreferences) JSON olarak
  /// saklamak icin - bkz. recent_search_repository.dart.
  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'avatar_url': avatarUrl,
        'hide_favorites': hideFavorites,
      };
}
