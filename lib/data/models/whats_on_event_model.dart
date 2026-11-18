import 'package:flutter/foundation.dart';

@immutable
class WhatsOnEvent {
  final int id;
  final String title;
  final String subtitle;
  final String description;
  final String imageUrl;
  final String dateFormatted;
  final String timeFormatted;
  final int? branchId;
  final String? venueName;
  final String category;
  final bool isFeatured;
  final DateTime? eventDate;

  const WhatsOnEvent({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.imageUrl,
    required this.dateFormatted,
    this.timeFormatted = '',
    this.branchId,
    this.venueName,
    this.category = 'Events',
    this.isFeatured = false,
    this.eventDate,
  });

  factory WhatsOnEvent.fromJson(Map<String, dynamic> json) {
    final rawDate = json['event_date'] ?? json['created_at'];
    final parsedDate = rawDate != null
        ? DateTime.tryParse(rawDate.toString())?.toLocal()
        : null;

    final rawCategory = json['category']?.toString().trim();
    final resolvedCategory = (rawCategory != null && rawCategory.isNotEmpty)
        ? rawCategory
        : 'Events';

    final explicitDate =
        (json['date_formatted'] as String?) ?? (json['date'] as String?);
    final explicitTime =
        (json['time_formatted'] as String?) ?? (json['time'] as String?);

    return WhatsOnEvent(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      description: (json['description'] as String?) ??
          (json['content'] as String?) ??
          '',
      imageUrl:
          (json['image_url'] as String?) ?? (json['imageUrl'] as String?) ?? '',
      dateFormatted: (explicitDate != null && explicitDate.isNotEmpty)
          ? explicitDate
          : _formatDate(parsedDate),
      timeFormatted: (explicitTime != null && explicitTime.isNotEmpty)
          ? explicitTime
          : _formatTime(parsedDate),
      branchId: json['branch_id'] is int
          ? json['branch_id'] as int
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      venueName: json['venue_name'] as String?,
      category: resolvedCategory,
      isFeatured: (json['is_featured'] as bool?) ??
          (json['is_premium'] as bool?) ??
          false,
      eventDate: parsedDate,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'description': description,
        'image_url': imageUrl,
        'date_formatted': dateFormatted,
        'time_formatted': timeFormatted,
        'branch_id': branchId,
        'venue_name': venueName,
        'category': category,
        'is_featured': isFeatured,
        'event_date': eventDate?.toIso8601String(),
      };

  static String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  static String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
