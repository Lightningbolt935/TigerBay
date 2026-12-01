import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/data/models/package_model.dart';
import 'package:tigerbay_app/features/contact/screens/contact_us_screen.dart';
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/features/packages/providers/packages_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';
import 'package:tigerbay_app/shared/widgets/tiger_bay_emblem.dart';

class PackagesScreen extends ConsumerWidget {
  const PackagesScreen({super.key});

  static const Color _obsidianBg = Color(0xFF050507);
  static const Color _tonalSurface = Color(0xFF111114);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _champagne = Color(0xFFD4AF37);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedBranch = ref.watch(selectedBranchProvider);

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
                  child: TigerBayEmblem(
                    size: 38,
                    fallbackIcon: CupertinoIcons.gift,
                  ),
                ),
              ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'VIP Packages',
              style: AppTypography.sfPro(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: _ivoryText,
              ),
            ),
            Text(
              'PRIVATE CELEBRATIONS',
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
                initialEnquiryType: 'VIP Lounge Package',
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
      body: const PackagesViewContent(),
    );
  }
}

class PackagesViewContent extends ConsumerWidget {
  final bool isOffers;

  const PackagesViewContent({super.key, this.isOffers = false});

  static const Color _tonalSurface = Color(0xFF111114);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _mutedText = Color(0xFF8E8E93);
  static const Color _champagne = Color(0xFFD4AF37);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedBranch = ref.watch(selectedBranchProvider);
    final itemsAsync = ref.watch(
      isOffers
          ? offersProvider(selectedBranch?.id)
          : packagesProvider(selectedBranch?.id),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (selectedBranch != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Text(
              isOffers
                  ? 'EXCLUSIVE OFFERS FOR TIGERBAY ${selectedBranch.title.toUpperCase()}'
                  : 'CURATED FOR TIGERBAY ${selectedBranch.title.toUpperCase()}',
              style: AppTypography.sfPro(
                fontSize: 10.5,
                color: _champagne,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
              ),
            ),
          ),
        Expanded(
          child: itemsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(
                  color: _champagne, strokeWidth: 2),
            ),
            error: (err, _) => Center(
              child: Text(
                isOffers
                    ? 'Could not load offers'
                    : 'Could not load packages',
                style: AppTypography.sfPro(color: _mutedText),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return Center(
                  child: Text(
                    isOffers
                        ? 'No offers available for this branch yet.'
                        : 'No packages listed for this branch yet.',
                    style: AppTypography.sfPro(color: _mutedText),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                physics: const BouncingScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 18),
                itemBuilder: (context, index) {
                  final pkg = items[index];
                  return _PackageCard(
                    package: pkg,
                    branch: selectedBranch,
                    isOffer: isOffers,
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PackageCard extends StatelessWidget {
  final PackageModel package;
  final Branch? branch;
  final bool isOffer;

  const _PackageCard({
    required this.package,
    this.branch,
    this.isOffer = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: PackagesViewContent._tonalSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: package.badge != null
              ? PackagesViewContent._champagne.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.08),
          width: 0.6,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              SizedBox(
                height: 180,
                width: double.infinity,
                child: CachedNetworkImage(
                  imageUrl: package.imageUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 960,
                  fadeInDuration: const Duration(milliseconds: 180),
                  placeholder: (_, __) =>
                      Container(color: const Color(0xFF17171B)),
                  errorWidget: (_, __, ___) => Container(
                    color: const Color(0xFF17171B),
                    child: const Center(
                      child: Icon(CupertinoIcons.gift,
                          color: PackagesViewContent._champagne, size: 36),
                    ),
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
                        PackagesViewContent._tonalSurface.withValues(alpha: 0.96),
                      ],
                      stops: const [0.35, 1.0],
                    ),
                  ),
                ),
              ),
              if (package.badge != null)
                Positioned(
                  top: 14,
                  left: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: PackagesViewContent._champagne,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      package.badge!,
                      style: AppTypography.sfPro(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              if (package.priceFormatted.isNotEmpty)
                Positioned(
                  bottom: 12,
                  right: 16,
                  child: Text(
                    package.priceFormatted,
                    style: AppTypography.sfPro(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.5,
                      color: PackagesViewContent._champagne,
                    ),
                  ),
                ),
              if (package.guestCount.isNotEmpty)
                Positioned(
                  bottom: 14,
                  left: 16,
                  child: Row(
                    children: [
                      const Icon(CupertinoIcons.person_2,
                          color: PackagesViewContent._ivoryText, size: 15),
                      const SizedBox(width: 6),
                      Text(
                        package.guestCount,
                        style: AppTypography.sfPro(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: PackagesViewContent._ivoryText,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  package.title,
                  style: AppTypography.sfPro(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: PackagesViewContent._ivoryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  package.subtitle,
                  style: AppTypography.sfPro(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: PackagesViewContent._champagne,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  package.description,
                  style: AppTypography.sfPro(
                    fontSize: 13,
                    color: PackagesViewContent._mutedText,
                    height: 1.45,
                  ),
                ),
                if (package.inclusions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'INCLUDED',
                    style: AppTypography.sfPro(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: PackagesViewContent._mutedText,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...package.inclusions.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 3),
                            child: Icon(
                              CupertinoIcons.checkmark_alt,
                              size: 13,
                              color: PackagesViewContent._champagne,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              item,
                              style: AppTypography.sfPro(
                                fontSize: 12.5,
                                color: PackagesViewContent._ivoryText,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                AppleTouchFeedback(
                  onTap: () => showContactUsModal(
                    context,
                    initialVenue: branch,
                    initialPackage: (isOffer &&
                            (package.enquiryMessage ?? '').isNotEmpty)
                        ? '${package.title} — ${package.enquiryMessage}'
                        : package.title,
                    initialEnquiryType:
                        isOffer ? 'VIP Offer' : 'VIP Lounge Package',
                  ),
                  child: Container(
                    width: double.infinity,
                    height: 46,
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
                        isOffer ? 'Enquire Offer' : 'Enquire Package',
                        style: AppTypography.sfPro(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: const Color(0xFF050507),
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
    );
  }
}
