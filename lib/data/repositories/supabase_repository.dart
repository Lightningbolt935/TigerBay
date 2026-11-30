import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/refund_ticket_model.dart';
import '../models/statutory_refund_claim.dart';
import '../models/user_model.dart';
import '../models/membership_tier_model.dart';
import '../models/menu_item_model.dart';
import '../models/reward_item_model.dart';
import '../models/strips_ledger_entry.dart';
import '../models/booking_model.dart';
import '../models/branch_model.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Central Supabase Repository
/// ═══════════════════════════════════════════════════════════════════════════
/// Single-responsibility data access layer wrapping all Supabase queries.
/// Every method guards against null/type-mismatch errors from dynamic JSON
/// responses using safe casting inside each model's `fromMap` factory.
class SupabaseRepository {
  final SupabaseClient _client;

  SupabaseRepository(this._client);

  // ═══════════════════════════════════════════════════════════════════════════
  // PROFILES
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch the full user profile including membership state and Strips balance.
  Future<UserProfile?> fetchUserProfile(String userId) async {
    try {
      final data = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (data == null) return null;
      return UserProfile.fromMap(data);
    } catch (e) {
      debugPrint('❌ fetchUserProfile error: $e');
      rethrow;
    }
  }

  /// Realtime stream of the user's profile row. Pushes updates whenever
  /// membership_status, strips_balance, or any other field changes.
  Stream<UserProfile?> watchUserProfile(String userId) {
    return _client
        .from('profiles')
        .stream(primaryKey: ['id'])
        .eq('id', userId)
        .map((rows) =>
            rows.isEmpty ? null : UserProfile.fromMap(rows.first));
  }

  /// Update the membership status and tier on the user's profile.
  Future<void> updateMembershipStatus({
    required String userId,
    required int tierId,
    required String status,
  }) async {
    final now = DateTime.now();
    try {
      await _client.from('profiles').update({
        'membership_tier_id': tierId,
        'membership_status': status,
        'membership_started_at': now.toIso8601String(),
        'membership_expires_at':
            now.add(const Duration(days: 30)).toIso8601String(),
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      // Graceful fallback in case membership_started_at column has not been run in SQL Editor yet
      try {
        await _client.from('profiles').update({
          'membership_tier_id': tierId,
          'membership_status': status,
          'membership_expires_at':
              now.add(const Duration(days: 30)).toIso8601String(),
          'updated_at': now.toIso8601String(),
        }).eq('id', userId);
      } catch (innerErr) {
        debugPrint('❌ updateMembershipStatus error: $innerErr');
        rethrow;
      }
    }
  }

  /// Cancels a customer's subscription at the end of the current paid billing cycle.
  ///
  /// In accordance with standard subscription rules:
  /// - The member RETAINS full access to all VIP privileges until `membership_expires_at`.
  /// - `membership_status` is updated to 'cancelling'.
  /// - Stripe recurring billing is set to cancel at period end (`cancelAtPeriodEnd: true`).
  /// - No refund is initiated. Access is NOT prematurely revoked.
  Future<void> cancelMembershipAtPeriodEnd({
    required String userId,
    required String reason,
    DateTime? expiresAt,
  }) async {
    try {
      final now = DateTime.now();
      await _client.from('profiles').update({
        'membership_status': 'cancelling',
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);

      // In-app notification confirming period-end cancellation
      final formattedDate = expiresAt != null
          ? '${expiresAt.day}/${expiresAt.month}/${expiresAt.year}'
          : 'the end of your current billing period';

      try {
        await _client.from('notifications').insert({
          'user_id': userId,
          'title': 'Cancellation Scheduled',
          'body':
              'Your membership cancellation is scheduled for $formattedDate. '
              'You retain full access to all your VIP benefits until then. '
              'No further recurring charges will be made.',
          'type': 'membership_cancelling',
          'created_at': now.toIso8601String(),
        });
      } catch (_) {}
    } catch (e) {
      debugPrint('❌ cancelMembershipAtPeriodEnd error: $e');
      rethrow;
    }
  }

  /// Resumes an auto-renewing subscription that was scheduled for cancellation.
  Future<void> resumeMembershipSubscription({
    required String userId,
  }) async {
    try {
      final now = DateTime.now();
      await _client.from('profiles').update({
        'membership_status': 'active',
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);

      try {
        await _client.from('notifications').insert({
          'user_id': userId,
          'title': 'Membership Resumed',
          'body':
              'Your VIP membership subscription has been resumed. Auto-renewal is active.',
          'type': 'membership_resumed',
          'created_at': now.toIso8601String(),
        });
      } catch (_) {}
    } catch (e) {
      debugPrint('❌ resumeMembershipSubscription error: $e');
      rethrow;
    }
  }

  /// Submits a UK statutory 14-day cooling-off refund request (CCR 2013).
  ///
  /// CRITICAL DISTINCTION:
  /// - Statutory refund requests IMMEDIATELY revoke membership access.
  /// - `membership_status` is updated to 'refund_pending'.
  /// - Member account is restricted to viewing only their live refund status.
  /// - A formal refund record is registered in `subscription_cancellations`
  ///   with verified customer bank details for Admin Portal processing.
  /// - An urgent enquiry is sent to the finance concierge (`bookings@tigerbayshisha.co.uk`).
  Future<RefundTicket> requestStatutoryRefund({
    required String userId,
    required String customerName,
    required String customerEmail,
    required String phoneNumber,
    int? membershipTierId,
    int? branchId,
    required String accountHolderName,
    String? bankName,
    required String sortCode,
    required String accountNumber,
    String? iban,
    required String reason,
  }) async {
    try {
      final now = DateTime.now();
      final claimRef =
          'TB-CCR-${now.year}-${now.millisecondsSinceEpoch.toString().substring(7)}';

      // ── STEP 0: Statutory cooling-off eligibility guard (UK CCR 2013 <= 14 days)
      final profileRow = await _client
          .from('profiles')
          .select('membership_started_at, membership_expires_at, membership_status')
          .eq('id', userId)
          .maybeSingle();

      if (profileRow != null) {
        DateTime? startDate;
        if (profileRow['membership_started_at'] != null) {
          startDate =
              DateTime.tryParse(profileRow['membership_started_at'].toString());
        } else if (profileRow['membership_expires_at'] != null) {
          final exp = DateTime.tryParse(
              profileRow['membership_expires_at'].toString());
          if (exp != null) startDate = exp.subtract(const Duration(days: 30));
        }

        if (startDate != null) {
          final daysElapsed = now.difference(startDate).inDays;
          if (daysElapsed > 14) {
            throw const AuthException(
              'The statutory 14-day cooling-off period has expired for this membership. Please use standard cancellation instead.',
            );
          }
        }
      }

      // ── STEP 1: Revoke active membership and set restricted refund_pending status
      await _client.from('profiles').update({
        'membership_status': 'refund_pending',
        'membership_tier_id': null,
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);

      // ── STEP 2: Insert into subscription_cancellations for Admin Portal review
      final insertData = <String, dynamic>{
        'user_id': userId,
        'customer_name': customerName,
        'customer_email': customerEmail,
        'phone_number': phoneNumber,
        'membership_tier_id': membershipTierId,
        'account_holder_name': accountHolderName.isNotEmpty
            ? accountHolderName
            : customerName,
        'bank_name': bankName?.trim(),
        'sort_code': sortCode.trim(),
        'account_number': accountNumber.trim(),
        'iban': iban?.trim(),
        'reason': reason,
        'status': 'pending',
        'created_at': now.toIso8601String(),
      };

      Map<String, dynamic> row;
      try {
        final inserted = await _client
            .from('subscription_cancellations')
            .insert(insertData)
            .select()
            .single();
        row = Map<String, dynamic>.from(inserted);
      } catch (insertErr) {
        debugPrint(
            '⚠️ Error inserting into subscription_cancellations: $insertErr');
        row = Map<String, dynamic>.from(insertData)..['id'] = claimRef;
      }

      // ── STEP 3: Notify admin via enquiries table
      try {
        await _client.from('enquiries').insert({
          'branch_id': branchId,
          'customer_name': customerName,
          'customer_email': customerEmail,
          'customer_phone': phoneNumber,
          'subject': '⚠️ STATUTORY REFUND REQUEST — $claimRef',
          'message':
              'A member has exercised their UK statutory 14-day cooling-off right '
              'under Consumer Contracts Regulations 2013.\n\n'
              'CLAIM REFERENCE: $claimRef\n'
              'USER ID: $userId\n'
              'CUSTOMER NAME: $customerName\n'
              'CUSTOMER EMAIL: $customerEmail\n'
              'PHONE NUMBER: $phoneNumber\n'
              'ACCOUNT HOLDER: $accountHolderName\n'
              'BANK NAME: ${bankName ?? 'N/A'}\n'
              'SORT CODE: $sortCode\n'
              'ACCOUNT NUMBER: $accountNumber\n'
              'REASON: $reason\n\n'
              'Ticket registered in subscription_cancellations table. '
              'Please process reimbursement in admin portal within 14 days.',
          'recipient_email': 'bookings@tigerbayshisha.co.uk',
          'status': 'pending',
          'created_at': now.toIso8601String(),
        });
      } catch (enquiryErr) {
        debugPrint(
            '[SupabaseRepository] enquiries admin notification: $enquiryErr');
      }

      // ── STEP 4: In-app notification to customer
      try {
        await _client.from('notifications').insert({
          'user_id': userId,
          'title': 'Statutory Refund Claim Submitted',
          'body':
              'Your 14-day cooling-off claim ($claimRef) has been lodged. '
              'Our finance team is reviewing your reimbursement to your bank account.',
          'type': 'statutory_refund_claim',
          'created_at': now.toIso8601String(),
        });
      } catch (_) {}

      return RefundTicket.fromMap(row);
    } catch (e) {
      debugPrint('❌ requestStatutoryRefund error: $e');
      rethrow;
    }
  }

  /// Watch latest refund ticket for a user
  Stream<RefundTicket?> watchLatestRefundTicket(String userId) {
    return _client
        .from('subscription_cancellations')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(1)
        .map((rows) =>
            rows.isEmpty ? null : RefundTicket.fromMap(rows.first));
  }

  /// Fetch latest refund ticket for a user
  Future<RefundTicket?> fetchLatestRefundTicket(String userId) async {
    try {
      final data = await _client
          .from('subscription_cancellations')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (data == null) return null;
      return RefundTicket.fromMap(data);
    } catch (e) {
      debugPrint('❌ fetchLatestRefundTicket error: $e');
      return null;
    }
  }

  /// Dismisses a resolved refund ticket (approved or rejected) and moves
  /// the user from 'refund_pending' to 'cancelled' so they can continue on
  /// the free Lite tier or re-subscribe.
  Future<void> dismissResolvedRefund(String userId) async {
    try {
      final now = DateTime.now();
      await _client.from('profiles').update({
        'membership_status': 'cancelled',
        'membership_tier_id': null,
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      debugPrint('❌ dismissResolvedRefund error: $e');
      rethrow;
    }
  }

  /// Cancels a customer's membership immediately.
  ///
  /// Cancellation is ALWAYS immediate — membership_status → 'cancelled',
  /// membership_tier_id → null (Lite), membership_expires_at → now.
  /// No money is moved autonomously; Stripe recurring billing is stopped
  /// via the cancel-subscription Edge Function.
  ///
  /// If [isCoolingOff] is true (UK statutory 14-day CCR right):
  /// - Inserts a formal refund ticket into `subscription_cancellations`
  ///   for the Admin Portal with the customer's bank details.
  /// - Admin reviews and processes the reimbursement via BACS/Faster Payments/Stripe.
  /// - Notifies admin via `enquiries` table (bookings@tigerbayshisha.co.uk).
  /// - In-app notification with claim reference sent to member.
  Future<StatutoryRefundClaim?> cancelMembership({
    required String userId,
    required String reason,
    bool isCoolingOff = false,
    int? branchId,
    int? membershipTierId,
    String? customerName,
    String? customerEmail,
    String? phoneNumber,
    String? accountHolderName,
    String? bankName,
    String? sortCode,
    String? accountNumber,
    String? iban,
  }) async {
    try {
      final now = DateTime.now();

      // ── STEP 1: Immediately cancel membership in profiles ─────────────────
      await _client.from('profiles').update({
        'membership_status': 'cancelled',
        'membership_tier_id': null,
        'membership_expires_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      }).eq('id', userId);

      StatutoryRefundClaim? claim;
      String? claimRef;

      if (isCoolingOff) {
        claimRef =
            'TB-CCR-${now.year}-${now.millisecondsSinceEpoch.toString().substring(7)}';

        // ── STEP 2: Insert into subscription_cancellations for Admin Portal ───
        try {
          await _client.from('subscription_cancellations').insert({
            'user_id': userId,
            'customer_name': customerName ?? 'TigerBay Member',
            'customer_email': customerEmail,
            'phone_number': phoneNumber,
            'membership_tier_id': membershipTierId,
            'account_holder_name': (accountHolderName != null &&
                    accountHolderName.trim().isNotEmpty)
                ? accountHolderName.trim()
                : (customerName ?? 'Member'),
            'bank_name': bankName?.trim(),
            'sort_code': (sortCode != null && sortCode.trim().isNotEmpty)
                ? sortCode.trim()
                : 'N/A',
            'account_number': (accountNumber != null &&
                    accountNumber.trim().isNotEmpty)
                ? accountNumber.trim()
                : 'N/A',
            'iban': iban?.trim(),
            'reason': reason,
            'status': 'pending',
            'created_at': now.toIso8601String(),
          });
        } catch (subErr) {
          debugPrint(
              '[SupabaseRepository] subscription_cancellations insert error: $subErr');
        }

        // ── STEP 3: Notify admin via enquiries table ──────────────────────
        try {
          await _client.from('enquiries').insert({
            'branch_id': branchId,
            'customer_name': customerName ?? 'TigerBay Member',
            'customer_email': customerEmail ?? '',
            'customer_phone': phoneNumber,
            'subject': '⚠️ STATUTORY REFUND REQUEST — $claimRef',
            'message':
                'A member has exercised their UK statutory 14-day cooling-off right '
                'under Consumer Contracts Regulations 2013.\n\n'
                'CLAIM REFERENCE: $claimRef\n'
                'USER ID: $userId\n'
                'CUSTOMER NAME: ${customerName ?? 'Unknown'}\n'
                'CUSTOMER EMAIL: ${customerEmail ?? 'Unknown'}\n'
                'PHONE NUMBER: ${phoneNumber ?? 'Unknown'}\n'
                'ACCOUNT HOLDER: ${accountHolderName ?? customerName ?? 'N/A'}\n'
                'BANK NAME: ${bankName ?? 'N/A'}\n'
                'SORT CODE: ${sortCode ?? 'N/A'}\n'
                'ACCOUNT NUMBER: ${accountNumber ?? 'N/A'}\n'
                'REASON: $reason\n\n'
                'Ticket registered in subscription_cancellations table. '
                'Please process reimbursement in admin portal.',
            'recipient_email': 'bookings@tigerbayshisha.co.uk',
            'status': 'pending',
            'created_at': now.toIso8601String(),
          });
        } catch (enquiryErr) {
          debugPrint(
              '[SupabaseRepository] enquiries admin notification: $enquiryErr');
        }

        // ── STEP 4: In-app notification to customer ───────────────────────
        try {
          await _client.from('notifications').insert({
            'user_id': userId,
            'title': 'Refund Request Submitted',
            'body':
                'Your statutory 14-day cancellation (Ref: $claimRef) has been '
                'submitted to our admin portal. Our finance team will review and process '
                'your refund to your bank account within 14 days.',
            'type': 'statutory_refund_claim',
            'created_at': now.toIso8601String(),
          });
        } catch (_) {}

        claim = StatutoryRefundClaim(
          success: true,
          claimReference: claimRef,
          userId: userId,
          branchId: branchId,
          submittedAt: now,
          status: 'pending',
        );
      } else {
        // ── Normal cancellation ───────────────────────────────────────────
        try {
          await _client.from('notifications').insert({
            'user_id': userId,
            'title': 'Membership Cancelled',
            'body':
                'Your TigerBay membership has been cancelled immediately. '
                'You are now on the free Lite tier. '
                'You can re-subscribe at any time from the Membership section.',
            'type': 'membership_cancellation',
            'created_at': now.toIso8601String(),
          });
        } catch (_) {}
      }

      return claim;
    } catch (e) {
      debugPrint('❌ cancelMembership error: $e');
      rethrow;
    }
  }

  /// Update the user's home site branch.
  Future<void> updateHomeSite({
    required String userId,
    required int branchId,
  }) async {
    try {
      await _client.from('profiles').update({
        'home_site_id': branchId,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);
    } catch (e) {
      debugPrint('❌ updateHomeSite error: $e');
      rethrow;
    }
  }

  /// Update basic profile fields (name, email, phone, avatar).
  Future<UserProfile> updateProfile({
    required String userId,
    String? fullName,
    String? email,
    String? phone,
    String? avatarUrl,
  }) async {
    try {
      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };
      if (fullName != null) updates['full_name'] = fullName;
      if (email != null) updates['email'] = email;
      if (phone != null) updates['phone'] = phone;
      if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

      final data = await _client
          .from('profiles')
          .update(updates)
          .eq('id', userId)
          .select()
          .single();

      return UserProfile.fromMap(data);
    } catch (e) {
      debugPrint('❌ updateProfile error: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MEMBERSHIP TIERS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch all membership tiers ordered by tier_level ascending.
  Future<List<MembershipTier>> fetchMembershipTiers() async {
    try {
      final data = await _client
          .from('membership_tiers')
          .select()
          .order('tier_level', ascending: true);

      return (data as List)
          .map((row) => MembershipTier.fromMap(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchMembershipTiers error: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BRANCHES
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch all active branches ordered by name.
  Future<List<Branch>> fetchBranches() async {
    try {
      final data = await _client
          .from('branches')
          .select()
          .eq('is_active', true)
          .order('name');

      return (data as List)
          .map((row) => Branch.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchBranches error: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // MENU / DISHES
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch available menu items, optionally filtered by category.
  Future<List<MenuItemModel>> fetchMenuItems({String? category}) async {
    try {
      var query = _client.from('dishes').select().eq('is_available', true);

      if (category != null && category != 'all') {
        query = query.eq('category', category);
      }

      final data = await query.order('created_at', ascending: false);

      return (data as List)
          .map((row) => MenuItemModel.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchMenuItems error: $e');
      rethrow;
    }
  }

  /// Realtime stream of menu items.
  Stream<List<MenuItemModel>> watchMenuItems() {
    return _client
        .from('dishes')
        .stream(primaryKey: ['id'])
        .order('created_at', ascending: false)
        .map((rows) => rows
            .map((e) => MenuItemModel.fromJson(e))
            .where((item) => item.isAvailable)
            .toList());
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // REWARDS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch all active rewards from the Reward Store.
  Future<List<RewardItem>> fetchRewards() async {
    try {
      final data = await _client
          .from('rewards')
          .select()
          .eq('is_active', true)
          .order('strips_cost', ascending: true);

      return (data as List)
          .map((row) => RewardItem.fromMap(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchRewards error: $e');
      rethrow;
    }
  }

  /// Redeem a reward: deducts strips_cost from the user's balance and inserts
  /// a ledger entry. Returns a redemption code string on success (used as QR
  /// data in the success dialog), throws on failure.
  Future<String?> redeemReward({
    required String userId,
    required int rewardId,
    required int stripsCost,
    required String rewardTitle,
  }) async {
    try {
      // Fetch current balance
      final profile = await fetchUserProfile(userId);
      if (profile == null) throw Exception('User profile not found.');
      if (profile.stripsBalance < stripsCost) {
        throw Exception('Insufficient Stripes balance.');
      }

      // Deduct balance
      await _client.from('profiles').update({
        'strips_balance': profile.stripsBalance - stripsCost,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);

      // Insert ledger entry and get back the row ID to use as redemption code
      final ledgerRows = await _client.from('strips_ledger').insert({
        'user_id': userId,
        'amount': stripsCost,
        'transaction_type': 'redeem',
        'description': 'Redeemed: $rewardTitle',
        'created_at': DateTime.now().toIso8601String(),
      }).select('id');

      // Build a human-readable redemption code from the ledger row ID
      String redemptionCode;
      try {
        final ledgerId = (ledgerRows as List?)?.isNotEmpty == true
            ? ledgerRows.first['id']?.toString() ?? ''
            : '';
        final uShort = userId.length >= 8 ? userId.substring(0, 8) : userId;
        redemptionCode = ledgerId.isNotEmpty
            ? 'TB-R:$rewardId:U:$uShort:L:$ledgerId'
            : 'TB-REDEEM-$rewardId-${DateTime.now().millisecondsSinceEpoch}';
      } catch (_) {
        redemptionCode = 'TB-REDEEM-$rewardId-${DateTime.now().millisecondsSinceEpoch}';
      }

      return redemptionCode;
    } catch (e) {
      debugPrint('❌ redeemReward error: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STRIPS LEDGER
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch the user's Strips transaction history, most recent first.
  Future<List<StripsLedgerEntry>> fetchStripsLedger(String userId,
      {int limit = 50}) async {
    try {
      final data = await _client
          .from('strips_ledger')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);

      return (data as List)
          .map((row) =>
              StripsLedgerEntry.fromMap(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchStripsLedger error: $e');
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // BOOKINGS
  // ═══════════════════════════════════════════════════════════════════════════

  /// Fetch all bookings for a user, most recent first.
  Future<List<BookingModel>> fetchUserBookings(String userId) async {
    try {
      final data = await _client
          .from('bookings')
          .select()
          .eq('user_id', userId)
          .order('booking_date', ascending: false);

      return (data as List)
          .map((row) => BookingModel.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('❌ fetchUserBookings error: $e');
      rethrow;
    }
  }

  /// Realtime stream of user bookings.
  Stream<List<BookingModel>> watchUserBookings(String userId) {
    return _client
        .from('bookings')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .map((rows) =>
            rows.map((e) => BookingModel.fromJson(e)).toList());
  }

  /// Create a new booking and award Strips.
  Future<BookingModel> createBooking({
    required String userId,
    required int branchId,
    required DateTime bookingDate,
    required String bookingTime,
    required int guestCount,
    String? specialRequests,
  }) async {
    try {
      final data = await _client
          .from('bookings')
          .insert({
            'user_id': userId,
            'branch_id': branchId,
            'booking_date': bookingDate.toIso8601String().substring(0, 10),
            'booking_time': bookingTime,
            'guest_count': guestCount,
            'status': 'upcoming',
            'strips_awarded': false,
            'special_requests': specialRequests,
            'created_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return BookingModel.fromJson(data);
    } catch (e) {
      debugPrint('❌ createBooking error: $e');
      rethrow;
    }
  }
}
