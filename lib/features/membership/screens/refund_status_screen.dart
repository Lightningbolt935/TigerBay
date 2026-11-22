import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tigerbay_app/data/models/refund_ticket_model.dart';
import 'package:tigerbay_app/features/auth/providers/auth_provider.dart';
import 'package:tigerbay_app/features/profile/providers/membership_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TigerBay International — Dedicated Refund Status Screen
// ═══════════════════════════════════════════════════════════════════════════
// Displayed when an account is in the restricted `refund_pending` state.
// Member features are securely gated while providing live status tracking
// under UK Consumer Contracts Regulations 2013 (14-day statutory SLA).
// ═══════════════════════════════════════════════════════════════════════════
class RefundStatusScreen extends ConsumerStatefulWidget {
  const RefundStatusScreen({super.key});

  @override
  ConsumerState<RefundStatusScreen> createState() => _RefundStatusScreenState();
}

class _RefundStatusScreenState extends ConsumerState<RefundStatusScreen> {
  static const _bg = Color(0xFF09090B);
  static const _card = Color(0xFF141418);
  static const _gold = Color(0xFFD4AF37);
  static const _goldLight = Color(0xFFE8C55A);

  bool _isDismissing = false;

  @override
  Widget build(BuildContext context) {
    final ticketAsync = ref.watch(latestRefundTicketProvider);

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Refund Request',
          style: GoogleFonts.playfairDisplay(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded, color: Colors.white70, size: 20),
            onPressed: () => _handleSignOut(context),
          ),
        ],
      ),
      body: ticketAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: _gold),
        ),
        error: (err, _) => _buildErrorState(context, err),
        data: (ticket) => _buildContent(context, ticket),
      ),
    );
  }

  Widget _buildContent(BuildContext context, RefundTicket? ticket) {
    final isPending = ticket == null || ticket.isPending;
    final isApproved = ticket?.isApproved ?? false;
    final isRejected = ticket?.isRejected ?? false;

    final statusColor = isApproved
        ? const Color(0xFF4ADE80)
        : (isRejected ? const Color(0xFFF87171) : _gold);

    final statusLabel = isApproved
        ? 'Approved & Processed'
        : (isRejected ? 'Claim Rejected' : 'Under Review');

    final statusDesc = isApproved
        ? 'Your statutory refund has been approved. The funds have been released to your designated UK bank account.'
        : (isRejected
            ? 'Your refund claim could not be approved. Please review the details below or contact our concierge.'
            : 'Your 14-day statutory cancellation claim has been received by our accounts desk. In accordance with UK law, reviews and reimbursements are processed within 14 calendar days.');

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
      children: [
        // ── 1. Hero Status Card (Apple Wallet Aesthetic) ─────────────────────
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                statusColor.withValues(alpha: 0.12),
                const Color(0xFF0F0F13),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: statusColor.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: statusColor.withValues(alpha: 0.08),
                blurRadius: 28,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isApproved
                          ? Icons.check_circle_rounded
                          : (isRejected
                              ? Icons.error_outline_rounded
                              : Icons.hourglass_top_rounded),
                      color: statusColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STATUTORY CLAIM STATUS',
                          style: GoogleFonts.poppins(
                            color: statusColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                        Text(
                          statusLabel,
                          style: GoogleFonts.playfairDisplay(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                statusDesc,
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              if (ticket != null) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      Text(
                        'Claim Ref:',
                        style: GoogleFonts.poppins(
                          color: Colors.white38,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ticket.referenceCode,
                          style: GoogleFonts.poppins(
                            color: _goldLight,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(
                              ClipboardData(text: ticket.referenceCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Claim reference copied to clipboard.',
                                style: GoogleFonts.poppins(fontSize: 12),
                              ),
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        child: const Icon(
                          Icons.copy_rounded,
                          color: Colors.white54,
                          size: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── 2. Claim & Destination Details (Apple Grouped Inset) ─────────────
        if (ticket != null)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CLAIM DETAILS',
                  style: GoogleFonts.poppins(
                    color: Colors.white38,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 14),
                _detailRow('Submitted:',
                    DateFormat('d MMMM yyyy, HH:mm').format(ticket.createdAt)),
                const Divider(color: Colors.white10, height: 20),
                _detailRow('Customer Name:', ticket.customerName),
                if (ticket.customerEmail != null &&
                    ticket.customerEmail!.isNotEmpty) ...[
                  const Divider(color: Colors.white10, height: 20),
                  _detailRow('Customer Email:', ticket.customerEmail!),
                ],
                if (ticket.phoneNumber != null &&
                    ticket.phoneNumber!.isNotEmpty) ...[
                  const Divider(color: Colors.white10, height: 20),
                  _detailRow('Phone Number:', ticket.phoneNumber!),
                ],
                const Divider(color: Colors.white10, height: 20),
                _detailRow('Account Holder:', ticket.accountHolderName),
                if (ticket.bankName != null && ticket.bankName!.isNotEmpty) ...[
                  const Divider(color: Colors.white10, height: 20),
                  _detailRow('Bank Name:', ticket.bankName!),
                ],
                const Divider(color: Colors.white10, height: 20),
                _detailRow('Sort Code:', ticket.maskedSortCode),
                const Divider(color: Colors.white10, height: 20),
                _detailRow('Account Number:', ticket.maskedAccountNumber),
                const Divider(color: Colors.white10, height: 20),
                _detailRow('Reason:', ticket.reason),
                if (ticket.adminNotes != null &&
                    ticket.adminNotes!.trim().isNotEmpty) ...[
                  const Divider(color: Colors.white10, height: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Desk Notes:',
                        style: GoogleFonts.poppins(
                          color: _gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ticket.adminNotes!,
                        style: GoogleFonts.poppins(
                          color: Colors.white70,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

        const SizedBox(height: 20),

        // ── 3. Legal Statutory Notice Card (UK CCR 2013) ─────────────────────
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFF111116),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.policy_outlined, color: _gold, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'UK Statutory SLA Notice',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Under Consumer Contracts (Information, Cancellation and Additional Charges) Regulations 2013, consumers exercising statutory cancellation rights receive reimbursement to their nominated UK bank account within 14 calendar days of notification.',
                      style: GoogleFonts.poppins(
                        color: Colors.white60,
                        fontSize: 11.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 28),

        // ── 4. Primary & Secondary Actions ───────────────────────────────────
        if (!isPending) ...[
          // When resolved (Approved or Rejected), member can transition to Free Lite
          AppleTouchFeedback(
            pressedScale: 0.97,
            onTap: _isDismissing ? null : () => _handleDismissAndContinue(context),
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE8C55A), _gold, Color(0xFFB38F26)],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: [
                  BoxShadow(
                    color: _gold.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: _isDismissing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF0F0F13),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(CupertinoIcons.sparkles,
                              color: Color(0xFF0F0F13), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Continue as Free Lite Member',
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
          ),
          const SizedBox(height: 14),
        ],

        // Concierge Contact Button
        AppleTouchFeedback(
          pressedScale: 0.97,
          onTap: () => _handleContactConcierge(context),
          child: Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.support_agent_rounded,
                      color: Colors.white70, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Contact Finance Concierge',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Sign Out Button
        Center(
          child: TextButton(
            onPressed: () => _handleSignOut(context),
            child: Text(
              'Sign Out of Account',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: Colors.white38,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              color: Colors.white38,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorState(BuildContext context, Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded,
                color: Color(0xFFF87171), size: 40),
            const SizedBox(height: 16),
            Text(
              'Unable to Load Claim Details',
              style: GoogleFonts.playfairDisplay(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your refund claim has been received by our desk. Please check back shortly or email concierge.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                color: Colors.white60,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => ref.refresh(latestRefundTicketProvider),
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: const Color(0xFF0F0F13),
              ),
              child: Text(
                'Retry',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleDismissAndContinue(BuildContext context) async {
    setState(() => _isDismissing = true);
    try {
      final success = await ref
          .read(membershipActivationNotifierProvider.notifier)
          .dismissResolvedRefund();

      if (!context.mounted) return;

      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not update account status. Please try again.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: Colors.red.shade800,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDismissing = false);
    }
  }

  Future<void> _handleContactConcierge(BuildContext context) async {
    final uri = Uri(
      scheme: 'mailto',
      path: 'bookings@tigerbayshisha.co.uk',
      queryParameters: {
        'subject': 'TigerBay Refund Enquiry',
      },
    );
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Please email bookings@tigerbayshisha.co.uk directly.',
              style: GoogleFonts.poppins(fontSize: 12.5),
            ),
            backgroundColor: const Color(0xFF141418),
          ),
        );
      }
    } catch (_) {}
  }

  Future<void> _handleSignOut(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141418),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white12),
        ),
        title: Text(
          'Sign Out',
          style: GoogleFonts.playfairDisplay(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          'Are you sure you want to sign out?',
          style: GoogleFonts.poppins(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: GoogleFonts.poppins(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            child: Text('Sign Out', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref.read(authProvider.notifier).signOut();
    }
  }
}
