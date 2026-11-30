import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/menu_item_model.dart';
import 'package:tigerbay_app/data/models/reward_item_model.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// ── Fetch all active branches ─────────────────────────────────────────────────
// Emits cached branches immediately on Frame 1, revalidating silently in background.
final branchListProvider = StreamProvider<List<Branch>>((ref) async* {
  final cached = ContentCacheService.getCachedBranches();
  if (cached.isNotEmpty) {
    yield cached;
  }

  try {
    final client = ref.watch(supabaseClientProvider);
    final response = await client
        .from('branches')
        .select()
        .eq('is_active', true)
        .order('title');

    final fresh = (response as List)
        .map((row) => Branch.fromJson(row as Map<String, dynamic>))
        .toList();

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

// ── Active session branch (int id, nullable) ──────────────────────────────────

final activeBranchIdProvider = StateProvider<int?>((ref) => null);

final activeBranchProvider = Provider<Branch?>((ref) {
  final branchId = ref.watch(activeBranchIdProvider);
  final branchListAsync = ref.watch(branchListProvider);

  return branchListAsync.maybeWhen(
    data: (branches) {
      if (branchId == null) return null;
      try {
        return branches.firstWhere((b) => b.id == branchId);
      } catch (_) {
        return null;
      }
    },
    orElse: () => null,
  );
});

// ── Venue selection state notifier ────────────────────────────────────────────

class VenueSelectionState {
  final bool isSubmitting;
  final int? tappedBranchId;
  final String? error;

  const VenueSelectionState({
    this.isSubmitting = false,
    this.tappedBranchId,
    this.error,
  });

  VenueSelectionState copyWith({
    bool? isSubmitting,
    int? tappedBranchId,
    String? error,
    bool clearError = false,
    bool clearTapped = false,
  }) {
    return VenueSelectionState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      tappedBranchId: clearTapped ? null : (tappedBranchId ?? this.tappedBranchId),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class VenueSelectionNotifier extends StateNotifier<VenueSelectionState> {
  final SupabaseClient _client;
  final Ref _ref;

  VenueSelectionNotifier(this._client, this._ref)
      : super(const VenueSelectionState());

  Future<bool> selectBranch(Branch branch) async {
    if (state.isSubmitting) return false;

    state = state.copyWith(
      isSubmitting: true,
      tappedBranchId: branch.id,
      clearError: true,
    );

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      await _client
          .from('profiles')
          .update({'last_selected_branch_id': branch.id})
          .eq('id', userId);

      await _client.from('user_login_sessions').insert({
        'user_id': userId,
        'selected_branch_id': branch.id,
      });

      _ref.read(activeBranchIdProvider.notifier).state = branch.id;

      state = state.copyWith(isSubmitting: false, clearTapped: true);
      return true;
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        clearTapped: true,
        error: error.toString(),
      );
      return false;
    }
  }
}

final venueSelectionNotifierProvider =
    StateNotifierProvider<VenueSelectionNotifier, VenueSelectionState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return VenueSelectionNotifier(client, ref);
});

// ── Check whether the user needs to see the venue selection gate ─────────────

final needsVenueSelectionProvider = FutureProvider<bool>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return false;

  final response = await client
      .from('profiles')
      .select('last_selected_branch_id')
      .eq('id', userId)
      .single();

  return response['last_selected_branch_id'] == null;
});

// ── User profile raw map (for last_selected_branch_id lookup) ─────────────

final userProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  final userId = client.auth.currentUser?.id;
  if (userId == null) return null;

  final response = await client
      .from('profiles')
      .select('last_selected_branch_id')
      .eq('id', userId)
      .maybeSingle();

  return response;
});

// ── One-Time Init Session Branch Controller ───────────────────────────────
//
// Reads the user's profile `last_selected_branch_id` exactly once on app
// launch. After initialization, local `changeBranch` calls update state
// without re-triggering the profile fetch.

class SelectedBranchNotifier extends Notifier<Branch?> {
  bool _isInitialized = false;
  Branch? _lastResolved;

  @override
  Branch? build() {
    if (_isInitialized) return _lastResolved;

    Branch? initialBranch;
    try {
      // 1. Immediately check cached selection and branches for 0ms initial render
      final cachedBranches = ContentCacheService.getCachedBranches();
      final cachedBranchId = ContentCacheService.getCachedSelectedBranchId();

      if (cachedBranchId != null && cachedBranches.isNotEmpty) {
        for (final b in cachedBranches) {
          if (b.id == cachedBranchId) {
            initialBranch = b;
            break;
          }
        }
      }

      final branchesAsync = ref.watch(branchListProvider);
      final profileAsync = ref.watch(userProfileProvider);

      final branchList = branchesAsync.valueOrNull ?? cachedBranches;
      final profile = profileAsync.valueOrNull;

      if (branchList.isNotEmpty && profile != null) {
        _isInitialized = true;

        final rawBranchId = profile['last_selected_branch_id'];
        int? homeSiteId;

        if (rawBranchId != null) {
          if (rawBranchId is int) {
            homeSiteId = rawBranchId;
          } else if (rawBranchId is String) {
            homeSiteId = int.tryParse(rawBranchId);
          }
        }

        if (homeSiteId != null) {
          ContentCacheService.cacheSelectedBranchId(homeSiteId);
          for (final branch in branchList) {
            if (branch.id == homeSiteId) {
              _lastResolved = branch;
              return branch;
            }
          }
        }
        _lastResolved = initialBranch;
        return initialBranch;
      }
    } catch (e, stack) {
      debugPrint('🚨 CRITICAL INIT ERROR: $e');
      debugPrint('$stack');
    }
    _lastResolved = initialBranch;
    return initialBranch;
  }

  void changeBranch(Branch newBranch) {
    _isInitialized = true;
    _lastResolved = newBranch;
    state = newBranch;
    ContentCacheService.cacheSelectedBranchId(newBranch.id);
  }

  void setBranch(Branch? branch) {
    _isInitialized = true;
    _lastResolved = branch;
    state = branch;
    ContentCacheService.cacheSelectedBranchId(branch?.id);
  }

  void selectAllVenues() {
    _isInitialized = true;
    _lastResolved = null;
    state = null;
    ContentCacheService.cacheSelectedBranchId(null);
  }
}

final selectedBranchProvider =
    NotifierProvider<SelectedBranchNotifier, Branch?>(
  SelectedBranchNotifier.new,
);

// ── Branch-filtered menu dishes ───────────────────────────────────────────────
//
// Accepts a nullable int branchId (from selectedBranch?.id).
// When non-null: returns dishes for that branch OR global dishes (branch_id IS NULL).
// When null: returns all available dishes unfiltered.

final menuForBranchProvider =
    FutureProvider.family<List<MenuItemModel>, int?>((ref, branchId) async {
  final client = ref.watch(supabaseClientProvider);

  final List<dynamic> response;
  if (branchId != null) {
    response = await client
        .from('dishes')
        .select('*')
        .eq('is_available', true)
        .or('branch_id.eq.$branchId,branch_id.is.null');
  } else {
    response = await client
        .from('dishes')
        .select('*')
        .eq('is_available', true);
  }

  return response
      .map((row) => MenuItemModel.fromJson(row as Map<String, dynamic>))
      .toList();
});

// ── Branch-filtered rewards ───────────────────────────────────────────────────
//
// Same pattern: branch-specific OR global rewards (branch_id IS NULL).

final rewardsForBranchProvider =
    FutureProvider.family<List<RewardItem>, int?>((ref, branchId) async {
  final client = ref.watch(supabaseClientProvider);

  final List<dynamic> response;
  if (branchId != null) {
    response = await client
        .from('rewards')
        .select('*')
        .eq('is_active', true)
        .or('branch_id.eq.$branchId,branch_id.is.null');
  } else {
    response = await client
        .from('rewards')
        .select('*')
        .eq('is_active', true);
  }

  return response
      .map((row) => RewardItem.fromMap(row as Map<String, dynamic>))
      .toList();
});
