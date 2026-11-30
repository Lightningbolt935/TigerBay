import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/data/models/user_model.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TigerBay International — Apple-Level Manage Membership Screen
// ═══════════════════════════════════════════════════════════════════════════
// Follows Apple Human Interface Guidelines and Apple Wallet / Subscriptions
// standards: progressive disclosure, grouped insets, clear visual hierarchy,
// and strictly separate Cancellation vs Statutory Refund business flows.
// ═══════════════════════════════════════════════════════════════════════════
class ManageMembershipScreen extends ConsumerStatefulWidget {
  const ManageMembershipScreen({super.key});

  @override
  ConsumerState<ManageMembershipScreen> createState() =>
      _ManageMembershipScreenState();
}

class _ManageMembershipScreenState
    extends ConsumerState<ManageMembershipScreen> {
  bool _isSubmitting = false;
  bool _isPrivilegesExpanded = false;

  static const _bg = Color(0xFF050507);
  static const _gold = Color(0xFFD4AF37);
  static const _goldLight = Color(0xFFE5C068);
  static const _card = Color(0xFF111114);
  static const _cardBorder = Color(0x14FFFFFF);

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final tiersAsync = ref.watch(membershipTiersProvider);

    return Stack(
      children: [
        Scaffold(
          backgroundColor: _bg,
          appBar: AppBar(
            backgroundColor: _bg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.only(left: 14, top: 8, bottom: 8),
              child: AppleTouchFeedback(
                onTap: () => context.pop(),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _card,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 0.5,
                    ),
                  ),
                  child: const Icon(CupertinoIcons.chevron_back,
                      color: Color(0xFFF5F5F7), size: 16),
                ),
              ),
            ),
            title: Text(
              'Manage Membership',
              style: AppTypography.sfPro(
                color: const Color(0xFFF5F5F7),
                fontSize: 17,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
            centerTitle: true,
          ),
          body: tiersAsync.when(
            loading: () => const Center(
                child: CupertinoActivityIndicator(color: _gold)),
            error: (err, _) => const Center(
              child: Text(
                'Unable to load membership details.',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            data: (tiers) {
              final currentTier = _resolveCurrentTier(profile, tiers);
              return _buildBody(context, profile, currentTier);
            },
          ),
        ),
        if (_isSubmitting)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: _gold),
              ),
            ),
          ),
      ],
    );
  }

  MembershipTier? _resolveCurrentTier(
      UserProfile? profile, List<MembershipTier> tiers) {
    if (profile == null || profile.membershipTierId == null) return null;
    try {
      return tiers.firstWhere((t) => t.id == profile.membershipTierId);
    } catch (_) {
      return null;
    }
  }

  Widget _buildBody(
      BuildContext context, UserProfile? profile, MembershipTier? tier) {
    final isActive = profile?.isMembershipActive ?? false;
    final isCancelled = profile?.membershipStatus == 'cancelled' ||
        profile?.membershipStatus == 'inactive' ||
        profile?.membershipStatus == 'expired';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        if (isActive && profile != null) ...[
          // ── 1. Apple Wallet Hero Card ──────────────────────────────────────
          _buildHeroCard(profile, tier),

          // ── 2. Contextual Scheduled Cancellation Banner ────────────────────
          if (profile.isCancelScheduled) ...[
            const SizedBox(height: 16),
            _buildScheduledCancellationBanner(context, profile),
          ],

          const SizedBox(height: 20),

          // ── 3. Grouped Inset: Subscription & Billing Details ───────────────
          _buildBillingInset(profile, tier),

          const SizedBox(height: 16),

          // ── 4. Grouped Inset: Progressive Benefits Disclosure ──────────────
          if (tier != null && tier.benefits.isNotEmpty) ...[
            _buildPrivilegesAccordion(tier),
            const SizedBox(height: 16),
          ],

          // ── 5. Grouped Inset: Subscription Options (Upgrade / Cancel) ──────
          _buildSubscriptionActionsInset(context, profile, tier),

          const SizedBox(height: 16),

          // ── 6. Grouped Inset: UK Statutory 14-Day Cooling-Off (CCR 2013) ───
          _buildStatutoryRefundInset(context, profile, tier),

          const SizedBox(height: 28),

          // ── 7. Support & Concierge Footer ──────────────────────────────────
          _buildSupportFooter(),
        ] else if (isCancelled) ...[
          _buildCancelledStateCard(profile),
          const SizedBox(height: 24),
          _buildGetMembershipButton(context),
          const SizedBox(height: 20),
          _buildSupportFooter(),
        ] else ...[
          _buildNoMembershipCard(),
          const SizedBox(height: 24),
          _buildGetMembershipButton(context),
        ],
      ],
    );
  }

  // ── 1. Hero Card (Black & Brushed Gold Aesthetic) ──────────────────────────
  Widget _buildHeroCard(UserProfile profile, MembershipTier? tier) {
    final isCancelling = profile.isCancelScheduled;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isCancelling
              ? [const Color(0xFF1A140A), const Color(0xFF111114)]
              : [const Color(0xFF16130D), const Color(0xFF0C0C0F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCancelling
              ? const Color(0xFFF59E0B).withValues(alpha: 0.45)
              : _gold.withValues(alpha: 0.42),
          width: 0.7,
        ),
        boxShadow: [
          BoxShadow(
            color: (isCancelling ? const Color(0xFFF59E0B) : _gold)
                .withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.sparkles,
                color: isCancelling ? const Color(0xFFF59E0B) : _gold,
                size: 16,
              ),
              const SizedBox(width: 8),
              Text(
                'TIGERBAY VIP PASS',
                style: AppTypography.sfPro(
                  color: isCancelling ? const Color(0xFFF59E0B) : _gold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                ),
              ),
              const Spacer(),
              _statusChip(
                isCancelling ? 'Cancels at Period End' : 'Active Member',
                isCancelling
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFF34C759),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            tier?.name ?? 'VIP Member',
            style: AppTypography.sfPro(
              color: const Color(0xFFF5F5F7),
              fontSize: 25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          if (tier != null) ...[
            const SizedBox(height: 4),
            Text(
              '${tier.formattedPrice} / month',
              style: AppTypography.sfPro(
                color: _goldLight,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(
                color: _gold.withValues(alpha: 0.25),
                width: 0.5,
              ),
            ),
            child: Text(
              'MEMBER ID · ${profile.formattedMemberCode}',
              style: AppTypography.sfPro(
                color: _gold,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.7,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 2. Scheduled Cancellation Banner ───────────────────────────────────────
  Widget _buildScheduledCancellationBanner(
      BuildContext context, UserProfile profile) {
    final expiresAt = profile.membershipExpiresAt;
    final formattedDate = expiresAt != null
        ? DateFormat('d MMMM yyyy').format(expiresAt)
        : 'the end of your billing cycle';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A140A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
          width: 0.6,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.info_circle,
                  color: Color(0xFFF59E0B), size: 17),
              const SizedBox(width: 8),
              Text(
                'Cancellation Scheduled',
                style: AppTypography.sfPro(
                  color: const Color(0xFFF59E0B),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your membership will not renew. You retain full VIP access to all club lounges and benefits until $formattedDate. No further charges will be made.',
            style: AppTypography.sfPro(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          AppleTouchFeedback(
            pressedScale: 0.98,
            onTap: () => _handleResumeSubscription(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                  width: 0.6,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.refresh,
                      color: Color(0xFFF59E0B), size: 15),
                  const SizedBox(width: 6),
                  Text(
                    'Resume Subscription',
                    style: AppTypography.sfPro(
                      color: const Color(0xFFF59E0B),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 3. Grouped Inset: Billing & Details ────────────────────────────────────
  Widget _buildBillingInset(UserProfile profile, MembershipTier? tier) {
    final expiresAt = profile.membershipExpiresAt;
    final dateStr = expiresAt != null
        ? DateFormat('d MMMM yyyy').format(expiresAt)
        : 'Unknown';

    final isCancelling = profile.isCancelScheduled;

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Text(
              'SUBSCRIPTION & BILLING',
              style: AppTypography.sfPro(
                color: const Color(0xFF8E8E93),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.3,
              ),
            ),
          ),
          _appleRow('Plan Tier', tier?.name ?? 'Standard'),
          const Divider(color: Colors.white10, height: 0.5, indent: 18),
          _appleRow('Monthly Rate',
              tier != null ? '${tier.formattedPrice} / month' : 'Free'),
          const Divider(color: Colors.white10, height: 0.5, indent: 18),
          _appleRow(
            isCancelling ? 'Access Ends' : 'Next Renewal',
            dateStr,
            highlightValue: isCancelling,
          ),
          const Divider(color: Colors.white10, height: 0.5, indent: 18),
          _appleRow(
            'Auto-Renew',
            isCancelling ? 'Off' : 'Active (Monthly)',
          ),
        ],
      ),
    );
  }

  // ── 4. Progressive Disclosure: Privileges Accordion ────────────────────────
  Widget _buildPrivilegesAccordion(MembershipTier tier) {
    final benefits = tier.benefits;

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        children: [
          AppleTouchFeedback(
            pressedScale: 0.99,
            onTap: () {
              setState(() {
                _isPrivilegesExpanded = !_isPrivilegesExpanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.star, color: _gold, size: 19),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Membership Privileges',
                          style: AppTypography.sfPro(
                            color: const Color(0xFFF5F5F7),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${benefits.length} perks included with your tier',
                          style: AppTypography.sfPro(
                            color: const Color(0xFF8E8E93),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _isPrivilegesExpanded
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    color: _gold,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: _isPrivilegesExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              children: [
                const Divider(color: Colors.white10, height: 0.5),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  child: Column(
                    children: benefits
                        .map(
                          (b) => Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(CupertinoIcons.checkmark_circle_fill,
                                    color: _gold, size: 16),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    b,
                                    style: AppTypography.sfPro(
                                      color: const Color(0xFFF5F5F7),
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 5. Grouped Inset: Subscription Options (Upgrade / Cancel) ──────────────
  Widget _buildSubscriptionActionsInset(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    final isCancelling = profile.isCancelScheduled;

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Text(
              'SUBSCRIPTION OPTIONS',
              style: AppTypography.sfPro(
                color: const Color(0xFF8E8E93),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.3,
              ),
            ),
          ),

          // Option A: Change / Upgrade Plan
          AppleTouchFeedback(
            pressedScale: 0.98,
            onTap: () => context.push(AppRoutes.membershipPaywall),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.arrow_up_circle,
                      color: _gold, size: 19),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Change or Upgrade Plan',
                      style: AppTypography.sfPro(
                        color: const Color(0xFFF5F5F7),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const Icon(CupertinoIcons.chevron_forward,
                      color: Color(0xFF8E8E93), size: 15),
                ],
              ),
            ),
          ),

          const Divider(color: Colors.white10, height: 0.5, indent: 18),

          // Option B: Cancel or Resume
          if (!isCancelling)
            AppleTouchFeedback(
              pressedScale: 0.98,
              onTap: () => _showCancellationSheet(context, profile, tier),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.xmark_circle,
                        color: Color(0xFFFF453A), size: 19),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Cancel Subscription',
                            style: AppTypography.sfPro(
                              color: const Color(0xFFFF453A),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            'Retain access until current period ends',
                            style: AppTypography.sfPro(
                              color: const Color(0xFF8E8E93),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(CupertinoIcons.chevron_forward,
                        color: Color(0xFF8E8E93), size: 15),
                  ],
                ),
              ),
            )
          else
            AppleTouchFeedback(
              pressedScale: 0.98,
              onTap: () => _handleResumeSubscription(context),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.refresh_circled,
                        color: Color(0xFF34C759), size: 19),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Resume Auto-Renewal',
                            style: AppTypography.sfPro(
                              color: const Color(0xFF34C759),
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Keep your membership active continuously',
                            style: AppTypography.sfPro(
                              color: const Color(0xFF8E8E93),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(CupertinoIcons.chevron_forward,
                        color: Color(0xFF8E8E93), size: 15),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── 6. Grouped Inset: UK Statutory 14-Day Cooling-Off (CCR 2013) ───────────
  Widget _buildStatutoryRefundInset(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    final isEligible = profile.isWithinCoolingOffPeriod;
    final daysRemaining = profile.coolingOffDaysRemaining;
    final endDate = profile.coolingOffEndDate;
    final formattedEndDate = endDate != null
        ? DateFormat('d MMMM yyyy').format(endDate)
        : 'Unknown';

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Row(
              children: [
                Text(
                  'STATUTORY RIGHTS (UK CCR 2013)',
                  style: AppTypography.sfPro(
                    color: const Color(0xFF8E8E93),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                  ),
                ),
                const Spacer(),
                if (isEligible)
                  _statusChip(
                    '$daysRemaining day${daysRemaining == 1 ? '' : 's'} left',
                    _gold,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: Text(
              isEligible
                  ? 'Under the UK Consumer Contracts Regulations 2013, you have a statutory right to cancel within 14 days of purchase and request a reimbursement to your bank account. Submitting a refund claim revokes membership access immediately while our accounts team processes your payment.'
                  : 'Your initial 14-day statutory cooling-off window ended on $formattedEndDate. Standard subscription cancellation is available at any time above.',
              style: AppTypography.sfPro(
                color: const Color(0xFF8E8E93),
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          if (isEligible) ...[
            const Divider(color: Colors.white10, height: 0.5),
            AppleTouchFeedback(
              pressedScale: 0.98,
              onTap: () => _showStatutoryRefundSheet(context, profile, tier),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    const Icon(CupertinoIcons.building_2_fill,
                        color: _gold, size: 18),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Request Statutory 14-Day Refund',
                        style: AppTypography.sfPro(
                          color: _gold,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(CupertinoIcons.chevron_forward,
                        color: Color(0xFF8E8E93), size: 15),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Cancelled / Lite state card ────────────────────────────────────────────
  Widget _buildCancelledStateCard(UserProfile? profile) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child:
                const Icon(CupertinoIcons.sparkles, color: _gold, size: 24),
          ),
          const SizedBox(height: 16),
          Text(
            'Free Lite Tier',
            style: AppTypography.sfPro(
              color: const Color(0xFFF5F5F7),
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            profile?.membershipStatus == 'cancelled'
                ? 'Your previous membership has concluded.\nRejoin anytime to unlock VIP lounges and privileges.'
                : 'You are currently on the free Lite tier.\nUpgrade anytime to enjoy VIP access at TigerBay.',
            textAlign: TextAlign.center,
            style: AppTypography.sfPro(
              color: const Color(0xFF8E8E93),
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoMembershipCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _cardBorder, width: 0.5),
      ),
      child: Column(
        children: [
          const Icon(CupertinoIcons.sparkles, color: _gold, size: 32),
          const SizedBox(height: 14),
          Text(
            'No Active Membership',
            style: AppTypography.sfPro(
              color: const Color(0xFFF5F5F7),
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Join TigerBay VIP to enjoy exclusive\nlounge access, reservations, and rewards.',
            textAlign: TextAlign.center,
            style: AppTypography.sfPro(
              color: const Color(0xFF8E8E93),
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGetMembershipButton(BuildContext context) {
    return AppleTouchFeedback(
      pressedScale: 0.97,
      onTap: () => context.push(AppRoutes.membershipPaywall),
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE5C068), _gold, Color(0xFFB38927)],
          ),
          borderRadius: BorderRadius.circular(100),
          boxShadow: [
            BoxShadow(
              color: _gold.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.sparkles,
                  color: Color(0xFF050507), size: 17),
              const SizedBox(width: 8),
              Text(
                'Get a Membership',
                style: AppTypography.sfPro(
                  fontSize: 15,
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

  Widget _buildSupportFooter() {
    return Center(
      child: Column(
        children: [
          Text(
            'TigerBay Concierge & Inquiries',
            style: AppTypography.sfPro(
              fontSize: 12,
              color: const Color(0xFF8E8E93),
            ),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () async {
              final uri = Uri.parse('mailto:bookings@tigerbayshisha.co.uk');
              if (await canLaunchUrl(uri)) launchUrl(uri);
            },
            child: Text(
              'bookings@tigerbayshisha.co.uk',
              style: AppTypography.sfPro(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: _gold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Bottom Sheet A: Cancel Subscription (Period-End) ───────────────────────
  void _showCancellationSheet(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    String selectedReason = 'Subscription cost too high / Too expensive';
    final reasons = [
      'Subscription cost too high / Too expensive',
      'Not visiting the lounge enough',
      'Moving away / Relocating from the area',
      'Switching to free Lite version',
      'Personal / Financial circumstances',
      'Other reason',
    ];

    final expiresAt = profile.membershipExpiresAt;
    final dateStr = expiresAt != null
        ? DateFormat('d MMMM yyyy').format(expiresAt)
        : 'the end of your billing cycle';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF141418),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Cancel Subscription',
                  style: GoogleFonts.playfairDisplay(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          color: _gold, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'You will retain full VIP access until $dateStr. Your subscription will not renew, and no further payments will be taken.',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Reason for cancelling:',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ...reasons.map((r) {
                  final isSelected = selectedReason == r;
                  return InkWell(
                    onTap: () => setSheetState(() => selectedReason = r),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected ? _gold : Colors.white30,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              r,
                              style: GoogleFonts.poppins(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.white70,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.2)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        child: Text(
                          'Keep Membership',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          _processPeriodEndCancellation(
                            reason: selectedReason,
                            profile: profile,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          elevation: 0,
                        ),
                        child: Text(
                          'Confirm Cancel',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Bottom Sheet B: Request Statutory Refund (14-Day CCR) ───────────────────
  void _showStatutoryRefundSheet(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    final nameController = TextEditingController(text: profile.fullName ?? '');
    final emailController = TextEditingController(text: profile.email ?? '');
    final phoneController = TextEditingController(text: profile.phone ?? '');
    final bankNameController = TextEditingController();
    final sortCodeController = TextEditingController();
    final accountNumberController = TextEditingController();
    final ibanController = TextEditingController();
    final commentsController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    String selectedReason = 'Subscription cost too high / Too expensive';
    final reasons = [
      'Subscription cost too high / Too expensive',
      'Not visiting the lounge enough',
      'Relocating / Moving away from the area',
      'Dissatisfied with perks or service',
      'Personal / Financial circumstances',
      'Other reason',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.90,
            ),
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF141418),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.policy_outlined,
                            color: _gold, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Statutory 14-Day Refund',
                            style: GoogleFonts.playfairDisplay(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Critical Notice Box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFFF6B6B), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Submitting a statutory refund request will immediately end your membership access. Your claim will be reviewed and disbursed to your nominated bank account within 14 days under UK law.',
                              style: GoogleFonts.poppins(
                                color: Colors.white70,
                                fontSize: 11.5,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Section 1: Contact Details
                    _sectionHeader('1. CONTACT DETAILS'),
                    const SizedBox(height: 10),

                    _buildTextField(
                      controller: nameController,
                      label: 'Full Name *',
                      hint: 'e.g. John Doe',
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),

                    _buildTextField(
                      controller: emailController,
                      label: 'Gmail / Email *',
                      hint: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        if (!v.contains('@') || !v.contains('.')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    _buildTextField(
                      controller: phoneController,
                      label: 'Phone Number *',
                      hint: 'e.g. +44 7123 456789',
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),

                    const SizedBox(height: 20),

                    // Section 2: Reason for Cancellation
                    _sectionHeader('2. REASON FOR CANCELLING'),
                    const SizedBox(height: 10),
                    ...reasons.map((r) {
                      final isSelected = selectedReason == r;
                      return InkWell(
                        onTap: () => setSheetState(() => selectedReason = r),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_off,
                                color: isSelected ? _gold : Colors.white30,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  r,
                                  style: GoogleFonts.poppins(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 10),

                    _buildTextField(
                      controller: commentsController,
                      label: 'Additional Feedback (Optional)',
                      hint: 'Tell us how we can improve...',
                    ),

                    const SizedBox(height: 20),

                    // Section 3: UK Bank Details
                    _sectionHeader('3. UK BANK DETAILS FOR REIMBURSEMENT'),
                    const SizedBox(height: 10),

                    _buildTextField(
                      controller: bankNameController,
                      label: 'Bank Name (Optional)',
                      hint: 'e.g. Barclays, Monzo, HSBC, Lloyds',
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: _buildTextField(
                            controller: sortCodeController,
                            label: 'Sort Code *',
                            hint: '6 digits',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Required';
                              }
                              if (v.trim().length < 6) return '6 digits';
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 6,
                          child: _buildTextField(
                            controller: accountNumberController,
                            label: 'Account Number *',
                            hint: '8 digits',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(8),
                            ],
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Required';
                              }
                              if (v.trim().length < 8) return '8 digits';
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    _buildTextField(
                      controller: ibanController,
                      label: 'IBAN (Optional)',
                      hint: 'GB...',
                    ),

                    const SizedBox(height: 24),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.2)),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(
                              'Go Back',
                              style: GoogleFonts.poppins(
                                color: Colors.white70,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              if (formKey.currentState?.validate() ?? false) {
                                Navigator.of(sheetCtx).pop();

                                final finalReason = commentsController
                                        .text.trim().isNotEmpty
                                    ? '$selectedReason — ${commentsController.text.trim()}'
                                    : selectedReason;

                                _processStatutoryRefund(
                                  reason: finalReason,
                                  customerName: nameController.text.trim(),
                                  customerEmail: emailController.text.trim(),
                                  phoneNumber: phoneController.text.trim(),
                                  accountHolderName: nameController.text.trim(),
                                  bankName: bankNameController.text.trim(),
                                  sortCode: sortCodeController.text.trim(),
                                  accountNumber:
                                      accountNumberController.text.trim(),
                                  iban: ibanController.text.trim(),
                                  profile: profile,
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _gold,
                              foregroundColor: const Color(0xFF0F0F13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              elevation: 0,
                            ),
                            child: Text(
                              'Submit Claim',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Handlers & Logic ───────────────────────────────────────────────────────
  Future<void> _processPeriodEndCancellation({
    required String reason,
    required UserProfile profile,
  }) async {
    setState(() => _isSubmitting = true);
    try {
      final success = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .cancelSubscriptionAtPeriodEnd(
            reason: reason,
            expiresAt: profile.membershipExpiresAt,
          );

      if (!mounted) return;

      if (success) {
        final expiresAt = profile.membershipExpiresAt;
        final dateStr = expiresAt != null
            ? DateFormat('d MMMM yyyy').format(expiresAt)
            : 'period end';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cancellation scheduled. You have full access until $dateStr.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: const Color(0xFF261904),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not schedule cancellation. Please try again.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleResumeSubscription(BuildContext context) async {
    setState(() => _isSubmitting = true);
    try {
      final success = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .resumeSubscription();

      if (!context.mounted) return;

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Subscription resumed! Your VIP access remains active.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: const Color(0xFF1B2E1E),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _processStatutoryRefund({
    required String reason,
    required String customerName,
    required String customerEmail,
    required String phoneNumber,
    required String accountHolderName,
    String? bankName,
    required String sortCode,
    required String accountNumber,
    String? iban,
    required UserProfile profile,
  }) async {
    setState(() => _isSubmitting = true);
    try {
      final ticket = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .requestStatutoryRefund(
            reason: reason,
            customerName: customerName,
            customerEmail: customerEmail,
            phoneNumber: phoneNumber,
            membershipTierId: profile.membershipTierId,
            branchId: profile.homeSiteId,
            accountHolderName: accountHolderName,
            bankName: bankName,
            sortCode: sortCode,
            accountNumber: accountNumber,
            iban: iban,
          );

      if (!mounted) return;

      if (ticket != null) {
        // Router will automatically restrict access to AppRoutes.refundStatus
        context.go(AppRoutes.refundStatus);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not lodge refund claim. Please try again or contact concierge.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _appleRow(String label, String value, {bool highlightValue = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Text(
            label,
            style: AppTypography.sfPro(
              color: const Color(0xFFF5F5F7),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: AppTypography.sfPro(
              color: highlightValue
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF8E8E93),
              fontSize: 13,
              fontWeight: highlightValue ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
          width: 0.5,
        ),
      ),
      child: Text(
        label,
        style: AppTypography.sfPro(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: AppTypography.sfPro(
        color: _gold,
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.sfPro(
            color: const Color(0xFFF5F5F7),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          style: AppTypography.sfPro(
              color: const Color(0xFFF5F5F7), fontSize: 13.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTypography.sfPro(
                color: const Color(0xFF636366), fontSize: 13),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _gold, width: 1.2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.2),
            ),
          ),
        ),
      ],
    );
  }
}
