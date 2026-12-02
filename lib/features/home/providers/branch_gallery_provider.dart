import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';

@immutable
class BranchGalleryItem {
  final int id;
  final int? branchId;
  final String title;
  final String subtitle;
  final String category;
  final String imageUrl;
  final String videoUrl;
  final int displayOrder;
  final bool isActive;

  const BranchGalleryItem({
    required this.id,
    this.branchId,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.imageUrl,
    this.videoUrl = '',
    required this.displayOrder,
    this.isActive = true,
  });

  bool get hasVideo => videoUrl.trim().isNotEmpty;

  factory BranchGalleryItem.fromJson(Map<String, dynamic> json) {
    final rawCategory = (json['category'] ?? json['tag'])?.toString().trim();
    final cleanCategory = (rawCategory != null &&
            rawCategory.isNotEmpty &&
            rawCategory.toUpperCase() != 'AMBIANCE')
        ? rawCategory.toUpperCase()
        : '';

    return BranchGalleryItem(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      branchId: json['branch_id'] is int
          ? json['branch_id'] as int
          : int.tryParse(json['branch_id']?.toString() ?? ''),
      title: (json['title'] as String?)?.trim() ?? '',
      subtitle: (json['subtitle'] as String?)?.trim() ?? '',
      category: cleanCategory,
      imageUrl: (json['image_url'] as String?)?.trim() ?? '',
      videoUrl: (json['video_url'] as String?)?.trim() ?? '',
      displayOrder: json['display_order'] is int
          ? json['display_order'] as int
          : int.tryParse(json['display_order']?.toString() ?? '1') ?? 1,
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'branch_id': branchId,
      'title': title,
      'subtitle': subtitle,
      'category': category,
      'image_url': imageUrl,
      'video_url': videoUrl,
      'display_order': displayOrder,
      'is_active': isActive,
    };
  }
}

/// Streams active gallery items for [branchId] (plus Global items where branch_id is null),
/// sorted by `display_order` ascending.
/// Emits cached items instantly on Frame 1, revalidating silently via Supabase stream.
final branchGalleryProvider =
    StreamProvider.family<List<BranchGalleryItem>, int>((ref, branchId) async* {
  final cached = ContentCacheService.getCachedGallery(branchId);
  if (cached.isNotEmpty) {
    yield cached;
  }

  try {
    final stream = Supabase.instance.client
        .from('branch_gallery')
        .stream(primaryKey: ['id'])
        .order('display_order', ascending: true)
        .map((rows) {
          final items = rows
              .map((row) => BranchGalleryItem.fromJson(row))
              .where((item) =>
                  item.isActive &&
                  (item.imageUrl.isNotEmpty || item.hasVideo) &&
                  (item.branchId == null || item.branchId == branchId))
              .toList();

          items.sort((a, b) {
            final orderCmp = a.displayOrder.compareTo(b.displayOrder);
            return orderCmp != 0 ? orderCmp : a.id.compareTo(b.id);
          });
          return items;
        });

    await for (final items in stream) {
      if (items.isNotEmpty) {
        ContentCacheService.cacheGallery(branchId, items);
      }
      yield items;
    }
  } catch (_) {
    if (cached.isEmpty) {
      yield <BranchGalleryItem>[];
    }
  }
});