/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Statutory Refund Claim Model
/// ═══════════════════════════════════════════════════════════════════════════
/// Represents an audited, formal claim lodged by a consumer exercising their
/// statutory 14-day cooling-off right under UK Consumer Contracts Regulations 2013.
/// Ensures safe financial governance, audit tracking, and prevents unverified
/// client-side fund drainage.
class StatutoryRefundClaim {
  final bool success;
  final String claimReference;
  final String userId;
  final int? branchId;
  final String? paymentReference;
  final DateTime submittedAt;
  final String status;
  final String message;

  const StatutoryRefundClaim({
    required this.success,
    required this.claimReference,
    required this.userId,
    this.branchId,
    this.paymentReference,
    required this.submittedAt,
    this.status = 'pending_verification',
    this.message =
        'Claim lodged under UK Consumer Contracts Regulations (2013). Accounts reconciliation in progress.',
  });
}
