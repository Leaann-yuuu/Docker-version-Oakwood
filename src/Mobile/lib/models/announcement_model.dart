class AnnouncementModel {
  final int id;
  final String title;
  final String message;
  final String priority; // info | warning | urgent
  final String createdAt;
  final String? expiresAt;

  const AnnouncementModel({
    required this.id,
    required this.title,
    required this.message,
    required this.priority,
    required this.createdAt,
    this.expiresAt,
  });

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    return AnnouncementModel(
      id: (json['announcement_id'] as num?)?.toInt() ?? 0,
      title: (json['title'] as String? ?? '').trim(),
      message: (json['message'] as String? ?? '').trim(),
      priority: ((json['priority'] as String?) ?? 'info').toLowerCase(),
      createdAt: json['created_at'] as String? ?? '',
      expiresAt: json['expires_at'] as String?,
    );
  }
}
