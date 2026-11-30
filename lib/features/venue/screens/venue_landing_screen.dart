import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/features/contact/screens/contact_us_screen.dart';
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/features/home/widgets/venue_dashboard_card.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Venue Showcase (Minimalist Black & Gold Edition)
/// ═══════════════════════════════════════════════════════════════════════════
class VenueLandingScreen extends ConsumerStatefulWidget {
  final Branch? venue;
  final int? branchId;

  const VenueLandingScreen({
    super.key,
    this.venue,
    this.branchId,
  });

  @override
  ConsumerState<VenueLandingScreen> createState() => _VenueLandingScreenState();
}

class _VenueLandingScreenState extends ConsumerState<VenueLandingScreen> {
  static const Color _obsidianBg = Color(0xFF050507);
  static const Color _tonalSurface = Color(0xFF111114);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _champagne = Color(0xFFD4AF37);

  late final PageController _pageController;
  int _currentImageIndex = 0;
  Timer? _autoSlideTimer;

  static const List<Map<String, String>> _curatedExperiences = [
    {
      'title': 'Signature Mixology',
      'category': 'DRINKS',
      'url':
          'https://images.unsplash.com/photo-1514362545857-3bc16c4c7d1b?w=800&q=80',
      'description': 'Artisan cocktails & botanical infusions.',
    },
    {
      'title': 'Savacco VIP Shisha',
      'category': 'SHISHA',
      'url':
          'https://images.unsplash.com/photo-1563245372-f21724e3856d?w=800&q=80',
      'description': 'Exclusive Savacco & Russian pipe blends.',
    },
    {
      'title': 'Charcoal Grill & Cuisine',
      'category': 'DINING',
      'url':
          'https://images.unsplash.com/photo-1585937421612-70a008356fbe?w=800&q=80',
      'description': 'Sizzling tandoor & Indo-Chinese plates.',
    },
    {
      'title': 'Private VIP Booths',
      'category': 'LOUNGE',
      'url':
          'https://images.unsplash.com/photo-1572116469696-31de0f17cc34?w=800&q=80',
      'description': 'Low-lit leather booths & curated DJs.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _autoSlideTimer?.cancel();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final imagesCount =
          (widget.venue?.effectiveImages.length ?? 3).clamp(1, 10);
      final next = (_currentImageIndex + 1) % imagesCount;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final branchesAsync = ref.watch(branchesProvider);
    final branches = branchesAsync.valueOrNull ?? Branch.defaultBranches;

    final Branch venue = widget.venue ??
        branches.firstWhere(
          (b) => b.id == widget.branchId,
          orElse: () => ref.watch(selectedBranchProvider) ?? branches.first,
        );

    final images = venue.effectiveImages;

    return Scaffold(
      backgroundColor: _obsidianBg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── 1. Clean Cinematic Hero ─────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 290,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            backgroundColor: _obsidianBg,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: AppleTouchFeedback(
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).maybePop();
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.60),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 0.5,
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      CupertinoIcons.chevron_back,
                      color: _ivoryText,
                      size: 16,
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: AppleTouchFeedback(
                  onTap: () => showContactUsModal(context, initialVenue: venue),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.60),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(
                        color: _champagne.withValues(alpha: 0.40),
                        width: 0.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.support_agent_rounded,
                          color: _champagne,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Concierge',
                          style: AppTypography.sfPro(
                            color: _champagne,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    controller: _pageController,
                    itemCount: images.length,
                    onPageChanged: (i) =>
                        setState(() => _currentImageIndex = i),
                    itemBuilder: (context, index) {
                      return CachedNetworkImage(
                        imageUrl: images[index],
                        fit: BoxFit.cover,
                        memCacheWidth: 1080,
                        fadeInDuration: const Duration(milliseconds: 180),
                        fadeOutDuration: const Duration(milliseconds: 120),
                        placeholder: (_, __) =>
                            Container(color: _tonalSurface),
                        errorWidget: (_, __, ___) => Container(
                          color: _tonalSurface,
                          child: const Center(
                            child: Icon(
                              CupertinoIcons.building_2_fill,
                              color: _champagne,
                              size: 36,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.40),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.70),
                          _obsidianBg,
                        ],
                        stops: const [0.0, 0.25, 0.72, 1.0],
                      ),
                    ),
                  ),
                  if (images.length > 1)
                    Positioned(
                      bottom: 24,
                      right: 20,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(images.length, (idx) {
                          final isSelected = _currentImageIndex == idx;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(left: 4),
                            width: isSelected ? 16 : 5,
                            height: 3,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? _champagne
                                  : Colors.white.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          );
                        }),
                      ),
                    ),
                  Positioned(
                    bottom: 18,
                    left: 20,
                    right: 72,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        buildLiveStatusPill(venue),
                        const SizedBox(height: 8),
                        Text(
                          'TigerBay ${venue.title}',
                          style: AppTypography.sfPro(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: _ivoryText,
                            letterSpacing: -0.7,
                            height: 1.1,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          venue.addressFormatted,
                          style: AppTypography.sfPro(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 18)),

          // ── 2. Primary Brushed Gold Pill CTA + Circular Concierge Medallions ─
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  AppleTouchFeedback(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      context.push(AppRoutes.booking);
                    },
                    child: Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFE5C068),
                            Color(0xFFD4AF37),
                            Color(0xFFB38927),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: _champagne.withValues(alpha: 0.24),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            CupertinoIcons.calendar,
                            color: _obsidianBg,
                            size: 18,
                          ),
                          const SizedBox(width: 9),
                          Text(
                            'Reserve a Table',
                            style: AppTypography.sfPro(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.25,
                              color: _obsidianBg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 18),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: _ConciergeCircleAction(
                          icon: CupertinoIcons.phone,
                          label: 'Call',
                          onTap: () => launchVenueCall(context, venue),
                        ),
                      ),
                      Expanded(
                        child: _ConciergeCircleAction(
                          icon: CupertinoIcons.chat_bubble,
                          label: 'WhatsApp',
                          onTap: () => launchVenueWhatsApp(context, venue),
                        ),
                      ),
                      Expanded(
                        child: _ConciergeCircleAction(
                          icon: CupertinoIcons.location,
                          label: 'Directions',
                          onTap: () => launchVenueDirections(context, venue),
                        ),
                      ),
                      Expanded(
                        child: _ConciergeCircleAction(
                          icon: Icons.support_agent_rounded,
                          label: 'Concierge',
                          onTap: () =>
                              showContactUsModal(context, initialVenue: venue),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── 3. Clean 3-Row Lounge Essentials Card ───────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _tonalSurface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _VenueInfoRow(
                      icon: CupertinoIcons.clock,
                      title: 'Today · ${venue.todayHoursFormatted}',
                      actionLabel: 'Hours',
                      onAction: () => showVenueWeeklyHoursModal(context, venue),
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.06),
                      height: 1,
                    ),
                    const SizedBox(height: 14),
                    _VenueInfoRow(
                      icon: CupertinoIcons.location_solid,
                      title: venue.addressFormatted,
                      actionLabel: 'Map',
                      onAction: () => launchVenueDirections(context, venue),
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: Colors.white.withValues(alpha: 0.06),
                      height: 1,
                    ),
                    const SizedBox(height: 14),
                    _VenueInfoRow(
                      icon: CupertinoIcons.phone_fill,
                      title: venue.phoneFormatted,
                      actionLabel: 'Call',
                      onAction: () => launchVenueCall(context, venue),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 26)),

          // ── 4. Curated Venue Atmosphere ─────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Signature Experiences',
                    style: AppTypography.sfPro(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: _ivoryText,
                    ),
                  ),
                  AppleTouchFeedback(
                    onTap: () => context.push(AppRoutes.whatsOn),
                    child: Text(
                      "What's On ›",
                      style: AppTypography.sfPro(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _champagne,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          SliverToBoxAdapter(
            child: SizedBox(
              height: 190,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                physics: const BouncingScrollPhysics(),
                itemCount: _curatedExperiences.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) =>
                    _ExperienceCard(item: _curatedExperiences[index]),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 22)),

          // ── 5. Calm Two-Row Quick Links (What's On / VIP Packages) ──────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: AppleTouchFeedback(
                      onTap: () => context.push(AppRoutes.packages),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(
                          color: _tonalSurface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(CupertinoIcons.gift,
                                size: 17, color: _champagne),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'VIP Packages',
                                style: AppTypography.sfPro(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: _ivoryText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppleTouchFeedback(
                      onTap: () => context.go(AppRoutes.menu),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                        decoration: BoxDecoration(
                          color: _tonalSurface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                            width: 0.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(CupertinoIcons.book,
                                size: 17, color: _champagne),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Explore Menu',
                                style: AppTypography.sfPro(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: _ivoryText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ],
      ),
    );
  }
}

class _ExperienceCard extends StatelessWidget {
  final Map<String, String> item;
  const _ExperienceCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 210,
      decoration: BoxDecoration(
        color: _VenueLandingScreenState._tonalSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: CachedNetworkImage(
              imageUrl: item['url']!,
              fit: BoxFit.cover,
              placeholder: (_, __) =>
                  Container(color: const Color(0xFF16161B)),
              errorWidget: (_, __, ___) =>
                  Container(color: const Color(0xFF16161B)),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.10),
                    Colors.black.withValues(alpha: 0.88),
                  ],
                  stops: const [0.35, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 12,
            left: 14,
            right: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item['category']!,
                  style: AppTypography.sfPro(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                    color: _VenueLandingScreenState._champagne,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item['title']!,
                  style: AppTypography.sfPro(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _VenueLandingScreenState._ivoryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  item['description']!,
                  style: AppTypography.sfPro(
                    fontSize: 11.5,
                    color: Colors.white70,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConciergeCircleAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ConciergeCircleAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: _VenueLandingScreenState._tonalSurface,
              shape: BoxShape.circle,
              border: Border.all(
                color: _VenueLandingScreenState._champagne
                    .withValues(alpha: 0.24),
                width: 0.6,
              ),
            ),
            child: Icon(
              icon,
              color: _VenueLandingScreenState._champagne,
              size: 19,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            label,
            style: AppTypography.sfPro(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.80),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _VenueInfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  const _VenueInfoRow({
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _VenueLandingScreenState._champagne, size: 17),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: AppTypography.sfPro(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: _VenueLandingScreenState._ivoryText,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 10),
        AppleTouchFeedback(
          onTap: onAction,
          child: Text(
            '$actionLabel ›',
            style: AppTypography.sfPro(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _VenueLandingScreenState._champagne,
            ),
          ),
        ),
      ],
    );
  }
}
