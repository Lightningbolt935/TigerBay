import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tigerbay_app/data/models/booking_model.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/data/models/menu_item_model.dart';
import 'package:tigerbay_app/data/models/menu_category_node.dart';
import 'package:tigerbay_app/data/models/user_model.dart';
import 'package:tigerbay_app/data/models/whats_on_event_model.dart';
import 'package:tigerbay_app/features/home/providers/branch_gallery_provider.dart';
import 'package:tigerbay_app/features/home/screens/news_feed_component.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Instant Content Cache Service
/// ═══════════════════════════════════════════════════════════════════════════
/// Provides high-speed, 2-tier (Memory + SharedPreferences) caching for:
///   • Branches & Selected Venue
///   • Dynamic Menu Dishes & Categories
///   • Venue Photo Galleries
///   • Newsfeed & Events
///   • User Profile Snapshot
///
/// Guarantees that app startup and screen navigation render INSTANTLY
/// on Frame 1 with 0ms latency, while fresh network updates revalidate
/// silently in the background (stale-while-revalidate).
class ContentCacheService {
  static SharedPreferences? _prefs;

  // ── In-Memory Fast Cache (Synchronous 0ms Reads) ──────────────────────────
  static final List<Branch> _branchesMemory = [];
  static int? _selectedBranchIdMemory;
  static final Map<int, List<BranchGalleryItem>> _galleryMemory = {};
  static final Map<String, List<MenuItemModel>> _dishesMemory = {};
  static final Map<String, List<MenuCategoryNode>> _categoriesMemory = {};
  static final Map<int, List<NewsFeedItem>> _newsfeedMemory = {};
  static final Map<String, List<BookingModel>> _bookingsMemory = {};
  static final Map<String, List<WhatsOnEvent>> _whatsOnMemory = {};
  static List<MembershipTier> _tiersMemory = [];
  static UserProfile? _profileMemory;

  // ── Cache Keys ────────────────────────────────────────────────────────────
  static const _kBranches = 'tb_cache_branches_v1';
  static const _kSelectedBranchId = 'tb_cache_selected_branch_id_v1';
  static const _kGalleryPrefix = 'tb_cache_gallery_b';
  static const _kDishesPrefix = 'tb_cache_dishes_b';
  static const _kCategoriesPrefix = 'tb_cache_categories_';
  static const _kNewsfeedPrefix = 'tb_cache_newsfeed_b';
  static const _kBookingsPrefix = 'tb_cache_bookings_u';
  static const _kWhatsOnPrefix = 'tb_cache_whatson_b';
  static const _kTiers = 'tb_cache_tiers_v1';
  static const _kProfile = 'tb_cache_user_profile_v1';

  /// Initializes SharedPreferences and pre-populates in-memory storage
  /// during app startup (`main.dart`).
  static Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();

      // 1. Preload Branches
      final rawBranches = _prefs?.getString(_kBranches);
      if (rawBranches != null && rawBranches.isNotEmpty) {
        final decoded = jsonDecode(rawBranches) as List<dynamic>;
        _branchesMemory.clear();
        _branchesMemory.addAll(
          decoded.map((e) => Branch.fromJson(e as Map<String, dynamic>)),
        );
      } else {
        // Fall back to built-in default branches if brand new installation
        _branchesMemory.addAll(Branch.defaultBranches);
      }

      // 2. Preload Selected Branch ID
      _selectedBranchIdMemory = _prefs?.getInt(_kSelectedBranchId);

      // 3. Preload Profile Snapshot
      final rawProfile = _prefs?.getString(_kProfile);
      if (rawProfile != null && rawProfile.isNotEmpty) {
        try {
          final decoded = jsonDecode(rawProfile) as Map<String, dynamic>;
          _profileMemory = UserProfile.fromMap(decoded);
        } catch (_) {}
      }

      debugPrint(
        '[TigerBay ContentCache] Initialized with ${_branchesMemory.length} branches, '
        'selectedBranchId=$_selectedBranchIdMemory, hasProfile=${_profileMemory != null}',
      );
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Initialization error: $e');
    }
  }

  // ── 1. Branches Cache ─────────────────────────────────────────────────────

  static List<Branch> getCachedBranches() {
    if (_branchesMemory.isNotEmpty) {
      return List.unmodifiable(_branchesMemory);
    }
    return Branch.defaultBranches;
  }

  static Future<void> cacheBranches(List<Branch> branches) async {
    if (branches.isEmpty) return;
    _branchesMemory.clear();
    _branchesMemory.addAll(branches);
    try {
      final jsonStr = jsonEncode(branches.map((b) => b.toJson()).toList());
      await _prefs?.setString(_kBranches, jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving branches: $e');
    }
  }

  // ── 2. Selected Branch ID Cache ───────────────────────────────────────────

  static int? getCachedSelectedBranchId() => _selectedBranchIdMemory;

  static Future<void> cacheSelectedBranchId(int? branchId) async {
    _selectedBranchIdMemory = branchId;
    try {
      if (branchId == null) {
        await _prefs?.remove(_kSelectedBranchId);
      } else {
        await _prefs?.setInt(_kSelectedBranchId, branchId);
      }
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving selected branch ID: $e');
    }
  }

  // ── 3. Branch Gallery Cache ───────────────────────────────────────────────

  static List<BranchGalleryItem> getCachedGallery(int branchId) {
    if (_galleryMemory.containsKey(branchId)) {
      return List.unmodifiable(_galleryMemory[branchId]!);
    }
    final raw = _prefs?.getString('$_kGalleryPrefix$branchId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final items = decoded
            .map((e) => BranchGalleryItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _galleryMemory[branchId] = items;
        return List.unmodifiable(items);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheGallery(
      int branchId, List<BranchGalleryItem> items) async {
    _galleryMemory[branchId] = items;
    try {
      final jsonStr = jsonEncode(items.map((i) => i.toJson()).toList());
      await _prefs?.setString('$_kGalleryPrefix$branchId', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving gallery for $branchId: $e');
    }
  }

  // ── 4. Menu Dishes Cache ──────────────────────────────────────────────────

  static List<MenuItemModel> getCachedDishes(int? branchId) {
    final key = branchId?.toString() ?? 'all';
    if (_dishesMemory.containsKey(key)) {
      return List.unmodifiable(_dishesMemory[key]!);
    }
    final raw = _prefs?.getString('$_kDishesPrefix$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final items = decoded
            .map((e) => MenuItemModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _dishesMemory[key] = items;
        return List.unmodifiable(items);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheDishes(
      int? branchId, List<MenuItemModel> dishes) async {
    final key = branchId?.toString() ?? 'all';
    _dishesMemory[key] = dishes;
    try {
      final jsonStr = jsonEncode(dishes.map((d) => d.toJson()).toList());
      await _prefs?.setString('$_kDishesPrefix$key', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving dishes for $key: $e');
    }
  }

  // ── 5. Menu Categories Cache ──────────────────────────────────────────────

  static List<MenuCategoryNode> getCachedCategories(
      String menuType, int? branchId) {
    final key = '${menuType.toLowerCase()}_${branchId ?? 'all'}';
    if (_categoriesMemory.containsKey(key)) {
      return List.unmodifiable(_categoriesMemory[key]!);
    }
    final raw = _prefs?.getString('$_kCategoriesPrefix$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final flat = decoded
            .map((e) => MenuCategoryNode.fromJson(e as Map<String, dynamic>))
            .toList();
        final tree = MenuCategoryNode.buildTree(flat);
        _categoriesMemory[key] = tree;
        return List.unmodifiable(tree);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheCategories(
      String menuType, int? branchId, List<MenuCategoryNode> categories) async {
    final key = '${menuType.toLowerCase()}_${branchId ?? 'all'}';
    _categoriesMemory[key] = categories;
    try {
      // Flatten nodes to save
      List<Map<String, dynamic>> flatten(List<MenuCategoryNode> nodes) {
        final list = <Map<String, dynamic>>[];
        for (final node in nodes) {
          list.add(node.toJson());
          if (node.subcategories.isNotEmpty) {
            list.addAll(flatten(node.subcategories));
          }
        }
        return list;
      }

      final jsonStr = jsonEncode(flatten(categories));
      await _prefs?.setString('$_kCategoriesPrefix$key', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving categories for $key: $e');
    }
  }

  // ── 6. Newsfeed Cache ─────────────────────────────────────────────────────

  static List<NewsFeedItem> getCachedNewsfeed(int branchId) {
    if (_newsfeedMemory.containsKey(branchId)) {
      return List.unmodifiable(_newsfeedMemory[branchId]!);
    }
    final raw = _prefs?.getString('$_kNewsfeedPrefix$branchId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final items = decoded
            .map((e) => NewsFeedItem.fromJson(e as Map<String, dynamic>))
            .toList();
        _newsfeedMemory[branchId] = items;
        return List.unmodifiable(items);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheNewsfeed(
      int branchId, List<NewsFeedItem> items) async {
    _newsfeedMemory[branchId] = items;
    try {
      final jsonStr = jsonEncode(items.map((i) => i.toJson()).toList());
      await _prefs?.setString('$_kNewsfeedPrefix$branchId', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving newsfeed for $branchId: $e');
    }
  }

  // ── 7. User Profile Cache ─────────────────────────────────────────────────

  static UserProfile? getCachedProfile({String? expectedUserId}) {
    if (_profileMemory == null) return null;
    if (expectedUserId != null &&
        expectedUserId.isNotEmpty &&
        _profileMemory!.id != expectedUserId) {
      return null;
    }
    return _profileMemory;
  }

  static Future<void> cacheProfile(UserProfile profile) async {
    _profileMemory = profile;
    try {
      final jsonStr = jsonEncode(profile.toMap());
      await _prefs?.setString(_kProfile, jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving user profile: $e');
    }
  }

  static Future<void> clearProfile() async {
    _profileMemory = null;
    await _prefs?.remove(_kProfile);
  }

  // ── 8. Bookings Cache ─────────────────────────────────────────────────────

  static List<BookingModel> getCachedBookings(String userId) {
    if (userId.isEmpty) return const [];
    if (_bookingsMemory.containsKey(userId)) {
      return List.unmodifiable(_bookingsMemory[userId]!);
    }
    final raw = _prefs?.getString('$_kBookingsPrefix$userId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final items = decoded
            .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
            .toList();
        _bookingsMemory[userId] = items;
        return List.unmodifiable(items);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheBookings(
      String userId, List<BookingModel> bookings) async {
    if (userId.isEmpty) return;
    _bookingsMemory[userId] = bookings;
    try {
      final jsonStr = jsonEncode(bookings.map((b) => b.toJson()).toList());
      await _prefs?.setString('$_kBookingsPrefix$userId', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving bookings: $e');
    }
  }

  // ── 9. What's On Events Cache ─────────────────────────────────────────────

  static List<WhatsOnEvent> getCachedWhatsOn(int? branchId) {
    final key = branchId?.toString() ?? 'all';
    if (_whatsOnMemory.containsKey(key)) {
      return List.unmodifiable(_whatsOnMemory[key]!);
    }
    final raw = _prefs?.getString('$_kWhatsOnPrefix$key');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        final items = decoded
            .map((e) => WhatsOnEvent.fromJson(e as Map<String, dynamic>))
            .toList();
        _whatsOnMemory[key] = items;
        return List.unmodifiable(items);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheWhatsOn(
      int? branchId, List<WhatsOnEvent> events) async {
    final key = branchId?.toString() ?? 'all';
    _whatsOnMemory[key] = events;
    try {
      final jsonStr = jsonEncode(events.map((e) => e.toJson()).toList());
      await _prefs?.setString('$_kWhatsOnPrefix$key', jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving whatsOn: $e');
    }
  }

  // ── 10. Membership Tiers Cache ────────────────────────────────────────────

  static List<MembershipTier> getCachedMembershipTiers() {
    if (_tiersMemory.isNotEmpty) {
      return List.unmodifiable(_tiersMemory);
    }
    final raw = _prefs?.getString(_kTiers);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _tiersMemory = decoded
            .map((e) => MembershipTier.fromMap(e as Map<String, dynamic>))
            .toList();
        return List.unmodifiable(_tiersMemory);
      } catch (_) {}
    }
    return const [];
  }

  static Future<void> cacheMembershipTiers(List<MembershipTier> tiers) async {
    if (tiers.isEmpty) return;
    _tiersMemory = tiers;
    try {
      final jsonStr = jsonEncode(tiers.map((t) => t.toMap()).toList());
      await _prefs?.setString(_kTiers, jsonStr);
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error saving tiers: $e');
    }
  }

  // ── 11. Security Session Wipe (Sign Out / Delete Account) ─────────────────

  static Future<void> clearUserSessionCache() async {
    _profileMemory = null;
    _selectedBranchIdMemory = null;
    _bookingsMemory.clear();
    try {
      await _prefs?.remove(_kProfile);
      await _prefs?.remove(_kSelectedBranchId);
      final keys = _prefs?.getKeys().toList() ?? const [];
      for (final k in keys) {
        if (k.startsWith(_kBookingsPrefix)) {
          await _prefs?.remove(k);
        }
      }
    } catch (e) {
      debugPrint('[TigerBay ContentCache] Error clearing session cache: $e');
    }
  }
}
