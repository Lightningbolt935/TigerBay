import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/data/models/whats_on_event_model.dart';

/// Provides the live list of What's On events from Supabase for a branch
/// (or across all branches when [branchId] is null).
final whatsOnEventsProvider =
    FutureProvider.family<List<WhatsOnEvent>, int?>((ref, branchId) async {
  final client = Supabase.instance.client;

  // Primary source: public.newsfeed
  try {
    var query = client.from('newsfeed').select();
    if (branchId != null) {
      query = query.or('branch_id.eq.$branchId,branch_id.is.null');
    }
    final response = await query.order('created_at', ascending: false);
    return (response as List)
        .map((row) => WhatsOnEvent.fromJson(row as Map<String, dynamic>))
        .toList();
  } catch (_) {
    return <WhatsOnEvent>[];
  }
});
