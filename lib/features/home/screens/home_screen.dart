import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/booking_model.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/bookings/providers/booking_provider.dart';
import 'package:tigerbay_app/features/home/providers/branch_gallery_provider.dart';
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/features/home/widgets/venue_dashboard_card.dart';
import 'package:tigerbay_app/features/notifications/providers/user_notifications_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';
import 'package:tigerbay_app/features/venue/screens/venue_landing_screen.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';
import 'package:tigerbay_app/shared/widgets/tiger_bay_emblem.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Apple Obsidian Ultra-Luxury Landing Hub
/// ═══════════════════════════════════════════════════════════════════════════
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const Color _obsidianBg = Color(0xFF050507);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _mutedText = Color(0xFF8E8E93);
  static const Color _champagne = Color(0xFFD4AF37);
  static const Color _tonalSurface = Color(0xFF111114);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final branchesAsync = ref.watch(branchesProvider);
    final selectedBranch = ref.watch(selectedBranchProvider);
    final profile = ref.watch(userProfileProvider);
    final tiersAsync = ref.watch(membershipTiersProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    String tierName = 'VIP MEMBER';
    final tiers =
        tiersAsync.valueOrNull ?? ContentCacheService.getCachedMembershipTiers();
    if (profile?.membershipTierId != null && tiers.isNotEmpty) {
      for (final t in tiers) {
        if (t.id == profile!.membershipTierId) {
          tierName = t.name.toUpperCase();
          break;
        }
      }
    }

    final branchList =
        branchesAsync.valueOrNull ?? ContentCacheService.getCachedBranches();
    final effectiveBranches =
        branchList.isNotEmpty ? branchList : Branch.defaultBranches;
    final currentVenue = selectedBranch ?? effectiveBranches.firstOrNull;
    if (currentVenue == null) {
      return const Scaffold(
        backgroundColor: _obsidianBg,
        body: Center(
          child: CupertinoActivityIndicator(color: _champagne),
        ),
      );
    }

    // Filter strictly for future upcoming bookings and sort by earliest first
    final bookingsAsync = ref.watch(userBookingsStreamProvider);
    final upcomingList = bookingsAsync.valueOrNull
        ?.where((b) => b.isUpcomingFuture)
        .toList()
      ?..sort((a, b) => a.fullDateTime.compareTo(b.fullDateTime));
    final upcomingBooking = upcomingList?.firstOrNull;

    return Scaffold(
      backgroundColor: _obsidianBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── 1. Effortless Black & Gold Club Header ───────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Softly Blended TigerBay Emblem (No Hard Square Outline)
                    const TigerBayEmblem(size: 44),
                    const SizedBox(width: 12),
                    // Clean Editorial Wordmark + Tappable Gold Status Line
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            label: 'TigerBay',
                            child: Image.asset(
                              'assets/images/tigerbay_wordmark.png',
                              height: 28,
                              fit: BoxFit.contain,
                              alignment: Alignment.centerLeft,
                            ),
                          ),
                          const SizedBox(height: 3),
                          AppleTouchFeedback(
                            onTap: () => context.go(AppRoutes.loyalty),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: _champagne,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    '$tierName · ${profile?.stripsBalance ?? 0} Stripes',
                                    style: AppTypography.sfPro(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                      color: _champagne,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 10,
                                  color: _champagne,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Refined Circular Utility Controls (QR, Alerts, Support Agent)
                    _TopIconPill(
                      icon: CupertinoIcons.qrcode,
                      onTap: () => context.push(AppRoutes.qrDisplay),
                    ),
                    const SizedBox(width: 8),
                    _TopIconPill(
                      icon: CupertinoIcons.bell,
                      hasDot: unreadCount > 0,
                      onTap: () => context.push(AppRoutes.notifications),
                    ),
                    const SizedBox(width: 8),
                    _TopIconPill(
                      icon: Icons.support_agent_rounded,
                      onTap: () =>
                          showCustomerSupportModal(context, currentVenue),
                    ),
                  ],
                ),
              ),
            ),

            // ── 2. Cinematic Widescreen Venue Showcase ───────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _VenueHeroShowcase(
                  venue: currentVenue,
                  onSwitchVenue: () => showVenueSelectorSheet(
                    context,
                    branches: effectiveBranches,
                    selected: currentVenue,
                    onSelected: (b) => ref
                        .read(selectedBranchProvider.notifier)
                        .changeBranch(b),
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 16)),

            // ── 3. Primary Apple Pill CTA + Quiet Concierge Dock ─────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _EditorialActionCluster(venue: currentVenue),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 18)),

            // ── 4. Upcoming Reservation Pass OR Discreet Reservations Link ───
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: upcomingBooking != null
                    ? _UpcomingBookingPass(
                        booking: upcomingBooking,
                        onTap: () => context.push(
                          '${AppRoutes.bookingDetail}/${upcomingBooking.id}',
                          extra: upcomingBooking,
                        ),
                      )
                    : _QuietReservationsLink(
                        onTap: () => context.push(AppRoutes.myBookings),
                      ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 28)),

            // ── 5. Unboxed Editorial Lounge Gallery ──────────────────────────
            SliverToBoxAdapter(
              child: _CuratedGallerySection(venue: currentVenue),
            ),

            // Clears floating bottom navigation dock
            const SliverToBoxAdapter(child: SizedBox(height: 120)),
          ],
        ),
      ),
    );
  }
}

class _TopIconPill extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool hasDot;

  const _TopIconPill({
    required this.icon,
    required this.onTap,
    this.hasDot = false,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFF121215),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: HomeScreen._champagne,
            ),
            if (hasDot)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: HomeScreen._champagne,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Cinematic Full-Bleed Venue Hero ───────────────────────────────────────────
class _VenueHeroShowcase extends StatefulWidget {
  final Branch venue;
  final VoidCallback onSwitchVenue;

  const _VenueHeroShowcase({
    required this.venue,
    required this.onSwitchVenue,
  });

  @override
  State<_VenueHeroShowcase> createState() => _VenueHeroShowcaseState();
}

class _VenueHeroShowcaseState extends State<_VenueHeroShowcase> {
  late final PageController _pageController;
  int _currentPage = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoSlide();
  }

  void _startAutoSlide() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final images = widget.venue.effectiveImages;
      if (images.length <= 1) return;
      final nextPage = (_currentPage + 1) % images.length;
      _pageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.venue.effectiveImages;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VenueLandingScreen(venue: widget.venue),
        ),
      ),
      child: Container(
        height: 248,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.09),
            width: 0.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Auto-sliding Gallery Photography
            PageView.builder(
              controller: _pageController,
              itemCount: images.length,
              onPageChanged: (idx) => setState(() => _currentPage = idx),
              itemBuilder: (context, idx) {
                return CachedNetworkImage(
                  imageUrl: images[idx],
                  fit: BoxFit.cover,
                  memCacheWidth: 1320,
                  fadeInDuration: const Duration(milliseconds: 180),
                  fadeOutDuration: const Duration(milliseconds: 120),
                  placeholder: (_, __) => Container(
                    color: HomeScreen._tonalSurface,
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: HomeScreen._tonalSurface,
                    child: const Icon(
                      CupertinoIcons.building_2_fill,
                      color: HomeScreen._champagne,
                      size: 32,
                    ),
                  ),
                );
              },
            ),

            // Cinematic Letterbox Obsidian Vignette
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.34),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.72),
                    const Color(0xFF050507).withValues(alpha: 0.96),
                  ],
                  stops: const [0.0, 0.28, 0.66, 1.0],
                ),
              ),
            ),

            // Top Frosted Controls: Live Status + Switch Lounge
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  buildLiveStatusPill(widget.venue),
                  const SizedBox(width: 8),
                  Flexible(
                    child: AppleTouchFeedback(
                      onTap: widget.onSwitchVenue,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(100),
                              border: Border.all(
                                color: HomeScreen._champagne
                                    .withValues(alpha: 0.32),
                                width: 0.6,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.venue.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.sfPro(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: HomeScreen._ivoryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  CupertinoIcons.chevron_down,
                                  color: HomeScreen._champagne,
                                  size: 12,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Cinematic Lower-Third Metadata
            Positioned(
              bottom: 16,
              left: 18,
              right: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tappable Schedule Micro-Eyebrow
                  AppleTouchFeedback(
                    onTap: () =>
                        showVenueWeeklyHoursModal(context, widget.venue),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'TODAY · ${widget.venue.todayHoursFormatted.toUpperCase()}',
                            style: AppTypography.sfPro(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.4,
                              color: HomeScreen._champagne,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          CupertinoIcons.chevron_right,
                          size: 10,
                          color: HomeScreen._champagne,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 4),

                  // Cinematic Venue Title
                  Text(
                    'TigerBay ${widget.venue.title}',
                    style: AppTypography.sfPro(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: HomeScreen._ivoryText,
                      height: 1.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 4),

                  // Quiet Address + Image Indicators Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          widget.venue.addressFormatted,
                          style: AppTypography.sfPro(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withValues(alpha: 0.68),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (images.length > 1) ...[
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            images.length,
                            (idx) => AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              margin: const EdgeInsets.only(left: 4),
                              width: _currentPage == idx ? 16 : 5,
                              height: 3,
                              decoration: BoxDecoration(
                                color: _currentPage == idx
                                    ? HomeScreen._ivoryText
                                    : Colors.white.withValues(alpha: 0.35),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                        ),
                      ],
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
}

// ── Sculpted Apple Pill CTA + Quiet 4-Item Utility Dock ───────────────────────
class _EditorialActionCluster extends StatelessWidget {
  final Branch venue;

  const _EditorialActionCluster({required this.venue});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Brushed Champagne Gold Primary Pill CTA (Black & Gold Luxury)
        AppleTouchFeedback(
          onTap: () {
            HapticFeedback.mediumImpact();
            context.push(AppRoutes.booking);
          },
          child: Container(
            height: 52,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE5C068),
                  Color(0xFFD4AF37),
                  Color(0xFFB38927),
                ],
              ),
              borderRadius: BorderRadius.circular(100),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFD4AF37).withValues(alpha: 0.24),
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
                  size: 18,
                  color: Color(0xFF050507),
                ),
                const SizedBox(width: 9),
                Text(
                  'Reserve a Table',
                  style: AppTypography.sfPro(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                    color: const Color(0xFF050507),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Quiet Tonal Utility Dock (Zero Heavy Borders)
        Row(
          children: [
            Expanded(
              child: _QuietUtilityPill(
                icon: CupertinoIcons.phone,
                label: 'Call',
                onTap: () => launchVenueCall(context, venue),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuietUtilityPill(
                icon: CupertinoIcons.chat_bubble,
                label: 'WhatsApp',
                onTap: () => launchVenueWhatsApp(context, venue),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuietUtilityPill(
                icon: CupertinoIcons.camera,
                label: 'Socials',
                onTap: () => launchVenueSocials(context, venue),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuietUtilityPill(
                icon: CupertinoIcons.location,
                label: 'Directions',
                onTap: () => launchVenueDirections(context, venue),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuietUtilityPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuietUtilityPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFF111114),
              shape: BoxShape.circle,
              border: Border.all(
                color: HomeScreen._champagne.withValues(alpha: 0.24),
                width: 0.6,
              ),
            ),
            child: Icon(
              icon,
              size: 19,
              color: HomeScreen._champagne,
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

// ── Quiet Unboxed Reservations Entry ──────────────────────────────────────────
class _QuietReservationsLink extends StatelessWidget {
  final VoidCallback onTap;

  const _QuietReservationsLink({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            const Icon(
              CupertinoIcons.ticket,
              size: 16,
              color: HomeScreen._champagne,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'My Reservations',
                style: AppTypography.sfPro(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: HomeScreen._ivoryText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'View All',
              style: AppTypography.sfPro(
                fontSize: 12.5,
                fontWeight: FontWeight.w400,
                color: HomeScreen._mutedText,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              CupertinoIcons.chevron_right,
              size: 13,
              color: HomeScreen._mutedText,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Upcoming Booking Pass (Apple Wallet Minimalism) ───────────────────────────
class _UpcomingBookingPass extends StatelessWidget {
  final BookingModel booking;
  final VoidCallback onTap;

  const _UpcomingBookingPass({
    required this.booking,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: HomeScreen._tonalSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: HomeScreen._champagne.withValues(alpha: 0.25),
            width: 0.6,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 3,
              height: 40,
              decoration: BoxDecoration(
                color: HomeScreen._champagne,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'CONFIRMED',
                        style: AppTypography.sfPro(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          booking.branchName,
                          style: AppTypography.sfPro(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: HomeScreen._champagne,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${booking.formattedDate} at ${booking.formattedTime}',
                    style: AppTypography.sfPro(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: HomeScreen._ivoryText,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '${booking.guestCount} Guests · Tap for reservation pass',
                    style: AppTypography.sfPro(
                      fontSize: 12,
                      color: HomeScreen._mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              CupertinoIcons.chevron_right,
              color: HomeScreen._mutedText,
              size: 15,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Unboxed Curated Editorial Gallery ─────────────────────────────────────────
class _CuratedGallerySection extends ConsumerWidget {
  final Branch venue;

  const _CuratedGallerySection({required this.venue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final galleryAsync = ref.watch(branchGalleryProvider(venue.id));
    final items = galleryAsync.valueOrNull ??
        ContentCacheService.getCachedGallery(venue.id);

    if (items.isEmpty) {
      if (galleryAsync.isLoading) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            height: 220,
            decoration: BoxDecoration(
              color: HomeScreen._tonalSurface,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final cards = items
        .map(
          (item) => _GalleryCardData(
            title: item.title,
            subtitle: item.subtitle,
            badge:
                item.category.toUpperCase() == 'AMBIANCE' ? '' : item.category,
            imageUrl: item.imageUrl,
            videoUrl: item.videoUrl,
          ),
        )
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'THE ATMOSPHERE',
                    style: AppTypography.sfPro(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.6,
                      color: HomeScreen._champagne,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Inside TigerBay',
                    style: AppTypography.sfPro(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: HomeScreen._ivoryText,
                    ),
                  ),
                ],
              ),
              AppleTouchFeedback(
                onTap: () => context.go(AppRoutes.whatsOn),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "What's On",
                        style: AppTypography.sfPro(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: HomeScreen._mutedText,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        CupertinoIcons.chevron_right,
                        size: 13,
                        color: HomeScreen._mutedText,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 268,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: cards.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, idx) => _GalleryPhotoCard(card: cards[idx]),
          ),
        ),
      ],
    );
  }
}

class _GalleryCardData {
  final String title;
  final String subtitle;
  final String badge;
  final String imageUrl;
  final String videoUrl;

  const _GalleryCardData({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.imageUrl,
    this.videoUrl = '',
  });

  bool get hasVideo => videoUrl.trim().isNotEmpty;
}

class _GalleryPhotoCard extends StatefulWidget {
  final _GalleryCardData card;

  const _GalleryPhotoCard({required this.card});

  @override
  State<_GalleryPhotoCard> createState() => _GalleryPhotoCardState();
}

class _GalleryPhotoCardState extends State<_GalleryPhotoCard> {
  VideoPlayerController? _videoController;
  bool _isVideoReady = false;

  @override
  void initState() {
    super.initState();
    _initVideoIfNeeded();
  }

  @override
  void didUpdateWidget(covariant _GalleryPhotoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.videoUrl != widget.card.videoUrl) {
      _disposeVideo();
      _initVideoIfNeeded();
    }
  }

  Future<void> _initVideoIfNeeded() async {
    if (!widget.card.hasVideo) return;
    final uri = Uri.tryParse(widget.card.videoUrl.trim());
    if (uri == null) return;

    final controller = VideoPlayerController.networkUrl(uri);
    _videoController = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0.0);
      await controller.play();
      if (mounted && _videoController == controller) {
        setState(() => _isVideoReady = true);
      }
    } catch (_) {
      // Fall back to imageUrl if video fails to load
    }
  }

  void _disposeVideo() {
    _videoController?.dispose();
    _videoController = null;
    _isVideoReady = false;
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _videoController;
    final double cardHeight = 268.0;
    final double videoAspect =
        (_isVideoReady && controller != null && controller.value.aspectRatio > 0)
            ? controller.value.aspectRatio
            : 0.0;
    final double cardWidth =
        videoAspect > 0 ? (cardHeight * videoAspect) : 215.0;

    return AppleTouchFeedback(
      onTap: () => _showPhotoDetailModal(context, widget.card),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: cardWidth,
        height: cardHeight,
        decoration: BoxDecoration(
          color: HomeScreen._tonalSurface,
          borderRadius: BorderRadius.circular(22),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            if (_isVideoReady && controller != null)
              Positioned.fill(
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              )
            else if (widget.card.imageUrl.isNotEmpty)
              Positioned.fill(
                child: CachedNetworkImage(
                  imageUrl: widget.card.imageUrl,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  memCacheWidth: 640,
                  fadeInDuration: const Duration(milliseconds: 180),
                  fadeOutDuration: const Duration(milliseconds: 120),
                  placeholder: (_, __) => Container(
                    color: HomeScreen._tonalSurface,
                  ),
                  errorWidget: (_, __, ___) => Container(
                    color: HomeScreen._tonalSurface,
                    child: const Icon(
                      CupertinoIcons.photo,
                      color: Colors.white24,
                    ),
                  ),
                ),
              ),
            if (widget.card.hasVideo)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.55),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    CupertinoIcons.play_fill,
                    color: HomeScreen._champagne,
                    size: 12,
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.86),
                    ],
                    stops: const [0.45, 1.0],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.card.badge.isNotEmpty) ...[
                    Text(
                      widget.card.badge,
                      style: AppTypography.sfPro(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                        color: HomeScreen._champagne,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    widget.card.title,
                    style: AppTypography.sfPro(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.3,
                      color: HomeScreen._ivoryText,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (widget.card.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      widget.card.subtitle,
                      style: AppTypography.sfPro(
                        fontSize: 11.5,
                        color: Colors.white.withValues(alpha: 0.68),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void _showPhotoDetailModal(BuildContext context, _GalleryCardData card) {
  HapticFeedback.lightImpact();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF121215),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _GalleryDetailModalBody(card: card),
  );
}

class _GalleryDetailModalBody extends StatefulWidget {
  final _GalleryCardData card;

  const _GalleryDetailModalBody({required this.card});

  @override
  State<_GalleryDetailModalBody> createState() =>
      _GalleryDetailModalBodyState();
}

class _GalleryDetailModalBodyState extends State<_GalleryDetailModalBody> {
  VideoPlayerController? _controller;
  bool _isReady = false;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _initModalVideo();
  }

  Future<void> _initModalVideo() async {
    if (!widget.card.hasVideo) return;
    final uri = Uri.tryParse(widget.card.videoUrl.trim());
    if (uri == null) return;

    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(1.0);
      await controller.play();
      if (mounted && _controller == controller) {
        setState(() => _isReady = true);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.65,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: (_isReady && controller != null)
                      ? GestureDetector(
                          onTap: () {
                            setState(() {
                              if (controller.value.isPlaying) {
                                controller.pause();
                              } else {
                                controller.play();
                              }
                            });
                          },
                          child: Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              AspectRatio(
                                aspectRatio: controller.value.aspectRatio,
                                child: VideoPlayer(controller),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _isMuted = !_isMuted;
                                      controller.setVolume(_isMuted ? 0.0 : 1.0);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.65),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _isMuted
                                          ? CupertinoIcons.volume_off
                                          : CupertinoIcons.volume_up,
                                      color: HomeScreen._champagne,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : CachedNetworkImage(
                          imageUrl: widget.card.imageUrl,
                          fit: BoxFit.contain,
                          memCacheWidth: 1080,
                          fadeInDuration: const Duration(milliseconds: 180),
                          placeholder: (_, __) => Container(
                            height: 220,
                            width: double.infinity,
                            color: HomeScreen._tonalSurface,
                          ),
                          errorWidget: (_, __, ___) => Container(
                            height: 220,
                            width: double.infinity,
                            color: HomeScreen._tonalSurface,
                            child: const Icon(
                              CupertinoIcons.photo,
                              color: Colors.white24,
                            ),
                          ),
                        ),
                ),
              ),
            ),
            if (widget.card.badge.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                widget.card.badge,
                style: AppTypography.sfPro(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                  color: HomeScreen._champagne,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              widget.card.title,
              style: AppTypography.sfPro(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: HomeScreen._ivoryText,
              ),
            ),
            if (widget.card.subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                widget.card.subtitle,
                style: AppTypography.sfPro(
                  fontSize: 14,
                  color: HomeScreen._mutedText,
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

// ── Apple-Style Venue Selector Bottom Sheet ───────────────────────────────────
void showVenueSelectorSheet(
  BuildContext context, {
  required List<Branch> branches,
  required Branch? selected,
  required ValueChanged<Branch> onSelected,
}) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF121215),
    barrierColor: Colors.black.withValues(alpha: 0.8),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetCtx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'LOUNGES',
              style: AppTypography.sfPro(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.6,
                color: HomeScreen._champagne,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Select a TigerBay Venue',
              style: AppTypography.sfPro(
                color: HomeScreen._ivoryText,
                fontSize: 21,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 18),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: branches.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (ctx, index) {
                  final b = branches[index];
                  final bool isSelected = selected?.id == b.id;
                  return AppleTouchFeedback(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onSelected(b);
                      Navigator.pop(sheetCtx);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? HomeScreen._champagne.withValues(alpha: 0.12)
                            : const Color(0xFF1A1A1E),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? HomeScreen._champagne.withValues(alpha: 0.5)
                              : Colors.white.withValues(alpha: 0.06),
                          width: isSelected ? 1.0 : 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        b.title,
                                        style: AppTypography.sfPro(
                                          color: HomeScreen._ivoryText,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          fontSize: 16,
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    buildLiveStatusPill(b, isCompact: true),
                                  ],
                                ),
                                if (b.city != null && b.city!.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    b.city!,
                                    style: AppTypography.sfPro(
                                      color: isSelected
                                          ? HomeScreen._champagne
                                          : HomeScreen._mutedText,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isSelected)
                            const Icon(
                              CupertinoIcons.checkmark_circle_fill,
                              color: HomeScreen._champagne,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}