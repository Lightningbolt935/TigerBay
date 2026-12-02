import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/menu_item_model.dart';
import 'package:tigerbay_app/data/models/menu_category_node.dart';
import 'package:tigerbay_app/features/home/providers/branch_provider.dart';
import 'package:tigerbay_app/features/menu/providers/menu_provider.dart';
import 'package:tigerbay_app/features/menu/widgets/beautiful_menu_card.dart';
import 'package:tigerbay_app/shared/widgets/tigerbay_brand_header.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Ultra-Luxury Editorial Menu Screen
/// ═══════════════════════════════════════════════════════════════════════════
/// Fully dynamic:
/// - Menu Type capsule scrolls horizontally with full names & scrollbar.
/// - Categories & Menu Types reflect across all assigned `branch_ids`.
/// - Venue selector modal uses root navigator & matches the Lounge card style.
class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  final ScrollController _menuTypeScrollController = ScrollController();

  @override
  void dispose() {
    _menuTypeScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedBranch = ref.watch(selectedBranchProvider);
    final searchQuery = ref.watch(menuSearchQueryProvider);
    final availableMenuTypesAsync = ref.watch(availableMenuTypesProvider);
    final selectedMenuType = ref.watch(selectedMenuTypeProvider);
    final currentNode = ref.watch(currentCategoryNodeProvider);
    final categoriesAsync = ref.watch(hierarchicalCategoriesProvider);
    final dishesAsync = ref.watch(dishesForCurrentHierarchyProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: Column(
        children: [
          const TigerBayBrandHeader(subtitle: 'CULINARY & LOUNGE'),

          // ── 1. Search Bar & Venue Branch Selector Row ─────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111114),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: TextField(
                      onChanged: (val) => ref
                          .read(menuSearchQueryProvider.notifier)
                          .state = val,
                      style: AppTypography.sfPro(
                        fontSize: 14,
                        color: const Color(0xFFF5F5F7),
                      ),
                      cursorColor: const Color(0xFFD4AF37),
                      decoration: InputDecoration(
                        hintText: 'Search dishes, drinks, shisha...',
                        hintStyle: AppTypography.sfPro(
                          fontSize: 13.5,
                          color: const Color(0xFF8E8E93),
                        ),
                        prefixIcon: const Icon(
                          CupertinoIcons.search,
                          color: Color(0xFF8E8E93),
                          size: 18,
                        ),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(CupertinoIcons.xmark_circle_fill,
                                    size: 16, color: Color(0xFF8E8E93)),
                                onPressed: () => ref
                                    .read(menuSearchQueryProvider.notifier)
                                    .state = '',
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Venue Branch Selector Capsule
                ref.watch(branchListProvider).when(
                      data: (branchList) => _MenuBranchSelector(
                        branches: branchList,
                        selected: selectedBranch,
                        onSelected: (b) {
                          if (b == null) {
                            ref
                                .read(selectedBranchProvider.notifier)
                                .selectAllVenues();
                          } else {
                            ref
                                .read(selectedBranchProvider.notifier)
                                .changeBranch(b);
                          }
                          ref
                              .read(categoryNavigationStackProvider.notifier)
                              .selectCategory(null);
                        },
                      ),
                      loading: () => Container(
                        height: 44,
                        width: 100,
                        decoration: BoxDecoration(
                          color: const Color(0xFF111114),
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      error: (_, __) => const SizedBox.shrink(),
                    ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // ── 2. DYNAMIC Horizontal Scrollable Menu Type Capsule ────────────
          if (searchQuery.isEmpty)
            availableMenuTypesAsync.when(
              data: (types) {
                if (types.isEmpty) return const SizedBox.shrink();

                if (!types.contains(selectedMenuType.toLowerCase())) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    ref.read(selectedMenuTypeProvider.notifier).state =
                        types.first;
                  });
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111114),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: ListView.separated(
                      controller: _menuTypeScrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: types.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 4),
                      itemBuilder: (context, index) {
                        final type = types[index];
                        final isSelected = selectedMenuType.toLowerCase() ==
                            type.toLowerCase();
                        return _buildLuxurySegmentTab(
                          ref: ref,
                          label: type[0].toUpperCase() + type.substring(1).toLowerCase(),
                          icon: _iconForMenuType(type),
                          type: type,
                          isSelected: isSelected,
                        );
                      },
                    ),
                  ),
                );
              },
              loading: () => Container(
                margin: const EdgeInsets.symmetric(horizontal: 18),
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF17171C),
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),

          // ── 3. Dynamic Category Filter Rail ────────────────────────────────
          if (searchQuery.isEmpty) ...[
            const SizedBox(height: 10),
            _buildSupabaseCategoryRail(ref, categoriesAsync, currentNode),
          ],

          const SizedBox(height: 8),

          // ── 4. Main Dishes List View ──────────────────────────────────────
          Expanded(
            child: dishesAsync.when(
              loading: () => _buildLoadingShimmer(),
              error: (err, _) => _buildErrorView(ref),
              data: (dishes) {
                if (dishes.isEmpty) {
                  return _buildEmptyDishesView(ref, currentNode);
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 120),
                  physics: const BouncingScrollPhysics(),
                  itemCount: dishes.length,
                  itemBuilder: (context, index) {
                    final dish = dishes[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: BeautifulMenuCard(
                        item: dish,
                        onTap: () => _showDishDetailModal(context, dish),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconForMenuType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('food')) return Icons.restaurant_rounded;
    if (lower.contains('drink')) return Icons.local_bar_rounded;
    if (lower.contains('shisha')) return Icons.cloud_rounded;
    if (lower.contains('dessert')) return Icons.cake_rounded;
    if (lower.contains('package')) return Icons.card_giftcard_rounded;
    if (lower.contains('late')) return Icons.nightlife_rounded;
    return Icons.menu_book_rounded;
  }

  Widget _buildLuxurySegmentTab({
    required WidgetRef ref,
    required String label,
    required IconData icon,
    required String type,
    required bool isSelected,
  }) {
    return AppleTouchFeedback(
      onTap: () {
        ref.read(selectedMenuTypeProvider.notifier).state = type;
        ref.read(categoryNavigationStackProvider.notifier).selectCategory(null);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [
                    Color(0xFFE5C068),
                    Color(0xFFB38927),
                  ],
                )
              : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected
                    ? const Color(0xFF050507)
                    : const Color(0xFF8E8E93),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTypography.sfPro(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? const Color(0xFF050507)
                      : const Color(0xFF8E8E93),
                  letterSpacing: -0.1,
                ),
                maxLines: 1,
                softWrap: false,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSupabaseCategoryRail(
    WidgetRef ref,
    AsyncValue<List<MenuCategoryNode>> categoriesAsync,
    MenuCategoryNode? currentNode,
  ) {
    return categoriesAsync.when(
      loading: () => SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          children: List.generate(
            4,
            (i) => Container(
              margin: const EdgeInsets.only(right: 8),
              width: 80,
              decoration: BoxDecoration(
                color: const Color(0xFF141418),
                borderRadius: BorderRadius.circular(19),
              ),
            ),
          ),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (categories) {
        if (categories.isEmpty) return const SizedBox.shrink();

        return SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            itemCount: categories.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              if (index == 0) {
                final isSelected = currentNode == null;
                return _CategoryPillChip(
                  label: 'ALL',
                  isSelected: isSelected,
                  onTap: () => ref
                      .read(categoryNavigationStackProvider.notifier)
                      .selectCategory(null),
                );
              }
              final cat = categories[index - 1];
              final isSelected = currentNode?.id == cat.id;
              return _CategoryPillChip(
                label: cat.name.toUpperCase(),
                isSelected: isSelected,
                onTap: () => ref
                    .read(categoryNavigationStackProvider.notifier)
                    .selectCategory(cat),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildEmptyDishesView(WidgetRef ref, MenuCategoryNode? currentNode) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF111114),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.5,
                ),
              ),
              child: const Icon(
                Icons.restaurant_menu_rounded,
                size: 30,
                color: Color(0xFFD4AF37),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              currentNode != null ? currentNode.name : 'No Items Available',
              style: AppTypography.sfPro(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFF5F5F7),
                letterSpacing: -0.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Selections in this section are currently being refreshed by our culinary team.',
              style: AppTypography.sfPro(
                fontSize: 13.5,
                color: const Color(0xFF8E8E93),
                height: 1.45,
              ),
              textAlign: TextAlign.center,
            ),
            if (currentNode != null) ...[
              const SizedBox(height: 20),
              AppleTouchFeedback(
                onTap: () => ref
                    .read(categoryNavigationStackProvider.notifier)
                    .selectCategory(null),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFE5C068),
                        Color(0xFFB38927),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back_rounded,
                          size: 14, color: Color(0xFF050507)),
                      const SizedBox(width: 8),
                      Text(
                        'View All Categories',
                        style: AppTypography.sfPro(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF050507),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showDishDetailModal(BuildContext context, MenuItemModel item) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DishDetailModalSheet(item: item),
    );
  }

  Widget _buildLoadingShimmer() {
    return Shimmer.fromColors(
      baseColor: const Color(0xFF111114),
      highlightColor: const Color(0xFF1C1C22),
      child: ListView.builder(
        padding: const EdgeInsets.all(18),
        itemCount: 4,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: 16),
          height: 165,
          decoration: BoxDecoration(
            color: const Color(0xFF111114),
            borderRadius: BorderRadius.circular(22),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView(WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 40, color: Color(0xFF8E8E93)),
          const SizedBox(height: 12),
          Text(
            'Could not load menu data',
            style: AppTypography.sfPro(
              fontSize: 14.5,
              color: const Color(0xFF8E8E93),
            ),
          ),
          const SizedBox(height: 16),
          AppleTouchFeedback(
            onTap: () {
              ref.invalidate(availableMenuTypesProvider);
              ref.invalidate(hierarchicalCategoriesProvider);
              ref.invalidate(dishesForBranchStreamProvider);
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFE5C068),
                    Color(0xFFB38927),
                  ],
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Retry',
                style: AppTypography.sfPro(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF050507),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryPillChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryPillChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFD4AF37).withValues(alpha: 0.16)
              : const Color(0xFF111114),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: AppTypography.sfPro(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected
                  ? const Color(0xFFD4AF37)
                  : const Color(0xFF8E8E93),
              letterSpacing: 0.6,
            ),
          ),
        ),
      ),
    );
  }
}

class _DishDetailModalSheet extends StatefulWidget {
  final MenuItemModel item;
  const _DishDetailModalSheet({required this.item});

  @override
  State<_DishDetailModalSheet> createState() => _DishDetailModalSheetState();
}

class _DishDetailModalSheetState extends State<_DishDetailModalSheet> {
  int _activeImageIndex = 0;
  final PageController _modalPageController = PageController();

  @override
  void dispose() {
    _modalPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = (widget.item.images.isNotEmpty
            ? widget.item.images
            : (widget.item.imageUrl != null &&
                    widget.item.imageUrl!.trim().isNotEmpty
                ? [widget.item.imageUrl!]
                : <String>[]))
        .where((u) => u.trim().isNotEmpty)
        .toList();

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF141418),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (images.isNotEmpty)
              SizedBox(
                height: 250,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    PageView.builder(
                      controller: _modalPageController,
                      itemCount: images.length,
                      onPageChanged: (i) =>
                          setState(() => _activeImageIndex = i),
                      itemBuilder: (context, idx) {
                        return CachedNetworkImage(
                          imageUrl: images[idx],
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            color: const Color(0xFF1E1E26),
                          ),
                          errorWidget: (_, __, ___) => Container(
                            color: const Color(0xFF1E1E26),
                            child: const Icon(
                              Icons.restaurant_outlined,
                              color: AppColors.textHint,
                              size: 48,
                            ),
                          ),
                        );
                      },
                    ),
                    if (images.length > 1) ...[
                      Positioned(
                        bottom: 10,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            images.length,
                            (idx) => AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: _activeImageIndex == idx ? 16 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: _activeImageIndex == idx
                                    ? AppColors.gold
                                    : Colors.white60,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_activeImageIndex + 1}/${images.length}',
                            style: AppTypography.sfPro(
                              color: const Color(0xFFF5F5F7),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          widget.item.name,
                          style: AppTypography.sfPro(
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            color: const Color(0xFFF5F5F7),
                          ),
                        ),
                      ),
                      Text(
                        widget.item.displayPrice,
                        style: AppTypography.sfPro(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: const Color(0xFFD4AF37),
                        ),
                      ),
                    ],
                  ),
                  if (widget.item.hasDiscount) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          widget.item.formattedPrice,
                          style: AppTypography.sfPro(
                            fontSize: 13,
                            color: AppColors.textHint,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.brandRed,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${widget.item.discountPercentage}% OFF',
                            style: AppTypography.sfPro(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (widget.item.description.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      widget.item.description,
                      style: AppTypography.sfPro(
                        fontSize: 13.5,
                        color: const Color(0xFF8E8E93),
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (widget.item.variants.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Options / Sizes',
                      style: AppTypography.sfPro(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5F5F7),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.item.variants.map((v) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A1E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                v.name,
                                style: AppTypography.sfPro(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFFF5F5F7),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                v.formattedPrice,
                                style: AppTypography.sfPro(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFD4AF37),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  if (widget.item.addons.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Available Extras & Add-ons',
                      style: AppTypography.sfPro(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5F5F7),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: widget.item.addons.map((a) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A1A1E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                a.name,
                                style: AppTypography.sfPro(
                                  fontSize: 12,
                                  color: const Color(0xFF8E8E93),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '+${a.formattedPrice}',
                                style: AppTypography.sfPro(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFD4AF37),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: AppleTouchFeedback(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE5C068),
                              Color(0xFFB38927),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Center(
                          child: Text(
                            'Done',
                            style: AppTypography.sfPro(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF050507),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuBranchSelector extends StatelessWidget {
  final List<Branch> branches;
  final Branch? selected;
  final ValueChanged<Branch?> onSelected;

  const _MenuBranchSelector({
    required this.branches,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: () => _showPicker(context),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.location_solid,
              color: Color(0xFFD4AF37),
              size: 13,
            ),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 82),
              child: Text(
                selected?.title ?? 'All Sites',
                style: AppTypography.sfPro(
                  color: const Color(0xFFF5F5F7),
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              CupertinoIcons.chevron_down,
              color: Color(0xFF8E8E93),
              size: 12,
            ),
          ],
        ),
      ),
    );
  }

  void _showPicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141418),
      barrierColor: Colors.black.withValues(alpha: 0.8),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        final maxHeight = MediaQuery.of(sheetCtx).size.height * 0.78;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.location_solid,
                        color: Color(0xFFD4AF37),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Select TigerBay Venue',
                        style: AppTypography.sfPro(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.35,
                          color: const Color(0xFFF5F5F7),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // "All Sites" option card
                          _VenueOptionCard(
                            title: 'All Sites',
                            subtitle: 'All TigerBay Venues',
                            showOpenBadge: false,
                            isSelected: selected == null,
                            onTap: () {
                              Navigator.of(sheetCtx).pop();
                              onSelected(null);
                            },
                          ),
                          const SizedBox(height: 12),
                          ...branches.map((b) {
                            final isSelected = selected?.id == b.id;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _VenueOptionCard(
                                title: b.title,
                                subtitle: b.city ?? 'London',
                                showOpenBadge: true,
                                isSelected: isSelected,
                                onTap: () {
                                  Navigator.of(sheetCtx).pop();
                                  onSelected(b);
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VenueOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool showOpenBadge;
  final bool isSelected;
  final VoidCallback onTap;

  const _VenueOptionCard({
    required this.title,
    required this.subtitle,
    required this.showOpenBadge,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF221F18) : const Color(0xFF1C1C22),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? AppColors.champagneGold
                : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 1.4 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: AppTypography.sfPro(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFF5F5F7),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showOpenBadge) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10241B),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF22C55E)
                                  .withValues(alpha: 0.45),
                              width: 0.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF22C55E),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'OPEN',
                                style: AppTypography.sfPro(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFF5F5F7),
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: AppTypography.sfPro(
                      fontSize: 13,
                      color: const Color(0xFF8E8E93),
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 26,
                height: 26,
                decoration: const BoxDecoration(
                  color: Color(0xFFD4AF37),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  CupertinoIcons.checkmark,
                  color: Colors.black,
                  size: 17,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
