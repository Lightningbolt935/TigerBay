import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/whats_on_event_model.dart';
import 'package:tigerbay_app/features/contact/screens/contact_us_screen.dart';
import 'package:tigerbay_app/features/events/providers/whats_on_provider.dart';
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/features/packages/screens/packages_screen.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';
import 'package:tigerbay_app/shared/widgets/tiger_bay_emblem.dart';

class WhatsOnScreen extends ConsumerStatefulWidget {
  const WhatsOnScreen({super.key});

  @override
  ConsumerState<WhatsOnScreen> createState() => _WhatsOnScreenState();
}

class _WhatsOnScreenState extends ConsumerState<WhatsOnScreen> {
  static const Color _obsidianBg = Color(0xFF050507);
  static const Color _tonalSurface = Color(0xFF111114);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _mutedText = Color(0xFF8E8E93);
  static const Color _champagne = Color(0xFFD4AF37);

  int _selectedSegment = 0; // 0 = What's On, 1 = VIP Packages
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final selectedBranch = ref.watch(selectedBranchProvider);
    final eventsAsync = ref.watch(whatsOnEventsProvider(selectedBranch?.id));

    // Derive distinct categories dynamically from the live Supabase rows
    final dynamicCategories = <String>{'All'};
    final loadedEvents = eventsAsync.asData?.value ?? const <WhatsOnEvent>[];
    for (final event in loadedEvents) {
      if (event.category.trim().isNotEmpty) {
        dynamicCategories.add(event.category.trim());
      }
    }
    final categoryList = dynamicCategories.toList();
    final activeCategory =
        categoryList.contains(_selectedCategory) ? _selectedCategory : 'All';

    return Scaffold(
      backgroundColor: _obsidianBg,
      appBar: AppBar(
        backgroundColor: _obsidianBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 68,
        leading: Navigator.of(context).canPop()
            ? Padding(
                padding: const EdgeInsets.only(left: 14, top: 8, bottom: 8),
                child: AppleTouchFeedback(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _tonalSurface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: const Icon(CupertinoIcons.chevron_back,
                        color: _ivoryText, size: 16),
                  ),
                ),
              )
            : const Padding(
                padding: EdgeInsets.only(left: 20),
                child: Center(
                  child: TigerBayEmblem(size: 38),
                ),
              ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _selectedSegment == 0 ? "What's On" : 'VIP Packages',
              style: AppTypography.sfPro(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: _ivoryText,
              ),
            ),
            Text(
              'TIGERBAY CURATED EVENTS',
              style: AppTypography.sfPro(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.5,
                color: _champagne,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 18),
            child: AppleTouchFeedback(
              onTap: () => showContactUsModal(
                context,
                initialVenue: selectedBranch,
                initialEnquiryType: 'General Enquiry',
              ),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _tonalSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: const Icon(
                  Icons.support_agent_rounded,
                  color: _champagne,
                  size: 17,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Black & Gold Segmented Control ──
          Container(
            color: _obsidianBg,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Container(
              height: 42,
              padding: const EdgeInsets.all(3.5),
              decoration: BoxDecoration(
                color: _tonalSurface,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: AppleTouchFeedback(
                      onTap: () {
                        if (_selectedSegment != 0) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedSegment = 0);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          gradient: _selectedSegment == 0
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFE5C068),
                                    Color(0xFFB38927),
                                  ],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          "What's On",
                          style: AppTypography.sfPro(
                            fontSize: 13,
                            fontWeight: _selectedSegment == 0
                                ? FontWeight.w700
                                : FontWeight.w500,
                            letterSpacing: -0.2,
                            color: _selectedSegment == 0
                                ? const Color(0xFF050507)
                                : _mutedText,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: AppleTouchFeedback(
                      onTap: () {
                        if (_selectedSegment != 1) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedSegment = 1);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        decoration: BoxDecoration(
                          gradient: _selectedSegment == 1
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFE5C068),
                                    Color(0xFFB38927),
                                  ],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'VIP Packages',
                          style: AppTypography.sfPro(
                            fontSize: 13,
                            fontWeight: _selectedSegment == 1
                                ? FontWeight.w700
                                : FontWeight.w500,
                            letterSpacing: -0.2,
                            color: _selectedSegment == 1
                                ? const Color(0xFF050507)
                                : _mutedText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_selectedSegment == 1)
            const Expanded(child: PackagesViewContent())
          else ...[
            // ── Venue Indicator & Category Filter Pills ───────────────────
            if (selectedBranch != null || categoryList.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (selectedBranch != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          'TIGERBAY ${selectedBranch.title.toUpperCase()}',
                          style: AppTypography.sfPro(
                            fontSize: 10.5,
                            color: _champagne,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ),
                    if (categoryList.length > 1) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: categoryList.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final cat = categoryList[index];
                            final isSelected = activeCategory == cat;
                            return AppleTouchFeedback(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _selectedCategory = cat);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  gradient: isSelected
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFFE5C068),
                                            Color(0xFFB38927),
                                          ],
                                        )
                                      : null,
                                  color: isSelected ? null : _tonalSurface,
                                  borderRadius: BorderRadius.circular(100),
                                  border: Border.all(
                                    color: isSelected
                                        ? _champagne
                                        : Colors.white.withValues(alpha: 0.08),
                                    width: 0.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    cat,
                                    style: AppTypography.sfPro(
                                      fontSize: 12,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: isSelected
                                          ? const Color(0xFF050507)
                                          : _mutedText,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // ── Events List ────────────────────────────────────────────────
            Expanded(
              child: eventsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: _champagne, strokeWidth: 2),
                ),
                error: (err, _) => Center(
                  child: Text(
                    'Could not load events',
                    style: AppTypography.sfPro(color: _mutedText),
                  ),
                ),
                data: (events) {
                  final filtered = activeCategory == 'All'
                      ? events
                      : events
                          .where((e) =>
                              e.category.toLowerCase() ==
                              activeCategory.toLowerCase())
                          .toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.sparkles,
                              size: 38,
                              color: Colors.white.withValues(alpha: 0.25)),
                          const SizedBox(height: 12),
                          Text(
                            'No events available right now',
                            style: AppTypography.sfPro(
                              color: _mutedText,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                    physics: const BouncingScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 18),
                    itemBuilder: (context, index) {
                      final event = filtered[index];
                      return _WhatsOnCard(
                        event: event,
                        branch: selectedBranch,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WhatsOnCard extends StatelessWidget {
  final WhatsOnEvent event;
  final Branch? branch;

  const _WhatsOnCard({
    required this.event,
    this.branch,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _WhatsOnScreenState._tonalSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Event Image Banner with Date Tag ──
          Stack(
            children: [
              SizedBox(
                height: 185,
                width: double.infinity,
                child: event.imageUrl.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: event.imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 960,
                        fadeInDuration: const Duration(milliseconds: 180),
                        placeholder: (_, __) =>
                            Container(color: const Color(0xFF17171B)),
                        errorWidget: (_, __, ___) => Container(
                          color: const Color(0xFF17171B),
                          child: const Center(
                            child: Icon(CupertinoIcons.sparkles,
                                color: _WhatsOnScreenState._champagne, size: 36),
                          ),
                        ),
                      )
                    : Container(
                        color: const Color(0xFF17171B),
                        child: const Center(
                          child: Icon(CupertinoIcons.sparkles,
                              color: _WhatsOnScreenState._champagne, size: 36),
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
                        _WhatsOnScreenState._tonalSurface.withValues(alpha: 0.94),
                      ],
                      stops: const [0.35, 1.0],
                    ),
                  ),
                ),
              ),
              // Category Chip
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    event.category.toUpperCase(),
                    style: AppTypography.sfPro(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: _WhatsOnScreenState._champagne,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ),
              // Time Badge
              Positioned(
                bottom: 12,
                left: 16,
                child: Text(
                  '${event.dateFormatted} · ${event.timeFormatted}',
                  style: AppTypography.sfPro(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _WhatsOnScreenState._champagne,
                  ),
                ),
              ),
            ],
          ),

          // ── Event Details & Actions ──
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: AppTypography.sfPro(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: _WhatsOnScreenState._ivoryText,
                  ),
                ),
                if (event.subtitle.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    event.subtitle,
                    style: AppTypography.sfPro(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _WhatsOnScreenState._champagne,
                    ),
                  ),
                ],
                if (event.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    event.description,
                    style: AppTypography.sfPro(
                      fontSize: 13,
                      color: _WhatsOnScreenState._mutedText,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppleTouchFeedback(
                        onTap: () => context.push(AppRoutes.booking),
                        child: Container(
                          height: 44,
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
                              'Reserve Table',
                              style: AppTypography.sfPro(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                color: const Color(0xFF050507),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    AppleTouchFeedback(
                      onTap: () => showContactUsModal(
                        context,
                        initialVenue: branch,
                        initialEnquiryType: 'Table Reservation',
                      ),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                            width: 0.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'Enquire',
                            style: AppTypography.sfPro(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: _WhatsOnScreenState._ivoryText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
