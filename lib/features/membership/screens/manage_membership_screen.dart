import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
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

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Self-Service Manage Membership Screen
/// ═══════════════════════════════════════════════════════════════════════════
/// Empowers customers to view their current package, monthly pricing, next
/// payment date, cancel membership self-service with zero support hurdles,
/// and exercise UK statutory 14-day cooling-off rights.
/// ═══════════════════════════════════════════════════════════════════════════
class ManageMembershipScreen extends ConsumerStatefulWidget {
  const ManageMembershipScreen({super.key});

  @override
  ConsumerState<ManageMembershipScreen> createState() =>
      _ManageMembershipScreenState();
}

class _ManageMembershipScreenState
    extends ConsumerState<ManageMembershipScreen> {
  bool _isSubmitting = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final tiersAsync = ref.watch(membershipTiersProvider);

    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFF09090B),
          appBar: AppBar(
            backgroundColor: const Color(0xFF09090B),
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
            loading: () => const Center(
              child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
            ),
            error: (err, _) => Center(
              child: Text(
                'Unable to load membership details: $err',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            data: (tiers) {
              final currentTier = _resolveCurrentTier(profile, tiers);
              return _buildContent(context, profile, currentTier);
            },
          ),
        ),
        if (_isSubmitting)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
                ),
              ),
            ),
          ),
      ],
    );
  }

  MembershipTier? _resolveCurrentTier(
      UserProfile? profile, List<MembershipTier> tiers) {
    if (profile == null || profile.membershipTierId == null) return null;
    return tiers.firstWhere(
      (t) => t.id == profile.membershipTierId,
      orElse: () => MembershipTier(
        id: profile.membershipTierId ?? 1,
        name: 'Member Tier ${profile.membershipTierId}',
        tierLevel: 1,
        price: 20.0,
        stripsPerBooking: 1,
        benefits: const ['VIP Table Access', 'Exclusive Member Discounts'],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    UserProfile? profile,
    MembershipTier? currentTier,
  ) {
    final isPaidActive = profile?.isMembershipActive ?? false;
    final isCancelScheduled = profile?.isCancelScheduled ?? false;
    final expiresAt = profile?.membershipExpiresAt;

    final formattedEndDate = expiresAt != null
        ? DateFormat('d MMMM yyyy').format(expiresAt)
        : 'End of current billing period';

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 1. Cancellation Scheduled Banner ──────────────────────────────
          if (isCancelScheduled && isPaidActive) ...[
            _buildCancellationScheduledBanner(formattedEndDate),
            const SizedBox(height: 20),
          ],

          // ── 2. Current Membership Package Card ────────────────────────────
          _buildPackageCard(profile, currentTier, formattedEndDate),
          const SizedBox(height: 24),

          // ── 3. Actions Section ────────────────────────────────────────────
          if (isPaidActive && !isCancelScheduled) ...[
            _buildActionButtons(context, profile, currentTier, formattedEndDate),
            const SizedBox(height: 28),
          ] else if (!isPaidActive) ...[
            _buildUpgradeToPaidButton(context),
            const SizedBox(height: 28),
          ],

          // ── 4. Statutory 14-Day Cooling-Off & Refund Card ─────────────────
          _buildCoolingOffSection(context, profile, currentTier, formattedEndDate),
          const SizedBox(height: 28),

          // ── 5. Member Concierge Support ───────────────────────────────────
          _buildSupportFooter(),
        ],
      ),
    );
  }

  Widget _buildCancellationScheduledBanner(String formattedEndDate) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF261D0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded,
                  color: Color(0xFFE8C55A), size: 20),
              const SizedBox(width: 8),
              Text(
                'Cancellation Confirmed',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFE8C55A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Your cancellation has been confirmed. Your membership benefits will remain fully active until $formattedEndDate. Zero further monthly payments will be taken from your card. On $formattedEndDate, your account will automatically transition to the free Lite tier.',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.45,
              color: Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackageCard(
    UserProfile? profile,
    MembershipTier? currentTier,
    String formattedEndDate,
  ) {
    final isPaid = profile?.isMembershipActive ?? false;
    final isCancelScheduled = profile?.isCancelScheduled ?? false;
    final tierName = isPaid ? (currentTier?.name ?? 'Member Tier') : 'Lite (Free)';
    final monthlyPrice = isPaid ? (currentTier?.formattedPrice ?? '£20.00') : '£0.00';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF141418),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border(
                bottom: BorderSide(
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE8C55A), Color(0xFFB38F26)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      CupertinoIcons.sparkles,
                      color: Color(0xFF0F0F13),
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tierName,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        isPaid
                            ? (isCancelScheduled ? 'Cancels on billing cycle end' : 'Renews monthly')
                            : 'Standard free access tier',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: isCancelScheduled
                              ? const Color(0xFFE8C55A)
                              : Colors.white60,
                        ),
                      ),
                    ],
                  ),
                ),
                _buildStatusChip(isPaid, isCancelScheduled),
              ],
            ),
          ),

          // Pricing & Billing Info
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MONTHLY PRICE',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white38,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$monthlyPrice / month',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFFF5E6BE),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          isCancelScheduled ? 'EXPIRY DATE' : 'NEXT BILLING DATE',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white38,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isPaid ? formattedEndDate : 'N/A',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(color: Colors.white10),
                const SizedBox(height: 14),

                // Benefits
                Text(
                  'INCLUDED MEMBERSHIP PERKS',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFD4AF37),
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 10),
                if (currentTier != null && currentTier.benefits.isNotEmpty)
                  ...currentTier.benefits.map((b) => _buildBenefitBullet(b))
                else ...[
                  _buildBenefitBullet('Exclusive VIP Lounge & Table Reservations'),
                  _buildBenefitBullet('Earn Strips Rewards on every reservation'),
                  _buildBenefitBullet('Priority Event & Showcase Invitations'),
                  _buildBenefitBullet('Members-only digital wallet card'),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(bool isPaid, bool isCancelScheduled) {
    final Color color;
    final String label;

    if (!isPaid) {
      color = Colors.white54;
      label = 'LITE';
    } else if (isCancelScheduled) {
      color = const Color(0xFFE8C55A);
      label = 'CANCEL PENDING';
    } else {
      color = const Color(0xFF4ADE80);
      label = 'ACTIVE';
    }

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

  Widget _buildBenefitBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            color: Color(0xFFD4AF37),
            size: 15,
          ),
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

  Widget _buildActionButtons(
    BuildContext context,
    UserProfile? profile,
    MembershipTier? currentTier,
    String formattedEndDate,
  ) {
    return Column(
      children: [
        // Easy-to-find Cancel Membership Button
        AppleTouchFeedback(
          pressedScale: 0.97,
          onTap: () => _showCancellationDialog(context, profile, currentTier, formattedEndDate),
          child: Container(
            width: double.infinity,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.red.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.red.withValues(alpha: 0.4),
                width: 1,
              ),
            ),
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cancel_outlined, color: Color(0xFFFF6B6B), size: 18),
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
        const SizedBox(height: 12),

        // Switch or Upgrade Plan
        AppleTouchFeedback(
          pressedScale: 0.97,
          onTap: () => context.push(AppRoutes.membershipPaywall),
          child: Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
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
                  color: Colors.white70,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUpgradeToPaidButton(BuildContext context) {
    return AppleTouchFeedback(
      pressedScale: 0.97,
      onTap: () => context.push(AppRoutes.membershipPaywall),
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFE8C55A), Color(0xFFD4AF37), Color(0xFFB38F26)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.sparkles, color: Color(0xFF0F0F13), size: 18),
              const SizedBox(width: 8),
              Text(
                'Join VIP Membership',
                style: GoogleFonts.poppins(
                  fontSize: 14,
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

  Widget _buildCoolingOffSection(
    BuildContext context,
    UserProfile? profile,
    MembershipTier? currentTier,
    String formattedEndDate,
  ) {
    final isWithinCoolingOff = profile?.isWithinCoolingOffPeriod ?? false;
    final isPaid = profile?.isMembershipActive ?? false;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF141418),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.policy_outlined,
                color: Color(0xFFD4AF37),
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                '14-Day Statutory Cooling-Off Rights',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Under UK Consumer Contracts Regulations, you have the legal right to cancel your membership within 14 days of joining and receive a refund to your original payment method.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              height: 1.45,
              color: Colors.white60,
            ),
          ),
          const SizedBox(height: 14),

          if (isPaid && isWithinCoolingOff) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2A1E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF4ADE80).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded,
                      color: Color(0xFF4ADE80), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You are currently within your initial 14-day cooling-off period.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: const Color(0xFF4ADE80),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppleTouchFeedback(
              pressedScale: 0.97,
              onTap: () => _showCoolingOffDialog(context, profile, currentTier),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
                  ),
                ),
                child: Center(
                  child: Text(
                    'Exercise 14-Day Right & Request Refund',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFD4AF37),
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            Text(
              isPaid
                  ? 'Your membership is outside the initial 14-day cooling-off window. You may cancel at any time above—your paid benefits remain active until $formattedEndDate, and zero further monthly charges will be incurred.'
                  : 'Statutory 14-day cooling-off rights apply immediately upon purchasing any paid VIP package.',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: Colors.white38,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSupportFooter() {
    return Center(
      child: Column(
        children: [
          Text(
            'Need help or have questions about billing?',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: Colors.white38,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Contact Member Concierge at support@tigerbay.co.uk',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: const Color(0xFFD4AF37),
            ),
          ),
        ],
      ),
    );
  }

  // ── Self-Service Cancellation Dialog ─────────────────────────────────────
  void _showCancellationDialog(
    BuildContext context,
    UserProfile? profile,
    MembershipTier? currentTier,
    String formattedEndDate,
  ) {
    String selectedReason = 'Too expensive';
    final reasons = [
      'Too expensive',
      'Not visiting the lounge enough',
      'Moving away from the area',
      'Switching to free Lite version',
      'Other reason',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            decoration: const BoxDecoration(
              color: Color(0xFF141418),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFFF6B6B), size: 24),
                    const SizedBox(width: 10),
                    Text(
                      'Cancel Membership',
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Clear terms
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildBulletPoint('Benefits remain active until:', formattedEndDate),
                      const SizedBox(height: 8),
                      _buildBulletPoint('Future payments:', 'Zero further monthly payments will be taken.'),
                      const SizedBox(height: 8),
                      _buildBulletPoint('Account on $formattedEndDate:', 'Automatically switches to the free Lite tier.'),
                      const SizedBox(height: 8),
                      _buildBulletPoint('Confirmation:', 'We will send a cancellation confirmation email to ${profile?.email ?? 'your email'}.'),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Reason picker
                Text(
                  'Reason for cancellation (optional):',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedReason,
                  dropdownColor: const Color(0xFF1E1E24),
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                  ),
                  items: reasons
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setSheetState(() => selectedReason = val);
                    }
                  },
                ),
                const SizedBox(height: 24),

                // Action buttons
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        child: Text(
                          'Keep Membership',
                          style: GoogleFonts.poppins(
                            color: Colors.white60,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppleTouchFeedback(
                        pressedScale: 0.96,
                        onTap: () async {
                          Navigator.of(sheetCtx).pop();
                          await _processCancellation(
                            reason: selectedReason,
                            isCoolingOff: false,
                          );
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF4B4B),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Center(
                            child: Text(
                              'Confirm Cancellation',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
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

  // ── Statutory 14-Day Cooling-off Dialog ──────────────────────────────────
  void _showCoolingOffDialog(
    BuildContext context,
    UserProfile? profile,
    MembershipTier? currentTier,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF18181D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: const Color(0xFFD4AF37).withValues(alpha: 0.3)),
        ),
        title: Text(
          '14-Day Statutory Cancellation & Refund',
          style: GoogleFonts.playfairDisplay(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You are exercising your statutory right to cancel within 14 days of purchase under the UK Consumer Contracts Regulations 2013.',
              style: GoogleFonts.poppins(fontSize: 12.5, color: Colors.white70),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• Formal statutory refund claim logged under UK CCR (2013).',
                    style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Paid benefits end immediately upon confirmation.',
                    style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Account reverts immediately to the free Lite tier.',
                    style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.white70),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '• Finance department reconciles payment attribution and issues card reimbursement within statutory 14 days.',
                    style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Back',
              style: GoogleFonts.poppins(color: Colors.white60),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              await _processCancellation(
                reason: 'Statutory 14-day cooling-off rights exercised',
                isCoolingOff: true,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD4AF37),
              foregroundColor: const Color(0xFF0F0F13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              'Submit Statutory Claim',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulletPoint(String title, String value) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.poppins(fontSize: 12, height: 1.4),
        children: [
          TextSpan(
            text: '$title ',
            style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Future<void> _processCancellation({
    required String reason,
    required bool isCoolingOff,
  }) async {
    setState(() => _isSubmitting = true);
    try {
      final profile = ref.read(userProfileProvider);
      final claim = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .cancelMembership(
            reason: reason,
            isCoolingOff: isCoolingOff,
            branchId: profile?.homeSiteId,
          );

      if (!mounted) return;

      if (isCoolingOff) {
        final claimRef = claim?.claimReference ??
            'TB-CCR-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF141418),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.4),
              ),
            ),
            title: Row(
              children: [
                const Icon(Icons.verified_outlined,
                    color: Color(0xFFD4AF37), size: 24),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Statutory Claim Lodged',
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
                  'Your cancellation has been processed under the UK Consumer Contracts Regulations 2013. Your membership has ended and your account is now on the free Lite tier.',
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
                        'STATUTORY CLAIM REFERENCE:',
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
                          color: const Color(0xFFD4AF37),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'STATUS: Pending Accounts Reconciliation',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFFE8C55A),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Our finance department verifies the original payment transaction attribution and issues reimbursement back to your payment card within 14 days.',
                        style: GoogleFonts.poppins(
                          color: Colors.white60,
                          fontSize: 11,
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
                onPressed: () {
                  Navigator.of(ctx).pop();
                  if (mounted) context.pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD4AF37),
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Done',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cancellation confirmed. Benefits remain active until billing period ends.',
            ),
            backgroundColor: Color(0xFF1C2A1E),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
