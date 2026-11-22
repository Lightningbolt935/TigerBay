import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/data/models/user_model.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TigerBay International — Self-Service Manage Membership Screen
// ═══════════════════════════════════════════════════════════════════════════
// Features:
//  • Immediate cancellation (ends now, no scheduled cancellation state).
//  • After cancelling, member is immediately on Lite and can re-subscribe.
//  • 14-day statutory cooling-off refund button ONLY visible within first 14 days.
//  • Full UK CCR compliance: collects Name, Email/Gmail, Phone, Reason options,
//    and UK Bank details, then logs directly into `subscription_cancellations`.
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

  static const _bg = Color(0xFF09090B);
  static const _gold = Color(0xFFD4AF37);
  static const _goldLight = Color(0xFFE8C55A);
  static const _card = Color(0xFF141418);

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
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 20),
              onPressed: () => context.pop(),
            ),
            title: Text(
              'Manage Membership',
              style: GoogleFonts.playfairDisplay(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            centerTitle: true,
          ),
          body: tiersAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator(color: _gold)),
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

  // ── Resolve tier from profile ────────────────────────────────────────────
  MembershipTier? _resolveCurrentTier(
      UserProfile? profile, List<MembershipTier> tiers) {
    if (profile == null || profile.membershipTierId == null) return null;
    try {
      return tiers.firstWhere((t) => t.id == profile.membershipTierId);
    } catch (_) {
      return null;
    }
  }

  // ── Main body ────────────────────────────────────────────────────────────
  Widget _buildBody(
      BuildContext context, UserProfile? profile, MembershipTier? tier) {
    final isActive = profile?.isMembershipActive ?? false;
    final isCancelled = profile?.membershipStatus == 'cancelled' ||
        profile?.membershipStatus == 'inactive' ||
        profile?.membershipStatus == 'expired';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        if (isActive) ...[
          _buildActiveMembershipCard(profile!, tier),
          const SizedBox(height: 20),
          _buildPaymentInfoCard(profile),
          const SizedBox(height: 20),
          if (tier != null) _buildBenefitsCard(tier),
          if (tier != null) const SizedBox(height: 20),
          _buildCancelSection(context, profile, tier),
          const SizedBox(height: 20),
          _buildCoolingOffSection(context, profile, tier),
          const SizedBox(height: 28),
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

  // ── Active membership card ───────────────────────────────────────────────
  Widget _buildActiveMembershipCard(UserProfile profile, MembershipTier? tier) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1A1600), Color(0xFF0F0F13)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _gold.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: _gold.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(CupertinoIcons.sparkles, color: _gold, size: 18),
              const SizedBox(width: 8),
              Text(
                'ACTIVE MEMBERSHIP',
                style: GoogleFonts.poppins(
                  color: _gold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              _statusChip('Active', const Color(0xFF4ADE80)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            tier?.name ?? 'VIP Member',
            style: GoogleFonts.playfairDisplay(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (tier != null) ...[
            const SizedBox(height: 4),
            Text(
              '${tier.formattedPrice} / month',
              style: GoogleFonts.poppins(
                color: _goldLight,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Member: ${profile.formattedMemberCode}',
            style: GoogleFonts.poppins(
              color: Colors.white38,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  // ── Payment info card ────────────────────────────────────────────────────
  Widget _buildPaymentInfoCard(UserProfile profile) {
    final expiresAt = profile.membershipExpiresAt;
    final nextPayment = expiresAt != null
        ? DateFormat('d MMMM yyyy').format(expiresAt)
        : 'Unknown';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BILLING',
            style: GoogleFonts.poppins(
              color: Colors.white38,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          _infoRow('Next payment date:', nextPayment),
          const SizedBox(height: 8),
          _infoRow('Billing cycle:', 'Monthly, auto-renews'),
          const SizedBox(height: 8),
          _infoRow('Cancellation:', 'Immediate — no notice period'),
        ],
      ),
    );
  }

  // ── Benefits card ────────────────────────────────────────────────────────
  Widget _buildBenefitsCard(MembershipTier tier) {
    final benefits = tier.benefits;
    if (benefits.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOUR BENEFITS',
            style: GoogleFonts.poppins(
              color: Colors.white38,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          ...benefits.map((b) => _benefitBullet(b)),
        ],
      ),
    );
  }

  // ── Normal Cancel section ────────────────────────────────────────────────
  Widget _buildCancelSection(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CANCEL MEMBERSHIP',
            style: GoogleFonts.poppins(
              color: Colors.white38,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'You can cancel at any time. Cancellation is immediate — your account moves to the free Lite tier right away. You can re-subscribe at any time.',
            style: GoogleFonts.poppins(
              color: Colors.white60,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          AppleTouchFeedback(
            pressedScale: 0.97,
            onTap: () =>
                _showCancellationBottomSheet(context, profile, tier),
            child: Container(
              width: double.infinity,
              height: 50,
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.red.withValues(alpha: 0.4),
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cancel_outlined,
                        color: Color(0xFFFF6B6B), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      'Cancel Membership',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFFF6B6B),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          AppleTouchFeedback(
            pressedScale: 0.97,
            onTap: () => context.push(AppRoutes.membershipPaywall),
            child: Container(
              width: double.infinity,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: Center(
                child: Text(
                  'Change / Upgrade Package',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white60,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 14-day statutory cooling-off section ─────────────────────────────────
  // Note: Refund button is ONLY displayed if `profile.isWithinCoolingOffPeriod` is true!
  Widget _buildCoolingOffSection(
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.policy_outlined, color: _gold, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '14-Day Statutory Cooling-Off Rights',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Under UK Consumer Contracts Regulations 2013, you have the legal right to cancel within 14 days of purchase and request a reimbursement to your bank account.',
            style: GoogleFonts.poppins(
              color: Colors.white60,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),

          // ── ONLY SHOW REFUND BUTTON IF WITHIN 14 DAYS ──
          if (isEligible) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2A1E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF4ADE80).withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      color: Color(0xFF4ADE80), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cooling-Off Window Active',
                          style: GoogleFonts.poppins(
                            color: const Color(0xFF4ADE80),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '$daysRemaining day${daysRemaining == 1 ? '' : 's'} remaining (ends $formattedEndDate).',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppleTouchFeedback(
              pressedScale: 0.97,
              onTap: () =>
                  _showCoolingOffBottomSheet(context, profile, tier),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: _gold.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _gold.withValues(alpha: 0.5)),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.account_balance_outlined,
                          color: _gold, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Request 14-Day Statutory Refund',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ] else ...[
            // ── EXPIRED 14-DAY WINDOW: BUTTON HIDDEN ──
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_clock_outlined,
                      color: Colors.white38, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your initial 14-day statutory cooling-off window ended on $formattedEndDate. Standard monthly cancellation is available above at any time.',
                      style: GoogleFonts.poppins(
                        color: Colors.white54,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Cancelled state card ─────────────────────────────────────────────────
  Widget _buildCancelledStateCard(UserProfile? profile) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
            child: const Icon(CupertinoIcons.sparkles,
                color: Colors.white38, size: 28),
          ),
          const SizedBox(height: 16),
          Text(
            'Free Lite Tier',
            style: GoogleFonts.playfairDisplay(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            profile?.membershipStatus == 'cancelled'
                ? 'Your membership has been cancelled.\nUpgrade any time to unlock VIP benefits.'
                : 'You\'re currently on the free Lite tier.\nJoin a VIP membership to unlock exclusive benefits.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: Colors.white54,
              fontSize: 13,
              height: 1.5,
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
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          const Icon(CupertinoIcons.sparkles,
              color: Colors.white38, size: 36),
          const SizedBox(height: 14),
          Text(
            'No Active Membership',
            style: GoogleFonts.playfairDisplay(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Join a VIP membership to unlock exclusive\nbenefits and rewards at TigerBay.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              color: Colors.white54,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ── Get a membership button (shown after cancel or on Lite) ───────────────
  Widget _buildGetMembershipButton(BuildContext context) {
    return AppleTouchFeedback(
      pressedScale: 0.97,
      onTap: () => context.push(AppRoutes.membershipPaywall),
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE8C55A), _gold, Color(0xFFB38F26)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: _gold.withValues(alpha: 0.3),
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
                  color: Color(0xFF0F0F13), size: 18),
              const SizedBox(width: 8),
              Text(
                'Get a Membership',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F0F13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Support footer ────────────────────────────────────────────────────────
  Widget _buildSupportFooter() {
    return Center(
      child: Column(
        children: [
          Text(
            'Questions about billing or your membership?',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.white38,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Contact us at bookings@tigerbayshisha.co.uk',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: _gold,
            ),
          ),
        ],
      ),
    );
  }

  // ── Normal cancellation bottom sheet ─────────────────────────────────────
  void _showCancellationBottomSheet(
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
              top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 32,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFF111114),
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
                const SizedBox(height: 20),
                Text(
                  'Cancel Membership',
                  style: GoogleFonts.playfairDisplay(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),

                // Warning box
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Colors.red.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          color: Color(0xFFFF6B6B), size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Your membership will end immediately and your account will move to the free Lite tier. You can re-subscribe at any time.',
                          style: GoogleFonts.poppins(
                            color: Colors.white70,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  'Reason for cancelling',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                ...reasons.map((r) {
                  final isSelected = selectedReason == r;
                  return InkWell(
                    onTap: () => setSheetState(() => selectedReason = r),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected ? _gold : Colors.white38,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              r,
                              style: GoogleFonts.poppins(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 20),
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
                          padding:
                              const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          'Keep Membership',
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
                          Navigator.of(sheetCtx).pop();
                          _processCancellation(
                            reason: selectedReason,
                            isCoolingOff: false,
                            profile: profile,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding:
                              const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                        ),
                        child: Text(
                          'Cancel Now',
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
          );
        },
      ),
    );
  }

  // ── Cooling-off refund bottom sheet with full details ─────────────────────
  // Collects: Name, Gmail/Email, Phone number, Reason options, Bank details
  void _showCoolingOffBottomSheet(
    BuildContext context,
    UserProfile profile,
    MembershipTier? tier,
  ) {
    final nameController =
        TextEditingController(text: profile.fullName ?? '');
    final emailController =
        TextEditingController(text: profile.email ?? '');
    final phoneController =
        TextEditingController(text: profile.phone ?? '');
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
              color: Color(0xFF111114),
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
                    const SizedBox(height: 6),
                    Text(
                      'Please verify your contact and bank details so our accounts team can process your reimbursement in the admin portal within 14 days.',
                      style: GoogleFonts.poppins(
                        color: Colors.white60,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // ── SECTION 1: CONTACT DETAILS ─────────────────────────
                    _sectionHeader('1. CONTACT DETAILS'),
                    const SizedBox(height: 10),

                    // Full Name
                    _buildTextField(
                      controller: nameController,
                      label: 'Full Name *',
                      hint: 'e.g. John Doe',
                      validator: (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Full name is required'
                              : null,
                    ),
                    const SizedBox(height: 12),

                    // Gmail / Email
                    _buildTextField(
                      controller: emailController,
                      label: 'Gmail / Email *',
                      hint: 'name@example.com',
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Email is required';
                        }
                        if (!v.contains('@') || !v.contains('.')) {
                          return 'Please enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    // Phone Number
                    _buildTextField(
                      controller: phoneController,
                      label: 'Phone Number *',
                      hint: 'e.g. +44 7123 456789',
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Phone number is required'
                              : null,
                    ),
                    const SizedBox(height: 20),

                    // ── SECTION 2: REASON FOR CANCELLING ───────────────────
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
                                color: isSelected ? _gold : Colors.white38,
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

                    // Additional Comments
                    _buildTextField(
                      controller: commentsController,
                      label: 'Additional Comments (Optional)',
                      hint: 'Tell us how we can improve...',
                    ),
                    const SizedBox(height: 20),

                    // ── SECTION 3: UK BANK DETAILS ─────────────────────────
                    _sectionHeader('3. UK BANK DETAILS FOR REIMBURSEMENT'),
                    const SizedBox(height: 10),

                    // Bank Name
                    _buildTextField(
                      controller: bankNameController,
                      label: 'Bank Name (Optional)',
                      hint: 'e.g. Barclays, Monzo, HSBC, Lloyds',
                    ),
                    const SizedBox(height: 12),

                    // Sort Code & Account Number in a Row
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
                              if (v.trim().length < 6) {
                                return '6 digits';
                              }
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
                              if (v.trim().length < 8) {
                                return '8 digits';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // IBAN
                    _buildTextField(
                      controller: ibanController,
                      label: 'IBAN (Optional)',
                      hint: 'GB...',
                    ),
                    const SizedBox(height: 18),

                    // Process notice
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A1600),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: _gold.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline,
                              color: _gold, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Your request will be recorded directly in the TigerBay Admin Portal. Your membership ends immediately, and your reimbursement will be processed to these bank details within 14 days.',
                              style: GoogleFonts.poppins(
                                color: Colors.white70,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Actions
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
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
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

                                _processCancellation(
                                  reason: finalReason,
                                  isCoolingOff: true,
                                  profile: profile,
                                  customerName: nameController.text.trim(),
                                  customerEmail: emailController.text.trim(),
                                  phoneNumber: phoneController.text.trim(),
                                  accountHolderName: nameController.text.trim(),
                                  bankName:
                                      bankNameController.text.trim(),
                                  sortCode:
                                      sortCodeController.text.trim(),
                                  accountNumber:
                                      accountNumberController.text.trim(),
                                  iban: ibanController.text.trim(),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _gold,
                              foregroundColor: const Color(0xFF0F0F13),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              elevation: 0,
                            ),
                            child: Text(
                              'Submit Request',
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

  // ── Helper: section header ────────────────────────────────────────────────
  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        color: _gold,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
      ),
    );
  }

  // ── Helper: styled text field ─────────────────────────────────────────────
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
          style: GoogleFonts.poppins(
            color: Colors.white70,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle:
                GoogleFonts.poppins(color: Colors.white30, fontSize: 12.5),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: _gold, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.redAccent),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  // ── Core cancellation logic ───────────────────────────────────────────────
  Future<void> _processCancellation({
    required String reason,
    required bool isCoolingOff,
    required UserProfile profile,
    String? customerName,
    String? customerEmail,
    String? phoneNumber,
    String? accountHolderName,
    String? bankName,
    String? sortCode,
    String? accountNumber,
    String? iban,
  }) async {
    setState(() => _isSubmitting = true);
    try {
      final claim = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .cancelMembership(
            reason: reason,
            isCoolingOff: isCoolingOff,
            branchId: profile.homeSiteId,
            membershipTierId: profile.membershipTierId,
            customerName: customerName ?? profile.fullName,
            customerEmail: customerEmail ?? profile.email,
            phoneNumber: phoneNumber ?? profile.phone,
            accountHolderName: accountHolderName,
            bankName: bankName,
            sortCode: sortCode,
            accountNumber: accountNumber,
            iban: iban,
          );

      if (!mounted) return;

      if (isCoolingOff) {
        final claimRef = claim?.claimReference ?? 'TB-CCR-PENDING';
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF141418),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: _gold.withValues(alpha: 0.4)),
            ),
            title: Row(
              children: [
                const Icon(Icons.verified_outlined, color: _gold, size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Refund Request Submitted',
                    style: GoogleFonts.playfairDisplay(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your membership has been cancelled immediately and your refund ticket has been logged in the admin portal for review.',
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TICKET REFERENCE',
                        style: GoogleFonts.poppins(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SelectableText(
                        claimRef,
                        style: GoogleFonts.poppins(
                          color: _gold,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Our finance team will review the transaction and issue reimbursement to your bank account within 14 days as mandated by UK law.',
                        style: GoogleFonts.poppins(
                          color: Colors.white54,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: const Color(0xFF0F0F13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                child: Text(
                  'Got it',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Membership cancelled. You are now on the free Lite tier.',
                style: GoogleFonts.poppins(fontSize: 13),
              ),
              backgroundColor: const Color(0xFF1A1A1E),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Something went wrong. Please try again or contact support.',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ── Shared helpers ────────────────────────────────────────────────────────
  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _infoRow(String title, String value) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.poppins(fontSize: 12.5, height: 1.4),
        children: [
          TextSpan(
            text: '$title ',
            style: const TextStyle(
                fontWeight: FontWeight.w600, color: Colors.white),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(color: Colors.white60),
          ),
        ],
      ),
    );
  }

  Widget _benefitBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_rounded, color: _gold, size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: Colors.white70,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
