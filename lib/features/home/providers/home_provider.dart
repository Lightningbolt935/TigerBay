import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/data/models/app_config_model.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/repositories/menu_repository.dart';
import 'package:tigerbay_app/features/home/screens/news_feed_component.dart';

// Re-export selectedBranchProvider and new branch-filtered providers so
// existing consumer imports keep working.
export 'package:tigerbay_app/features/home/providers/branch_provider.dart'
    show selectedBranchProvider, menuForBranchProvider, rewardsForBranchProvider;

final menuRepositoryProvider = Provider<MenuRepository>((ref) => MenuRepository());

// ── Branches (public.branches) ────────────────────────────────────────────────
// Emits cached branches immediately on Frame 1, revalidating silently in background.
final branchesProvider = StreamProvider<List<Branch>>((ref) async* {
  final cached = ContentCacheService.getCachedBranches();
  if (cached.isNotEmpty) {
    yield cached;
  }
  try {
    final fresh = await ref.read(menuRepositoryProvider).getBranches();
    if (fresh.isNotEmpty) {
      ContentCacheService.cacheBranches(fresh);
      yield fresh;
    }
  } catch (_) {
    if (cached.isEmpty) {
      yield Branch.defaultBranches;
    }
  }
});

// ── Newsfeed ──────────────────────────────────────────────────────────────────
final newsfeedProvider = StreamProvider.family<List<NewsFeedItem>, int>(
  (ref, branchId) async* {
    final cached = ContentCacheService.getCachedNewsfeed(branchId);
    if (cached.isNotEmpty) {
      yield cached;
    }
    try {
      final fresh = await ref.read(menuRepositoryProvider).getNewsfeed(branchId: branchId);
      if (fresh.isNotEmpty) {
        ContentCacheService.cacheNewsfeed(branchId, fresh);
        yield fresh;
      }
    } catch (_) {}
  },
);

// ── App Config Realtime Stream (public.app_configs, id = 1) ──────────────────
//
// Supabase Realtime is enabled on app_configs. This stream re-emits
// the banner_title and banner_subtitle whenever a DB edit is saved.

final appConfigStreamProvider = StreamProvider<AppConfigModel?>((ref) {
  return Supabase.instance.client
      .from('app_configs')
      .stream(primaryKey: ['id'])
      .eq('id', 1)
      .map((rows) => rows.isEmpty ? null : AppConfigModel.fromJson(rows.first));
});
