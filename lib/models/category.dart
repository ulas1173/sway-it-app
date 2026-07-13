class AppCategory {
  final String id;
  final String slug;
  final String name;

  const AppCategory({required this.id, required this.slug, required this.name});

  factory AppCategory.fromJson(Map<String, dynamic> json) => AppCategory(
        id: json['id'] as String,
        slug: json['slug'] as String,
        name: json['name'] as String,
      );
}
