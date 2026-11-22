/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Refund Ticket Model
/// ═══════════════════════════════════════════════════════════════════════════
/// Represents an official statutory reimbursement claim lodged in the
/// `subscription_cancellations` table for administrative review under the
/// UK Consumer Contracts Regulations 2013 (14-day cooling-off rule).
class RefundTicket {
  final String id;
  final String userId;
  final String customerName;
  final String? customerEmail;
  final String? phoneNumber;
  final int? membershipTierId;
  final String accountHolderName;
  final String? bankName;
  final String sortCode;
  final String accountNumber;
  final String? iban;
  final String reason;
  final String status;
  final String? adminNotes;
  final DateTime? processedAt;
  final DateTime createdAt;

  const RefundTicket({
    required this.id,
    required this.userId,
    required this.customerName,
    this.customerEmail,
    this.phoneNumber,
    this.membershipTierId,
    required this.accountHolderName,
    this.bankName,
    required this.sortCode,
    required this.accountNumber,
    this.iban,
    required this.reason,
    required this.status,
    this.adminNotes,
    this.processedAt,
    required this.createdAt,
  });

  factory RefundTicket.fromMap(Map<String, dynamic> map) {
    return RefundTicket(
      id: map['id']?.toString() ?? '',
      userId: map['user_id']?.toString() ?? '',
      customerName: map['customer_name']?.toString() ?? '',
      customerEmail: map['customer_email']?.toString(),
      phoneNumber: map['phone_number']?.toString(),
      membershipTierId: map['membership_tier_id'] is int
          ? map['membership_tier_id'] as int
          : int.tryParse(map['membership_tier_id']?.toString() ?? ''),
      accountHolderName: map['account_holder_name']?.toString() ?? '',
      bankName: map['bank_name']?.toString(),
      sortCode: map['sort_code']?.toString() ?? '',
      accountNumber: map['account_number']?.toString() ?? '',
      iban: map['iban']?.toString(),
      reason: map['reason']?.toString() ?? '',
      status: (map['status']?.toString() ?? 'pending').toLowerCase(),
      adminNotes: map['admin_notes']?.toString(),
      processedAt: map['processed_at'] != null
          ? DateTime.tryParse(map['processed_at'].toString())
          : null,
      createdAt: map['created_at'] != null
          ? (DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  /// Formatted masked sort code for privacy (e.g. ••-••-12)
  String get maskedSortCode {
    final clean = sortCode.replaceAll(RegExp(r'\D'), '');
    if (clean.length >= 6) {
      return '••-••-${clean.substring(clean.length - 2)}';
    }
    return sortCode.isNotEmpty ? '••••••' : 'N/A';
  }

  /// Formatted masked account number for privacy (e.g. ••••3456)
  String get maskedAccountNumber {
    final clean = accountNumber.replaceAll(RegExp(r'\D'), '');
    if (clean.length >= 4) {
      return '••••${clean.substring(clean.length - 4)}';
    }
    return accountNumber.isNotEmpty ? '••••••••' : 'N/A';
  }

  /// Human-friendly display reference for ticket tracking
  String get referenceCode {
    if (id.length >= 8) {
      return 'TB-CCR-${id.substring(0, 8).toUpperCase()}';
    }
    return 'TB-CCR-${createdAt.millisecondsSinceEpoch.toString().substring(7)}';
  }

  bool get isPending =>
      status == 'pending' || status == 'under_review' || status == 'submitted';

  bool get isApproved =>
      status == 'approved' ||
      status == 'completed' ||
      status == 'processed' ||
      status == 'paid';

  bool get isRejected =>
      status == 'rejected' || status == 'declined' || status == 'cancelled';
}
