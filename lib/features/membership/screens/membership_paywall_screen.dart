import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/core/services/stripe_service.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/features/auth/providers/auth_provider.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';
import 'package:tigerbay_app/shared/widgets/luxury_celebration_dialog.dart';
import 'package:tigerbay_app/shared/widgets/tiger_bay_emblem.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Membership Paywall Screen
/// ═══════════════════════════════════════════════════════════════════════════
/// Hard gate for inactive users. Displays 5 premium tier cards with pricing,
/// Strips earning rate, benefits list, and payment method selection. User
/// cannot navigate elsewhere until membership is activated.
class MembershipPaywallScreen extends ConsumerStatefulWidget {
  const MembershipPaywallScreen({super.key});

  @override
  ConsumerState<MembershipPaywallScreen> createState() =>
      _MembershipPaywallScreenState();
}

class _MembershipPaywallScreenState
    extends ConsumerState<MembershipPaywallScreen> {
  final PageController _pageController =
      PageController(viewportFraction: 0.85);
  int _currentPage = 0;
  bool _isProcessing = false; // Added: local loading state

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleBack() async {
    HapticFeedback.lightImpact();
    final profile = ref.read(profileStateProvider).profile;
    final isActive = profile != null &&
        profile.isMembershipActive &&
        !profile.isMembershipExpired;
    if (isActive) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.home);
      }
    } else {
      await ref.read(authProvider.notifier).signOut();
      if (mounted) context.go(AppRoutes.login);
    }
  }

  Future<void> _activateMembership(MembershipTier tier) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      final activator = ref.read(membershipActivationNotifierProvider.notifier);
      final userId = ref.read(supabaseClientProvider).auth.currentUser?.id;

      // ── Step 1: Collect payment via Stripe ────────────────────────────────
      final paymentResult = await StripeService.presentMembershipPayment(
        context: context,
        tierName: tier.name,
        amountGbp: tier.price,
        tierId: tier.id.toString(),
        userId: userId,
      );

      if (!mounted) return;

      // User cancelled — soft message, no activation.
      if (paymentResult.cancelled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Payment cancelled. No charge was made.',
              style: AppTypography.sfPro(fontSize: 14, color: Colors.white),
            ),
            backgroundColor: AppColors.textSecondary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }

      // Payment failed — surface the error and allow retry.
      if (!paymentResult.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              paymentResult.error ?? 'Payment failed. Please try again.',
              style: AppTypography.sfPro(fontSize: 14, color: Colors.white),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
        return;
      }

      // ── Step 2: Payment confirmed — activate membership in Supabase ────────
      final success = await activator.activateMembership(tier);
      if (!mounted) return;

      if (success) {
        // ── Step 3: Record Stripe payment ID for audit trail ──────────────────
        if (paymentResult.paymentIntentId != null &&
            paymentResult.paymentIntentId!.isNotEmpty) {
          try {
            final supabase = ref.read(supabaseClientProvider);
            if (userId != null) {
              await supabase.from('profiles').update({
                'paypal_order_id': paymentResult.paymentIntentId,
                'updated_at': DateTime.now().toIso8601String(),
              }).eq('id', userId);
            }
          } catch (e) {
            debugPrint(
                '[MembershipPaywall] stripe payment intent record failed: $e');
          }
        }

        if (!mounted) return;
        await LuxuryCelebrationDialog.show(
          context: context,
          title: '${tier.name} Membership Active',
          subtitle:
              'Welcome to TigerBay VIP Lounge. Your member privileges, earning rates, and digital pass are now ready.',
          badgeText: 'VIP Status Unlocked',
          primaryButtonText: 'ENTER TIGERBAY LOUNGE',
          benefits: [
            '${tier.stripsPerBooking} Stripes awarded on every table reservation',
            'Priority table reservations and VIP lounge entry',
            'Exclusive invitations to private member events & tastings',
          ],
          onPrimaryPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            if (mounted) {
              context.go(AppRoutes.home);
            }
          },
        );
      } else {
        final error = ref.read(membershipActivationNotifierProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error ?? 'Could not activate membership. Please try again.',
              style: AppTypography.sfPro(fontSize: 14, color: Colors.white),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e, stack) {
      debugPrint('[MembershipPaywall] Error in _activateMembership: $e\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Payment error: ${e.toString()}',
              style: AppTypography.sfPro(fontSize: 13, color: Colors.white),
            ),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tiersAsync = ref.watch(membershipTiersProvider);
    final activationState = ref.watch(membershipActivationNotifierProvider);
    final profile = ref.watch(profileStateProvider).profile;
    final isMembershipActive = profile?.isMembershipActive ?? false;
    final isMembershipExpired = profile?.isMembershipExpired ?? false;
    final bool isBusy = _isProcessing || activationState.isProcessing;

    return PopScope(
      canPop: isMembershipActive && !isMembershipExpired,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppColors.brandBlack,
        body: SafeArea(
          child: tiersAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(
                color: AppColors.gold,
                strokeWidth: 2,
              ),
            ),
            error: (err, __) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: AppColors.textSecondary),
                    const SizedBox(height: 16),
                    Text(
                      'Could not load membership tiers',
                      style: AppTypography.sfPro(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF5F5F7),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '$err',
                      style: AppTypography.sfPro(
                        fontSize: 12.5,
                        color: const Color(0xFF8E8E93),
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: () => ref.invalidate(membershipTiersProvider),
                      child: Text(
                        'Retry',
                        style: AppTypography.sfPro(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFD4AF37),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            data: (tiers) {
              if (tiers.isEmpty) {
                return Center(
                  child: Text(
                    'No membership tiers available',
                    style: AppTypography.sfPro(
                      fontSize: 15,
                      color: const Color(0xFF8E8E93),
                    ),
                  ),
                );
              }

              final safeIndex = _currentPage.clamp(0, tiers.length - 1);
              final selectedTier = tiers[safeIndex];

              MembershipTier? currentTier;
              for (final t in tiers) {
                if (t.id == profile?.membershipTierId) {
                  currentTier = t;
                  break;
                }
              }

              final bool isCurrentSelected =
                  selectedTier.id == currentTier?.id;
              // Downgrade guard: user cannot switch to a lower tier level if active.
              final bool isDowngrade = isMembershipActive &&
                  currentTier != null &&
                  !isCurrentSelected &&
                  selectedTier.tierLevel < currentTier.tierLevel;

              final String ctaLabel = isCurrentSelected
                  ? 'RENEW ${selectedTier.name.toUpperCase()}'
                  : isDowngrade
                      ? 'CANNOT DOWNGRADE PLAN'
                      : isMembershipActive
                          ? 'UPGRADE TO ${selectedTier.name.toUpperCase()}'
                          : isMembershipExpired
                              ? (currentTier != null &&
                                      selectedTier.tierLevel >
                                          currentTier.tierLevel
                                  ? 'UPGRADE TO ${selectedTier.name.toUpperCase()}'
                                  : 'RENEW ${selectedTier.name.toUpperCase()}')
                              : 'ACTIVATE ${selectedTier.name.toUpperCase()}';

              return Column(
                children: [
                  const SizedBox(height: 16),

                  // ── Brand Header ─────────────────────────────────────────
                  _buildBrandHeader(),

                  if (currentTier != null) ...[
                    const SizedBox(height: 16),
                    _buildCurrentPlanBanner(
                        currentTier, profile, isMembershipExpired),
                  ],

                  const SizedBox(height: 24),

                  // ── Title ────────────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      isMembershipExpired
                          ? 'Membership Expired'
                          : isMembershipActive
                              ? 'Manage Membership'
                              : 'Choose Membership',
                      textAlign: TextAlign.center,
                      style: AppTypography.sfPro(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                        color: isMembershipExpired
                            ? const Color(0xFFD4AF37)
                            : const Color(0xFFF5F5F7),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Text(
                      isMembershipExpired
                          ? 'Your club membership has expired. Renew your plan below to restore access.'
                          : isMembershipActive
                              ? 'Renew your current plan or upgrade to a higher tier'
                              : 'Unlock exclusive rewards across every TigerBay lounge',
                      textAlign: TextAlign.center,
                      style: AppTypography.sfPro(
                        fontSize: 13.5,
                        color: const Color(0xFF8E8E93),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Swipeable Tier Cards ─────────────────────────────────
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: tiers.length,
                      onPageChanged: (i) {
                        HapticFeedback.selectionClick();
                        setState(() => _currentPage = i);
                      },
                      itemBuilder: (_, index) {
                        final isSelected = index == safeIndex;
                        return _TierCard(
                          tier: tiers[index],
                          isSelected: isSelected,
                          isCurrentTier: tiers[index].id == currentTier?.id,
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Page Dots ────────────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(tiers.length, (index) {
                      final isActive = index == safeIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: isActive ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: isActive ? AppColors.gold : AppColors.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 24),

                  // ── CTA Button ───────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: AppleTouchFeedback(
                        onTap: isBusy || isDowngrade
                            ? null
                            : () => _activateMembership(selectedTier),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: isDowngrade
                                ? null
                                : LinearGradient(
                                    colors: isBusy
                                        ? [
                                            const Color(0xFFD4AF37)
                                                .withValues(alpha: 0.45),
                                            const Color(0xFFB38927)
                                                .withValues(alpha: 0.45),
                                          ]
                                        : const [
                                            Color(0xFFE5C068),
                                            Color(0xFFD4AF37),
                                            Color(0xFFB38927),
                                          ],
                                  ),
                            color: isDowngrade ? const Color(0xFF16161B) : null,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: isDowngrade
                                ? null
                                : [
                                    BoxShadow(
                                      color: const Color(0xFFD4AF37)
                                          .withValues(alpha: 0.25),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                          ),
                          child: Center(
                            child: isBusy
                                ? const CupertinoActivityIndicator(
                                    color: Color(0xFF050507),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (isDowngrade) ...[
                                        const Icon(CupertinoIcons.lock,
                                            size: 16,
                                            color: Color(0xFF8E8E93)),
                                        const SizedBox(width: 8),
                                      ],
                                      Flexible(
                                        child: Text(
                                          ctaLabel,
                                          style: AppTypography.sfPro(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: isDowngrade
                                                ? const Color(0xFF8E8E93)
                                                : const Color(0xFF050507),
                                            letterSpacing: 0.2,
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
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          // ── Apple Obsidian Circular Back Button ──────────────────────────
          AppleTouchFeedback(
            onTap: _handleBack,
            child: Container(
              key: const ValueKey('paywall_back_button'),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF111114),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 0.5,
                ),
              ),
              child: const Icon(
                CupertinoIcons.chevron_back,
                color: Color(0xFFF5F5F7),
                size: 17,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const TigerBayEmblem(
            size: 40,
            fallbackIcon: CupertinoIcons.flame_fill,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'TigerBay',
                style: AppTypography.sfPro(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFE2231A),
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'PRIVILEGE CLUB',
                style: AppTypography.sfPro(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFD4AF37),
                  letterSpacing: 1.8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentPlanBanner(
      MembershipTier tier, dynamic profile, bool isExpired) {
    final expiresAt = profile?.membershipExpiresAt;
    final dateStr = expiresAt != null
        ? '${DateTime.parse(expiresAt.toString()).toLocal().day} '
            '${_monthName(DateTime.parse(expiresAt.toString()).toLocal().month)} '
            '${DateTime.parse(expiresAt.toString()).toLocal().year}'
        : null;

    final expiryText = isExpired
        ? (dateStr != null ? 'Expired on $dateStr' : 'Plan expired')
        : (dateStr != null ? 'Renews $dateStr' : null);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isExpired ? const Color(0xFF1C1214) : const Color(0xFF111114),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isExpired
                ? AppColors.brandRed.withValues(alpha: 0.45)
                : const Color(0xFFD4AF37).withValues(alpha: 0.35),
            width: 0.6,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isExpired
                  ? CupertinoIcons.exclamationmark_circle_fill
                  : CupertinoIcons.checkmark_seal_fill,
              color: isExpired ? AppColors.brandRed : const Color(0xFFD4AF37),
              size: 19,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isExpired
                        ? 'PREVIOUS PLAN · ${tier.name.toUpperCase()}'
                        : 'CURRENT PLAN · ${tier.name.toUpperCase()}',
                    style: AppTypography.sfPro(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFF5F5F7),
                      letterSpacing: 0.6,
                    ),
                  ),
                  if (expiryText != null)
                    Text(
                      expiryText,
                      style: AppTypography.sfPro(
                        fontSize: 11.5,
                        color: const Color(0xFF8E8E93),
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

  static String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[month - 1];
  }
}

// ── Tier Card Widget ──────────────────────────────────────────────────────

class _TierCard extends StatelessWidget {
  final MembershipTier tier;
  final bool isSelected;
  final bool isCurrentTier;

  const _TierCard({
    required this.tier,
    required this.isSelected,
    this.isCurrentTier = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF111114),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isSelected
              ? const Color(0xFFD4AF37).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.08),
          width: isSelected ? 0.8 : 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Tier Name ────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  tier.name,
                  style: AppTypography.sfPro(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.35,
                    color: const Color(0xFFD4AF37),
                  ),
                ),
              ),
              if (isCurrentTier)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    'CURRENT PLAN',
                    style: AppTypography.sfPro(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFD4AF37),
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // ── Price ────────────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                tier.formattedPrice,
                style: AppTypography.sfPro(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.6,
                  color: const Color(0xFFF5F5F7),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/month',
                style: AppTypography.sfPro(
                  fontSize: 13.5,
                  color: const Color(0xFF8E8E93),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Strips Rate ──────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                width: 0.5,
              ),
            ),
            child: Text(
              tier.stripsRateDescription,
              style: AppTypography.sfPro(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFD4AF37),
                letterSpacing: 0.6,
              ),
            ),
          ),

          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
          const SizedBox(height: 16),

          // ── Benefits List ────────────────────────────────────────────
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              itemCount: tier.benefits.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, index) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      size: 17,
                      color: Color(0xFFD4AF37),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tier.benefits[index],
                        style: AppTypography.sfPro(
                          fontSize: 14,
                          color: const Color(0xFFF5F5F7),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}