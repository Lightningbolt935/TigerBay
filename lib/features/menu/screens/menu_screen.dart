import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shimmer/shimmer.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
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
      backgroundColor: const Color(0xFF09090B),
      body: Column(
        children: [
          const TigerBayBrandHeader(),

          // ── 1. Search Bar & Venue Branch Selector Row ─────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF141418),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.1),
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: TextField(
                      onChanged: (val) => ref
                          .read(menuSearchQueryProvider.notifier)
                          .state = val,
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        color: Colors.white,
                      ),
                      cursorColor: AppColors.champagneGold,
                      decoration: InputDecoration(
                        hintText: 'Search dishes, cocktails, shisha...',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: AppColors.textHint,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.champagneGold,
                          size: 20,
                        ),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded,
                                    size: 16, color: Colors.white70),
                                onPressed: () => ref
                                    .read(menuSearchQueryProvider.notifier)
                                    .state = '',
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 14),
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
                        height: 48,
                        width: 105,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141418),
                          borderRadius: BorderRadius.circular(16),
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
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.fromLTRB(5, 5, 5, 3),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF17171C),
                          Color(0xFF0F0F12),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.6),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: RawScrollbar(
                      controller: _menuTypeScrollController,
                      thumbVisibility: types.length > 2,
                      thickness: 2.5,
                      radius: const Radius.circular(4),
                      thumbColor: AppColors.gold.withValues(alpha: 0.65),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Padding(
                        padding: EdgeInsets.only(
                            bottom: types.length > 2 ? 4.0 : 0.0),
                        child: ListView.separated(
                          controller: _menuTypeScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: types.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 6),
                          itemBuilder: (context, index) {
                            final type = types[index];
                            final isSelected = selectedMenuType.toLowerCase() ==
                                type.toLowerCase();
                            return _buildLuxurySegmentTab(
                              ref: ref,
                              label: type.toUpperCase(),
                              icon: _iconForMenuType(type),
                              type: type,
                              isSelected: isSelected,
                            );
                          },
                        ),
                      ),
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
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [
                    Color(0xFFE5C378),
                    Color(0xFFC79E38),
                    Color(0xFFA17C18),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? Colors.black : const Color(0xFF8E8B85),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected ? Colors.black : const Color(0xFFC2BEB6),
                  letterSpacing: 0.9,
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
                color: const Color(0xFF141418),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.35),
                  width: 1.0,
                ),
              ),
              child: const Icon(
                Icons.restaurant_menu_rounded,
                size: 32,
                color: AppColors.champagneGold,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              currentNode != null ? currentNode.name : 'No Items Available',
              style: GoogleFonts.playfairDisplay(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Selections in this section are currently being refreshed by our culinary team.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.5,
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
                    color: const Color(0xFF1A1A22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.4),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back_rounded,
                          size: 14, color: AppColors.champagneGold),
                      const SizedBox(width: 8),
                      Text(
                        'View All Categories',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.champagneGold,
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
      baseColor: const Color(0xFF141418),
      highlightColor: const Color(0xFF22222A),
      child: ListView.builder(
        padding: const EdgeInsets.all(18),
        itemCount: 4,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: 16),
          height: 165,
          decoration: BoxDecoration(
            color: const Color(0xFF141418),
            borderRadius: BorderRadius.circular(20),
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
              size: 44, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            'Could not load menu data',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () {
              ref.invalidate(availableMenuTypesProvider);
              ref.invalidate(hierarchicalCategoriesProvider);
              ref.invalidate(dishesForBranchStreamProvider);
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.champagneGold,
              side: const BorderSide(color: AppColors.gold, width: 0.8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Retry',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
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
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [
                    Color(0xFFE5C378),
                    Color(0xFFC79E38),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isSelected ? null : const Color(0xFF141418),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: isSelected
                ? AppColors.gold
                : AppColors.gold.withValues(alpha: 0.22),
            width: 0.8,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color: isSelected ? Colors.black : Colors.white,
              letterSpacing: 1.0,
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
    final images = widget.item.images.isNotEmpty
        ? widget.item.images
        : (widget.item.imageUrl != null && widget.item.imageUrl!.isNotEmpty
            ? [widget.item.imageUrl!]
            : <String>[]);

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
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: AppColors.gold,
                                strokeWidth: 2,
                              ),
                            ),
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
                            style: GoogleFonts.poppins(
                              color: Colors.white,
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
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        widget.item.displayPrice,
                        style: GoogleFonts.poppins(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.champagneGold,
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
                          style: GoogleFonts.poppins(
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
                            style: GoogleFonts.poppins(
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
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (widget.item.variants.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Options / Sizes',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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
                            color: const Color(0xFF1E1E26),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.gold.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                v.name,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                v.formattedPrice,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.champagneGold,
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
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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
                            color: const Color(0xFF1E1E26),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                a.name,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '+${a.formattedPrice}',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.champagneGold,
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
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'DONE',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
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
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF141418),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.gold.withValues(alpha: 0.35),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.location_on_rounded,
              color: AppColors.champagneGold,
              size: 15,
            ),
            const SizedBox(width: 5),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 82),
              child: Text(
                selected?.title ?? 'All Sites',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 11.5,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppColors.champagneGold,
              size: 16,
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
                        Icons.location_on_rounded,
                        color: AppColors.champagneGold,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Select TigerBay Venue',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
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
                              width: 0.8,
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
                                style: GoogleFonts.outfit(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: 0.8,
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
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 28,
                height: 28,
                decoration: const BoxDecoration(
                  color: AppColors.champagneGold,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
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
