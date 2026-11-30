import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/data/models/whats_on_event_model.dart';

/// Provides the live list of What's On events from Supabase for a branch
/// (or across all branches when [branchId] is null).
/// Emits cached events instantly on Frame 1, then revalidates silently.
final whatsOnEventsProvider =
    StreamProvider.family<List<WhatsOnEvent>, int?>((ref, branchId) async* {
  final cached = ContentCacheService.getCachedWhatsOn(branchId);
  if (cached.isNotEmpty) {
    yield cached;
  }

  final client = Supabase.instance.client;

  try {
    var query = client.from('newsfeed').select();
    if (branchId != null) {
      query = query.or('branch_id.eq.$branchId,branch_id.is.null');
    }
    final response = await query.order('created_at', ascending: false);
    final fresh = (response as List)
        .map((row) => WhatsOnEvent.fromJson(row as Map<String, dynamic>))
        .toList();
    ContentCacheService.cacheWhatsOn(branchId, fresh);
    yield fresh;
  } catch (_) {
    if (cached.isEmpty) {
      yield <WhatsOnEvent>[];
    }
  }
});
