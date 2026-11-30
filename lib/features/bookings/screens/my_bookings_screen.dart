import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/booking_model.dart';
import '../../../data/models/branch_model.dart';
import '../../../features/home/providers/home_provider.dart';
import '../../../shared/widgets/apple_touch_feedback.dart';
import '../../../shared/widgets/tiger_bay_emblem.dart';
import '../providers/booking_provider.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Luxury Reservations Screen (Tier-1 Benchmark)
/// ═══════════════════════════════════════════════════════════════════════════
class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _venueFilter = 'All Lounges';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        HapticFeedback.selectionClick();
      }
    });
    Future.microtask(() async {
      try {
        await Supabase.instance.client.functions
            .invoke('sync-collins-bookings')
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bookingsAsync = ref.watch(userBookingsStreamProvider);
    final branchesAsync = ref.watch(branchesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top Header (Seamless Obsidian Black & Gold) ───────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Row(
                children: [
                  if (Navigator.of(context).canPop()) ...[
                    AppleTouchFeedback(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(AppRoutes.home);
                        }
                      },
                      child: Container(
                        margin: const EdgeInsets.only(right: 12),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0xFF111114),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                            width: 0.5,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            CupertinoIcons.chevron_back,
                            size: 16,
                            color: Color(0xFFF5F5F7),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.only(right: 11),
                      child: TigerBayEmblem(
                        size: 38,
                        fallbackIcon: CupertinoIcons.calendar,
                      ),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      'Reservations',
                      style: AppTypography.sfPro(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: const Color(0xFFF5F5F7),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // ── Dynamic Lounge Filter ──────────────────────────────────
                  branchesAsync.maybeWhen(
                    data: (branches) => _buildVenueDropdown(branches),
                    orElse: () => _buildVenueDropdown(const []),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Apple Segmented Tab Selector ───────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFF111114),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 0.5,
                    ),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelStyle: AppTypography.sfPro(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFF5F5F7),
                  ),
                  unselectedLabelStyle: AppTypography.sfPro(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: const Color(0xFF8E8E93),
                  ),
                  labelColor: const Color(0xFFF5F5F7),
                  unselectedLabelColor: const Color(0xFF8E8E93),
                  dividerColor: Colors.transparent,
                  tabs: const [
                    Tab(text: 'Upcoming'),
                    Tab(text: 'Past'),
                    Tab(text: 'Cancelled'),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // ── Reservations List Content ───────────────────────────────────
            Expanded(
              child: RefreshIndicator(
                color: AppColors.gold,
                backgroundColor: AppColors.surface,
                onRefresh: () async {
                  HapticFeedback.lightImpact();
                  try {
                    await Supabase.instance.client.functions.invoke(
                      'sync-collins-bookings',
                    );
                  } catch (_) {}
                  ref.invalidate(userBookingsStreamProvider);
                },
                child: bookingsAsync.when(
                  data: (allBookings) {
                    // Apply venue filter if set
                    final filtered = _venueFilter == 'All Lounges'
                        ? allBookings
                        : allBookings.where((b) {
                            return b.branchName.toLowerCase().contains(
                                  _venueFilter.toLowerCase(),
                                );
                          }).toList();

                    final upcoming = filtered
                        .where((b) => b.status == BookingStatus.upcoming)
                        .toList();
                    final past = filtered
                        .where((b) => b.status == BookingStatus.past)
                        .toList();
                    final cancelled = filtered
                        .where((b) => b.status == BookingStatus.cancelled)
                        .toList();

                    return TabBarView(
                      controller: _tabController,
                      children: [
                        _BookingList(
                          bookings: upcoming,
                          label: 'UPCOMING RESERVATIONS',
                          status: BookingStatus.upcoming,
                        ),
                        _BookingList(
                          bookings: past,
                          label: 'PREVIOUS VISITS',
                          status: BookingStatus.past,
                        ),
                        _BookingList(
                          bookings: cancelled,
                          label: 'CANCELLED BOOKINGS',
                          status: BookingStatus.cancelled,
                        ),
                      ],
                    );
                  },
                  loading: () => const Center(
                    child: CupertinoActivityIndicator(
                      color: Color(0xFFD4AF37),
                    ),
                  ),
                  error: (_, __) => _fallbackList(),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: AppleTouchFeedback(
        onTap: () {
          HapticFeedback.mediumImpact();
          context.push(AppRoutes.booking);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFFE5C068),
                Color(0xFFD4AF37),
                Color(0xFFB38927),
              ],
            ),
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.plus,
                  color: Color(0xFF050507), size: 17),
              const SizedBox(width: 8),
              Text(
                'Reserve a Table',
                style: AppTypography.sfPro(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF050507),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVenueDropdown(List<Branch> branches) {
    final loungeItems = <String>['All Lounges'];
    for (final b in branches) {
      if (b.title.isNotEmpty && !loungeItems.contains(b.title)) {
        loungeItems.add(b.title);
      }
    }
    // Fallback if empty
    if (loungeItems.length == 1) {
      loungeItems.addAll(['Kingsbury', 'Hanger Lane']);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF111114),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.5,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: loungeItems.contains(_venueFilter) ? _venueFilter : 'All Lounges',
          isDense: true,
          dropdownColor: const Color(0xFF16161B),
          icon: const Icon(
            CupertinoIcons.chevron_down,
            size: 13,
            color: Color(0xFFD4AF37),
          ),
          style: AppTypography.sfPro(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFD4AF37),
          ),
          onChanged: (v) {
            HapticFeedback.lightImpact();
            setState(() => _venueFilter = v ?? 'All Lounges');
          },
          items: loungeItems.map((name) {
            return DropdownMenuItem<String>(
              value: name,
              child: Text(
                name,
                style: AppTypography.sfPro(
                  color: const Color(0xFFF5F5F7),
                  fontSize: 13,
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _fallbackList() {
    return TabBarView(
      controller: _tabController,
      children: const [
        _BookingList(
          bookings: [],
          label: 'UPCOMING RESERVATIONS',
          status: BookingStatus.upcoming,
        ),
        _BookingList(
          bookings: [],
          label: 'PREVIOUS VISITS',
          status: BookingStatus.past,
        ),
        _BookingList(
          bookings: [],
          label: 'CANCELLED BOOKINGS',
          status: BookingStatus.cancelled,
        ),
      ],
    );
  }
}

// ── Booking List Widget ───────────────────────────────────────────────────────

class _BookingList extends StatelessWidget {
  final List<BookingModel> bookings;
  final String label;
  final BookingStatus status;

  const _BookingList({
    required this.bookings,
    required this.label,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return _buildEmpty(context);
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 88),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        ...bookings.map(
          (b) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _BookingCard(booking: b),
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final String title;
    final String description;
    final IconData icon;

    switch (status) {
      case BookingStatus.upcoming:
        title = 'No Upcoming Reservations';
        description =
            'Reserve a VIP table, private dining booth, or shisha lounge spot with instant confirmation.';
        icon = CupertinoIcons.calendar_badge_plus;
      case BookingStatus.past:
        title = 'No Past Reservations';
        description =
            'Your previous dining and lounge experiences at Tiger Bay will appear here.';
        icon = CupertinoIcons.clock;
      case BookingStatus.cancelled:
        title = 'No Cancelled Reservations';
        description = 'You currently have no cancelled bookings.';
        icon = CupertinoIcons.clear_circled;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF111114),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.5,
                ),
              ),
              child: Icon(
                icon,
                size: 30,
                color: const Color(0xFFD4AF37),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.sfPro(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFF5F5F7),
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTypography.sfPro(
                fontSize: 13.5,
                color: const Color(0xFF8E8E93),
                height: 1.45,
              ),
            ),
            if (status == BookingStatus.upcoming) ...[
              const SizedBox(height: 24),
              AppleTouchFeedback(
                onTap: () {
                  HapticFeedback.lightImpact();
                  context.push(AppRoutes.booking);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF111114),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
                      width: 0.6,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.compass,
                        size: 16,
                        color: Color(0xFFD4AF37),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Explore Lounges',
                        style: AppTypography.sfPro(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFF5F5F7),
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
}

// ── Luxury Booking Card ───────────────────────────────────────────────────────

class _BookingCard extends StatelessWidget {
  final BookingModel booking;
  const _BookingCard({required this.booking});

  static const _months = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: () {
        HapticFeedback.lightImpact();
        context.push(
          '${AppRoutes.bookingDetail}/${booking.id}',
          extra: booking,
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header Row: Venue Name & Status Capsule ───────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      booking.branchName.isEmpty
                          ? 'Tiger Bay Lounge'
                          : booking.branchName,
                      style: AppTypography.sfPro(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5F5F7),
                        letterSpacing: -0.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildStatusPill(booking.status),
                ],
              ),

              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Divider(
                  color: Colors.white.withValues(alpha: 0.08),
                  height: 1,
                ),
              ),

              // ── Details Row: Date, Time, Guests ────────────────────────
              Row(
                children: [
                  // Date
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          CupertinoIcons.calendar,
                          size: 14,
                          color: Color(0xFFD4AF37),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            '${booking.bookingDate.day} ${_months[booking.bookingDate.month]} ${booking.bookingDate.year}',
                            style: AppTypography.sfPro(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFF5F5F7),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Time
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.time,
                        size: 14,
                        color: Color(0xFFD4AF37),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        booking.bookingTime,
                        style: AppTypography.sfPro(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFF5F5F7),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(width: 14),

                  // Guests
                  Row(
                    children: [
                      const Icon(
                        CupertinoIcons.person_2,
                        size: 14,
                        color: Color(0xFFD4AF37),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${booking.guestCount}',
                        style: AppTypography.sfPro(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFF5F5F7),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(width: 10),

                  // Trailing Chevron
                  const Icon(
                    CupertinoIcons.chevron_forward,
                    size: 15,
                    color: Color(0xFF8E8E93),
                  ),
                ],
              ),

              if (booking.specialRequests != null &&
                  booking.specialRequests!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        CupertinoIcons.chat_bubble_text,
                        size: 12,
                        color: Color(0xFF8E8E93),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          booking.specialRequests!.trim(),
                          style: AppTypography.sfPro(
                            fontSize: 11.5,
                            color: const Color(0xFF8E8E93),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(BookingStatus status) {
    final Color badgeColor;
    final String label;

    switch (status) {
      case BookingStatus.upcoming:
        badgeColor = AppColors.success;
        label = 'CONFIRMED';
      case BookingStatus.past:
        badgeColor = const Color(0xFF8E8E93);
        label = 'VISITED';
      case BookingStatus.cancelled:
        badgeColor = AppColors.error;
        label = 'CANCELLED';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.32),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.sfPro(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}
