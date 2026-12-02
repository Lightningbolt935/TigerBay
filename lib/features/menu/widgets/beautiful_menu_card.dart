import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/menu_item_model.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Ultra-Luxury Editorial Menu Card
/// ═══════════════════════════════════════════════════════════════════════════
/// Designed with bespoke Mayfair London lounge & Michelin-guide aesthetics:
/// - Deep obsidian card base with subtle champagne gold hairline borders.
/// - Atmospheric high-res photography with cinematic dark vignette.
/// - High-contrast Playfair Display serif typography.
/// - Understated champagne pricing & dietary/signature micro-pills.
/// - Multi-image carousel with smooth micro-dots.
class BeautifulMenuCard extends StatefulWidget {
  final MenuItemModel item;
  final VoidCallback? onTap;

  const BeautifulMenuCard({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  State<BeautifulMenuCard> createState() => _BeautifulMenuCardState();
}

class _BeautifulMenuCardState extends State<BeautifulMenuCard> {
  int _currentImageIndex = 0;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final images = (item.images.isNotEmpty
            ? item.images
            : (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty
                ? [item.imageUrl!]
                : <String>[]))
        .where((u) => u.trim().isNotEmpty)
        .toList();

    return AppleTouchFeedback(
      onTap: widget.onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. Cinematic Visual Header (Hero Image / Carousel) ──────
            if (images.isNotEmpty) _buildVisualHeader(images),

            // ── 2. Editorial Dish Details & Pricing ─────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Dish Name & Price
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: AppTypography.sfPro(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFF5F5F7),
                            letterSpacing: -0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Price
                      _buildPriceWidget(),
                    ],
                  ),

                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.description,
                      style: AppTypography.sfPro(
                        fontSize: 13,
                        color: const Color(0xFF8E8E93),
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Bottom Action / Tags Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Badges / Options
                      Flexible(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.category.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.08),
                                    width: 0.5,
                                  ),
                                ),
                                child: Text(
                                  item.category.toUpperCase(),
                                  style: AppTypography.sfPro(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.8,
                                    color: const Color(0xFFD4AF37),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            if (images.isEmpty && item.hasDiscount)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD4AF37),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${item.discountPercentage}% OFF',
                                  style: AppTypography.sfPro(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            if (item.variants.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFD4AF37)
                                      .withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(0xFFD4AF37)
                                        .withValues(alpha: 0.25),
                                    width: 0.5,
                                  ),
                                ),
                                child: Text(
                                  '${item.variants.length} OPTIONS',
                                  style: AppTypography.sfPro(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.6,
                                    color: const Color(0xFFD4AF37),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),

                      // View Detail Chevron
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Details',
                            style: AppTypography.sfPro(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFD4AF37),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 10,
                            color: Color(0xFFD4AF37),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualHeader(List<String> images) {
    return SizedBox(
      height: 165,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Background Image or Multi-Image Carousel
          images.length == 1
              ? _buildSingleNetworkImage(images.first)
              : PageView.builder(
                  controller: _pageController,
                  itemCount: images.length,
                  onPageChanged: (index) {
                    setState(() => _currentImageIndex = index);
                  },
                  itemBuilder: (context, index) {
                    return _buildSingleNetworkImage(images[index]);
                  },
                ),

          // Vignette Gradient (seamless bottom fade into card body)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.2),
                  Colors.transparent,
                  const Color(0xFF111114).withValues(alpha: 0.96),
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),

          // Top Left Discount Badge (if applicable)
          if (widget.item.hasDiscount)
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFD4AF37),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Text(
                  '${widget.item.discountPercentage}% OFF',
                  style: AppTypography.sfPro(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ),

          // Top Right Photo Counter Badge (if multiple)
          if (images.length > 1)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 0.5,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 11,
                      color: Color(0xFFD4AF37),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_currentImageIndex + 1}/${images.length}',
                      style: AppTypography.sfPro(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5F5F7),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Bottom Carousel Indicator Dots
          if (images.length > 1)
            Positioned(
              bottom: 8,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: _currentImageIndex == index ? 14 : 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: _currentImageIndex == index
                          ? const Color(0xFFD4AF37)
                          : Colors.white.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSingleNetworkImage(String url) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: 720,
      placeholder: (_, __) => Container(
        color: const Color(0xFF16161B),
      ),
      errorWidget: (_, __, ___) => Container(
        color: const Color(0xFF16161B),
      ),
    );
  }

  Widget _buildPriceWidget() {
    if (widget.item.hasDiscount) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.item.discountedPriceFormatted,
            style: AppTypography.sfPro(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFD4AF37),
            ),
          ),
          Text(
            widget.item.formattedPrice,
            style: AppTypography.sfPro(
              fontSize: 11.5,
              fontWeight: FontWeight.w400,
              color: const Color(0xFF8E8E93),
              decoration: TextDecoration.lineThrough,
            ),
          ),
        ],
      );
    }

    return Text(
      widget.item.formattedPrice,
      style: AppTypography.sfPro(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: const Color(0xFFD4AF37),
      ),
    );
  }
}
