import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/core/services/stripe_service.dart';
import 'package:tigerbay_app/data/models/membership_tier_model.dart';
import 'package:tigerbay_app/data/models/refund_ticket_model.dart';
import 'package:tigerbay_app/data/models/statutory_refund_claim.dart';
import 'package:tigerbay_app/features/auth/providers/auth_provider.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TigerBay International — Membership Tier & Activation Providers
// ═══════════════════════════════════════════════════════════════════════════

/// Database-driven tier list from `public.membership_tiers`, ordered by
/// tier_level ascending. Emits cached tiers immediately on Frame 1.
final membershipTiersProvider =
    StreamProvider<List<MembershipTier>>((ref) async* {
  final cached = ContentCacheService.getCachedMembershipTiers();
  if (cached.isNotEmpty) {
    yield cached;
  }

  final repo = ref.watch(supabaseRepositoryProvider);
  try {
    final fresh = await repo.fetchMembershipTiers();
    if (fresh.isNotEmpty) {
      ContentCacheService.cacheMembershipTiers(fresh);
      yield fresh;
    } else if (cached.isEmpty) {
      yield fresh;
    }
  } catch (_) {
    if (cached.isEmpty) rethrow;
  }
});

/// Currently selected page index in the PageView swiper.
final selectedTierIndexProvider = StateProvider<int>((ref) => 0);

/// The currently selected MembershipTier (derived from index + tier list).
final selectedTierProvider = Provider<MembershipTier?>((ref) {
  final tiersAsync = ref.watch(membershipTiersProvider);
  final index = ref.watch(selectedTierIndexProvider);

  return tiersAsync.whenData((tiers) {
    if (tiers.isEmpty) return null;
    return tiers[index.clamp(0, tiers.length - 1)];
  }).valueOrNull;
});

/// Selected payment method for the paywall screen.
final selectedPaymentMethodProvider =
    StateProvider<PaymentMethod>((ref) => PaymentMethod.cashAtVenue);

/// Payment method options for membership activation.
enum PaymentMethod {
  cashAtVenue('Cash at Venue'),
  posCard('Card POS Machine'),
  bankTransfer('Bank Transfer');

  final String displayName;
  const PaymentMethod(this.displayName);
}

// ── Membership Activation State ───────────────────────────────────────────

class MembershipActivationState {
  final bool isProcessing;
  final bool isSuccess;
  final String? error;

  const MembershipActivationState({
    this.isProcessing = false,
    this.isSuccess = false,
    this.error,
  });

  MembershipActivationState copyWith({
    bool? isProcessing,
    bool? isSuccess,
    String? error,
    bool clearError = false,
  }) {
    return MembershipActivationState(
      isProcessing: isProcessing ?? this.isProcessing,
      isSuccess: isSuccess ?? this.isSuccess,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MembershipActivationNotifier
    extends StateNotifier<MembershipActivationState> {
  final SupabaseClient _client;
  final Ref _ref;

  MembershipActivationNotifier(this._client, this._ref)
      : super(const MembershipActivationState());

  /// Activate a membership tier for the current user. Updates
  /// `membership_status` to 'active' and sets `membership_tier_id`.
  Future<bool> activateMembership(MembershipTier tier) async {
    if (state.isProcessing) return false;

    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      // ⚠️ CRITICAL FIX: Append .select() to verify rows were actually modified!
      final response = await _client.from('profiles').update({
        'membership_tier_id': tier.id,
        'membership_status': 'active',
        'membership_expires_at':
            DateTime.now().add(const Duration(days: 30)).toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId).select();

      if (response.isEmpty) {
        throw Exception('Update failed: 0 rows modified. Check Supabase RLS policies.');
      }

      // Force the profileStateProvider to fetch the updated profile row
      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return true;
    } catch (error) {
      debugPrint('[MembershipActivation] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return false;
    }
  }

  /// Cancels subscription at the end of the billing period.
  /// The member retains full VIP benefits until their current paid period expires.
  Future<bool> cancelSubscriptionAtPeriodEnd({
    required String reason,
    DateTime? expiresAt,
  }) async {
    if (state.isProcessing) return false;
    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      // 1. Mark status as 'cancelling' in database
      final repo = _ref.read(supabaseRepositoryProvider);
      await repo.cancelMembershipAtPeriodEnd(
        userId: userId,
        reason: reason,
        expiresAt: expiresAt,
      );

      // 2. Set Stripe subscription to cancel at period end
      try {
        await StripeService.cancelMembershipSubscription(
          userId: userId,
          cancelAtPeriodEnd: true,
          isCoolingOff: false,
        );
      } catch (stripeErr) {
        debugPrint(
            '[MembershipCancellation] Stripe cancel-at-period-end warning: $stripeErr');
      }

      // 3. Refresh profile state
      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return true;
    } catch (error) {
      debugPrint('[cancelSubscriptionAtPeriodEnd] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return false;
    }
  }

  /// Resumes an auto-renewing subscription that was scheduled for cancellation.
  Future<bool> resumeSubscription() async {
    if (state.isProcessing) return false;
    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      final repo = _ref.read(supabaseRepositoryProvider);
      await repo.resumeMembershipSubscription(userId: userId);

      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return true;
    } catch (error) {
      debugPrint('[resumeSubscription] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return false;
    }
  }

  /// Requests a statutory 14-day refund under UK Consumer Contracts Regulations.
  /// IMMEDIATELY revokes access and places account in restricted refund status state.
  Future<RefundTicket?> requestStatutoryRefund({
    required String reason,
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
  }) async {
    if (state.isProcessing) return null;
    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      final repo = _ref.read(supabaseRepositoryProvider);
      final ticket = await repo.requestStatutoryRefund(
        userId: userId,
        customerName: customerName,
        customerEmail: customerEmail,
        phoneNumber: phoneNumber,
        membershipTierId: membershipTierId,
        branchId: branchId,
        accountHolderName: accountHolderName,
        bankName: bankName,
        sortCode: sortCode,
        accountNumber: accountNumber,
        iban: iban,
        reason: reason,
      );

      // Stop recurring billing immediately on Stripe
      try {
        await StripeService.cancelMembershipSubscription(
          userId: userId,
          cancelAtPeriodEnd: false,
          isCoolingOff: true,
        );
      } catch (stripeErr) {
        debugPrint(
            '[requestStatutoryRefund] Stripe immediate cancel warning: $stripeErr');
      }

      // Refresh profile state — router will automatically restrict navigation
      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return ticket;
    } catch (error) {
      debugPrint('[requestStatutoryRefund] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return null;
    }
  }

  /// Dismisses a resolved refund (approved or rejected) and moves user to Lite tier.
  Future<bool> dismissResolvedRefund() async {
    if (state.isProcessing) return false;
    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      final repo = _ref.read(supabaseRepositoryProvider);
      await repo.dismissResolvedRefund(userId);

      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return true;
    } catch (error) {
      debugPrint('[dismissResolvedRefund] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return false;
    }
  }

  /// Legacy immediate cancellation method preserved for backwards compatibility.
  /// Membership ends NOW — no scheduled/period-end state.
  ///
  /// If [isCoolingOff] is true, lodges a refund ticket into the
  /// `subscription_cancellations` table for the admin portal with bank details.
  Future<StatutoryRefundClaim?> cancelMembership({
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
    if (state.isProcessing) return null;
    state = state.copyWith(isProcessing: true, clearError: true);

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('No authenticated user found.');
      }

      // 1. Cancel in database immediately & insert refund ticket if requested
      final repo = _ref.read(supabaseRepositoryProvider);
      final claim = await repo.cancelMembership(
        userId: userId,
        reason: reason,
        isCoolingOff: isCoolingOff,
        branchId: branchId,
        membershipTierId: membershipTierId,
        customerName: customerName,
        customerEmail: customerEmail,
        phoneNumber: phoneNumber,
        accountHolderName: accountHolderName,
        bankName: bankName,
        sortCode: sortCode,
        accountNumber: accountNumber,
        iban: iban,
      );

      // 2. Stop future Stripe recurring auto-renewals (safe — no money movement)
      try {
        await StripeService.cancelMembershipSubscription(
          userId: userId,
          cancelAtPeriodEnd: false,
          isCoolingOff: isCoolingOff,
        );
      } catch (stripeErr) {
        debugPrint('[MembershipCancellation] Stripe cancel warning: $stripeErr');
      }

      // 3. Refresh profile state so UI updates to Lite immediately
      await _ref.read(profileStateProvider.notifier).refreshProfile();

      state = state.copyWith(isProcessing: false, isSuccess: true);
      return claim;
    } catch (error) {
      debugPrint('[MembershipCancellation] ERROR: $error');
      state = state.copyWith(
        isProcessing: false,
        isSuccess: false,
        error: error.toString(),
      );
      return null;
    }
  }

  void reset() {
    state = const MembershipActivationState();
  }
}

final membershipActivationNotifierProvider = StateNotifierProvider<
    MembershipActivationNotifier, MembershipActivationState>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return MembershipActivationNotifier(client, ref);
});

/// Realtime stream of the latest refund ticket submitted by the current user.
final latestRefundTicketProvider =
    StreamProvider.autoDispose<RefundTicket?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(null);
  final repo = ref.watch(supabaseRepositoryProvider);
  return repo.watchLatestRefundTicket(user.id);
});
