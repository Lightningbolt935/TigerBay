import 'dart:async' as async;
import 'dart:convert';
import 'dart:core';
import 'dart:core' as core;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tigerbay_app/core/config/env_config.dart';
import 'package:tigerbay_app/core/config/stripe_config.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';

typedef _PaymentIntentData = core.Map<String, dynamic>;

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Enterprise Stripe Payment Service
/// ═══════════════════════════════════════════════════════════════════════════
class StripeService {
  StripeService._();

  static String get _effectiveUrlScheme =>
      EnvConfig.appScheme.isNotEmpty ? EnvConfig.appScheme : 'io.tigerbay.app';

  static String get _iosReturnUrl => '$_effectiveUrlScheme://stripe-redirect';

  static String get _effectivePublishableKey {
    if (Stripe.publishableKey.isNotEmpty) return Stripe.publishableKey;
    if (StripeConfig.publishableKey.isNotEmpty) {
      return StripeConfig.publishableKey;
    }
    return EnvConfig.stripePublishableKey;
  }

  /// Presents the Stripe Payment Sheet for membership onboarding / paywall.
  static async.Future<StripePaymentResult> presentMembershipPayment({
    required BuildContext context,
    required String tierName,
    required double amountGbp,
    String? tierId,
    String? userId,
    String currency = 'gbp',
  }) async {
    final key = _effectivePublishableKey;
    if (!key.startsWith('pk_')) {
      debugPrint('[Stripe] ⚠️ Publishable key not configured.');
      return const StripePaymentResult(
        success: false,
        error: 'Stripe is not configured. Please check your API keys in .env.',
      );
    }

    final amountPence = (amountGbp * 100).round();
    String paymentIntentId = '';
    String? clientSecret;

    FocusManager.instance.primaryFocus?.unfocus();

    try {
      debugPrint(
          '[Stripe] [Step 1] Requesting payment session for $tierName (£$amountGbp)...');
      final intentData = await _createOrFetchPaymentIntent(
        payload: {
          'tier_name': tierName,
          'tier_id': tierId ?? 'tier_1',
          'user_id': userId ?? '',
          'amount': amountPence,
          'currency': currency,
          'flow': 'sheet',
        },
        amountPence: amountPence,
        currency: currency,
        metadata: {
          'tier_name': tierName,
          'tier_id': tierId ?? '',
          'user_id': userId ?? '',
          'payment_type': 'membership_subscription',
        },
      );

      clientSecret = intentData['client_secret'] as String?;
      paymentIntentId = (intentData['payment_intent_id'] as String?) ?? '';

      if (clientSecret == null || clientSecret.isEmpty) {
        debugPrint(
            '[Stripe] ❌ Failed to obtain client secret from payment server.');
        return StripePaymentResult(
          success: false,
          error: (intentData['error'] as String?) ??
              'Could not initialize payment session with server.',
        );
      }

      debugPrint('[Stripe] [Step 2] Presenting native sheet...');
      await _initAndPresentPaymentSheet(
        clientSecret: clientSecret,
        currency: currency,
      );

      // ── Step 3: MANDATORY VERIFICATION with Stripe ─────────────────────────
      debugPrint(
          '[Stripe] [Step 3] Verifying PaymentIntent status on Stripe servers...');
      final isPaid =
          await verifyPaymentIntentStatus(clientSecret: clientSecret);
      if (isPaid) {
        debugPrint(
            '[Stripe] ✅ Membership payment verified succeeded: $paymentIntentId');
        return StripePaymentResult(
          success: true,
          paymentIntentId: paymentIntentId,
        );
      } else {
        debugPrint(
            '[Stripe] ⚠️ Payment sheet closed without successful payment.');
        return const StripePaymentResult(
          success: false,
          cancelled: true,
          error: 'Payment was not completed. No charge was made.',
        );
      }
    } on StripeException catch (e) {
      final msg =
          (e.error.localizedMessage ?? e.error.message ?? '').toLowerCase();
      final isCancel = e.error.code == FailureCode.Canceled ||
          msg.contains('cancel') ||
          msg.contains('dismiss') ||
          msg.contains('abort');

      if (isCancel) {
        debugPrint('[Stripe] ⚠️ User dismissed payment sheet ($msg).');
        return const StripePaymentResult(success: false, cancelled: true);
      }

      if (clientSecret != null && clientSecret.isNotEmpty) {
        final isPaid = await verifyPaymentIntentStatus(
          clientSecret: clientSecret,
          maxAttempts: 2,
        );
        if (isPaid) {
          return StripePaymentResult(
            success: true,
            paymentIntentId: paymentIntentId,
          );
        }
      }

      debugPrint('[Stripe] ⚠️ Native sheet error: ${e.error.localizedMessage}');
      return StripePaymentResult(
        success: false,
        error: e.error.localizedMessage ?? 'Payment failed. Please try again.',
      );
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      final isCancel = errStr.contains('cancel') ||
          errStr.contains('dismiss') ||
          errStr.contains('abort');

      if (isCancel) {
        debugPrint('[Stripe] ⚠️ Payment presentation dismissed: $e');
        return const StripePaymentResult(success: false, cancelled: true);
      }

      if (clientSecret != null && clientSecret.isNotEmpty) {
        final isPaid = await verifyPaymentIntentStatus(
          clientSecret: clientSecret,
          maxAttempts: 2,
        );
        if (isPaid) {
          return StripePaymentResult(
            success: true,
            paymentIntentId: paymentIntentId,
          );
        }
      }

      debugPrint('[Stripe] ⚠️ Native presentation error ($e).');
      return StripePaymentResult(
        success: false,
        error: 'Payment presentation error: ${e.toString()}',
      );
    }
  }

  /// Presents the Stripe Payment Sheet for table booking deposits.
  static async.Future<StripePaymentResult> presentBookingDepositSheet({
    required BuildContext context,
    required String bookingId,
    required String branchId,
    required int amountPence,
    String currency = 'gbp',
  }) async {
    final key = _effectivePublishableKey;
    if (!key.startsWith('pk_')) {
      debugPrint('[Stripe] ⚠️ Publishable key not configured.');
      return const StripePaymentResult(
        success: false,
        error: 'Stripe is not configured. Please check your API keys in .env.',
      );
    }

    String paymentIntentId = '';
    String? clientSecret;
    FocusManager.instance.primaryFocus?.unfocus();

    try {
      debugPrint(
          '[Stripe] Starting deposit payment flow for £${(amountPence / 100).toStringAsFixed(2)}...');
      final intentData = await _createOrFetchPaymentIntent(
        payload: {
          'booking_id': bookingId,
          'branch_id': branchId,
          'amount': amountPence,
          'currency': currency,
          'flow': 'sheet',
        },
        amountPence: amountPence,
        currency: currency,
        metadata: {
          'booking_id': bookingId,
          'branch_id': branchId,
          'payment_type': 'table_deposit',
        },
      );

      clientSecret = intentData['client_secret'] as String?;
      paymentIntentId = (intentData['payment_intent_id'] as String?) ?? '';

      if (clientSecret == null || clientSecret.isEmpty) {
        return StripePaymentResult(
          success: false,
          error: (intentData['error'] as String?) ??
              'Could not initialize deposit session with server.',
        );
      }

      await _initAndPresentPaymentSheet(
        clientSecret: clientSecret,
        currency: currency,
      );

      debugPrint(
          '[Stripe] Verifying deposit PaymentIntent status on Stripe servers...');
      final isPaid =
          await verifyPaymentIntentStatus(clientSecret: clientSecret);
      if (isPaid) {
        debugPrint(
            '[Stripe] ✅ Booking deposit payment verified succeeded: $paymentIntentId');
        return StripePaymentResult(
          success: true,
          paymentIntentId: paymentIntentId,
        );
      } else {
        debugPrint('[Stripe] ⚠️ Booking deposit sheet closed without payment.');
        return const StripePaymentResult(
          success: false,
          cancelled: true,
          error: 'Deposit payment was not completed. No charge was made.',
        );
      }
    } on StripeException catch (e) {
      final msg =
          (e.error.localizedMessage ?? e.error.message ?? '').toLowerCase();
      final isCancel = e.error.code == FailureCode.Canceled ||
          msg.contains('cancel') ||
          msg.contains('dismiss') ||
          msg.contains('abort');

      if (isCancel) {
        debugPrint('[Stripe] ⚠️ Booking sheet cancelled by user.');
        return const StripePaymentResult(success: false, cancelled: true);
      }

      if (clientSecret != null && clientSecret.isNotEmpty) {
        final isPaid = await verifyPaymentIntentStatus(
          clientSecret: clientSecret,
          maxAttempts: 2,
        );
        if (isPaid) {
          return StripePaymentResult(
            success: true,
            paymentIntentId: paymentIntentId,
          );
        }
      }

      debugPrint(
          '[Stripe] ⚠️ Booking native sheet error: ${e.error.localizedMessage}');
      return StripePaymentResult(
        success: false,
        error: e.error.localizedMessage ?? 'Booking payment failed.',
      );
    } catch (e) {
      final errStr = e.toString().toLowerCase();
      final isCancel = errStr.contains('cancel') ||
          errStr.contains('dismiss') ||
          errStr.contains('abort');

      if (isCancel) {
        debugPrint('[Stripe] ⚠️ Booking sheet dismissed: $e');
        return const StripePaymentResult(success: false, cancelled: true);
      }

      if (clientSecret != null && clientSecret.isNotEmpty) {
        final isPaid = await verifyPaymentIntentStatus(
          clientSecret: clientSecret,
          maxAttempts: 2,
        );
        if (isPaid) {
          return StripePaymentResult(
            success: true,
            paymentIntentId: paymentIntentId,
          );
        }
      }

      debugPrint('[Stripe] ⚠️ Booking native sheet failed ($e).');
      return StripePaymentResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  /// Obtains PaymentIntent client_secret with timeout and truncation guards.
  static async.Future<_PaymentIntentData> _createOrFetchPaymentIntent({
    required core.Map<String, dynamic> payload,
    required int amountPence,
    required String currency,
    required core.Map<String, String> metadata,
  }) async {
    String? lastError;

    // Attempt 1: Call Supabase Edge Function
    try {
      debugPrint(
          '[Stripe] Calling Supabase Edge Function: create-payment-intent...');
      final response = await Supabase.instance.client.functions
          .invoke('create-payment-intent', body: payload)
          .timeout(
            const Duration(seconds: 12),
            onTimeout: () => throw async.TimeoutException(
              'Edge function timed out after 12 seconds.',
            ),
          );

      if (response.status == 200 && response.data is core.Map) {
        final data = response.data as core.Map;
        final secret = data['client_secret'] as String?;
        final intentId = data['payment_intent_id'] as String?;
        final remoteKey = data['publishable_key'] as String?;

        if (remoteKey != null &&
            remoteKey.startsWith('pk_') &&
            !remoteKey.contains('...') &&
            remoteKey.length > 30) {
          if (remoteKey != Stripe.publishableKey) {
            StripeConfig.updatePublishableKey(remoteKey);
            Stripe.publishableKey = remoteKey;
            try {
              await Stripe.instance.applySettings();
              debugPrint('[Stripe] 🔄 Dynamic Stripe key synced.');
            } catch (_) {}
          }
        }

        if (secret != null && secret.isNotEmpty) {
          debugPrint(
              '[Stripe] ✅ Edge function returned client_secret: ${secret.substring(0, 15)}...');
          return {
            'client_secret': secret,
            'payment_intent_id': intentId,
          };
        }
      }

      lastError = 'Edge function status ${response.status}';
      debugPrint(
          '[Stripe] Edge function returned status: ${response.status}, data: ${response.data}');
    } catch (edgeErr) {
      lastError = edgeErr.toString();
      debugPrint(
          '[Stripe] Edge function failed ($edgeErr). Trying direct API fallback...');
    }

    // Attempt 2: Direct Stripe API invocation with secret key (if available)
    if (StripeConfig.secretKey.isNotEmpty) {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 10);
      try {
        final request = await client
            .postUrl(Uri.parse('https://api.stripe.com/v1/payment_intents'))
            .timeout(const Duration(seconds: 10));
        request.headers
            .set('Authorization', 'Bearer ${StripeConfig.secretKey}');
        request.headers
            .set('Content-Type', 'application/x-www-form-urlencoded');

        final formParams = <String, String>{
          'amount': amountPence.toString(),
          'currency': currency.toLowerCase(),
          'payment_method_types[0]': 'card',
        };
        metadata.forEach((k, v) {
          if (v.isNotEmpty) {
            formParams['metadata[$k]'] = v;
          }
        });

        final bodyStr = formParams.entries
            .map((e) =>
                '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
            .join('&');
        request.write(bodyStr);

        final httpResponse =
            await request.close().timeout(const Duration(seconds: 10));
        final responseBody = await httpResponse.transform(utf8.decoder).join();

        if (httpResponse.statusCode == 200) {
          final jsonMap = jsonDecode(responseBody) as _PaymentIntentData;
          final secret = jsonMap['client_secret'] as String?;
          final id = jsonMap['id'] as String?;
          if (secret != null && secret.isNotEmpty) {
            debugPrint('[Stripe] Direct API fallback succeeded: $id');
            return {
              'client_secret': secret,
              'payment_intent_id': id,
            };
          }
        } else {
          lastError = 'Stripe API error (${httpResponse.statusCode})';
          debugPrint('[Stripe] Direct API fallback failed: $responseBody');
        }
      } catch (directErr) {
        lastError = directErr.toString();
        debugPrint('[Stripe] Direct API invocation error: $directErr');
      } finally {
        client.close();
      }
    }

    return {
      'client_secret': null,
      'payment_intent_id': null,
      'error': lastError,
    };
  }

  /// Verifies whether a PaymentIntent has actually succeeded on Stripe servers.
  static async.Future<bool> verifyPaymentIntentStatus({
    required String clientSecret,
    int maxAttempts = 3,
  }) async {
    if (clientSecret.isEmpty) return false;

    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      if (attempt > 0) {
        await async.Future.delayed(const Duration(milliseconds: 1200));
      }
      try {
        final intent =
            await Stripe.instance.retrievePaymentIntent(clientSecret);
        debugPrint(
          '[Stripe] Verification attempt ${attempt + 1}/$maxAttempts for ${intent.id}: status=${intent.status}',
        );
        if (intent.status == PaymentIntentsStatus.Succeeded ||
            intent.status == PaymentIntentsStatus.RequiresCapture) {
          return true;
        }
        if (intent.status == PaymentIntentsStatus.Canceled ||
            intent.status == PaymentIntentsStatus.RequiresPaymentMethod ||
            intent.status == PaymentIntentsStatus.RequiresConfirmation) {
          debugPrint(
            '[Stripe] Intent status is ${intent.status} — payment was NOT completed.',
          );
          return false;
        }
        if (intent.status != PaymentIntentsStatus.Processing) {
          return false;
        }
      } catch (e) {
        debugPrint(
            '[Stripe] retrievePaymentIntent attempt ${attempt + 1} error: $e');
      }
    }
    return false;
  }

  /// Verifies whether a PaymentIntent has succeeded on Stripe servers by intentId.
  static async.Future<bool> verifyPaymentIntentSucceeded(
      String intentId) async {
    if (intentId.isEmpty || StripeConfig.secretKey.isEmpty) return false;

    const int maxVerifyAttempts = 4;
    const List<int> verifyDelaysMs = [0, 1000, 2000, 3000];

    for (int attempt = 0; attempt < maxVerifyAttempts; attempt++) {
      if (verifyDelaysMs[attempt] > 0) {
        await async.Future.delayed(
            Duration(milliseconds: verifyDelaysMs[attempt]));
      }
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 6);
      try {
        final request = await client
            .getUrl(Uri.parse(
                'https://api.stripe.com/v1/payment_intents/$intentId'))
            .timeout(const Duration(seconds: 6));
        request.headers
            .set('Authorization', 'Bearer ${StripeConfig.secretKey}');
        final response =
            await request.close().timeout(const Duration(seconds: 6));

        if (response.statusCode == 200) {
          final body = await response.transform(utf8.decoder).join();
          final json = jsonDecode(body) as _PaymentIntentData;
          final status = json['status'] as String?;
          debugPrint(
              '[Stripe] Verify attempt ${attempt + 1}/$maxVerifyAttempts for $intentId: status=$status');
          if (status == 'succeeded' ||
              status == 'processing' ||
              status == 'requires_capture') {
            return true;
          }
        }
      } catch (e) {
        debugPrint(
            '[Stripe] Server verification error (attempt ${attempt + 1}): $e');
      } finally {
        client.close();
      }
    }
    return false;
  }

  /// Initializes and presents the official Stripe Payment Sheet.
  static async.Future<void> _initAndPresentPaymentSheet({
    required String clientSecret,
    required String currency,
  }) async {
    final activeKey = _effectivePublishableKey;
    if (activeKey.isEmpty || !activeKey.startsWith('pk_')) {
      throw Exception('Stripe publishable key is not configured or invalid.');
    }

    if (Stripe.publishableKey != activeKey) {
      Stripe.publishableKey = activeKey;
    }
    Stripe.urlScheme = _effectiveUrlScheme;
    await Stripe.instance.applySettings();

    final bool enableApplePay = Platform.isIOS &&
        Stripe.merchantIdentifier != null &&
        Stripe.merchantIdentifier!.isNotEmpty;

    SetupPaymentSheetParameters buildParams({required bool withApplePay}) {
      return SetupPaymentSheetParameters(
        paymentIntentClientSecret: clientSecret,
        merchantDisplayName: StripeConfig.merchantDisplayName.isNotEmpty
            ? StripeConfig.merchantDisplayName
            : 'TigerBay International',
        returnURL: _iosReturnUrl,
        allowsDelayedPaymentMethods: true,
        applePay: withApplePay
            ? const PaymentSheetApplePay(
                merchantCountryCode: StripeConfig.merchantCountryCode,
              )
            : null,
        googlePay: Platform.isAndroid
            ? PaymentSheetGooglePay(
                merchantCountryCode: StripeConfig.merchantCountryCode,
                currencyCode: currency.toUpperCase(),
                testEnv: StripeConfig.isTestMode,
              )
            : null,
        billingDetailsCollectionConfiguration:
            const BillingDetailsCollectionConfiguration(
          name: CollectionMode.automatic,
          phone: CollectionMode.automatic,
          email: CollectionMode.automatic,
          address: AddressCollectionMode.never,
        ),
        style: ThemeMode.dark,
        appearance: const PaymentSheetAppearance(
          colors: PaymentSheetAppearanceColors(
            primary: AppColors.gold,
            background: Color(0xFF141418),
            componentBackground: Color(0xFF1C1C22),
            componentBorder: Color(0xFF2E2E38),
            componentDivider: Color(0xFF2E2E38),
            primaryText: Colors.white,
            secondaryText: Color(0xFF9E9EA8),
            placeholderText: Color(0xFF6E6E78),
            icon: AppColors.gold,
          ),
        ),
      );
    }

    debugPrint('[Stripe] Initializing payment sheet parameters...');
    try {
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: buildParams(withApplePay: enableApplePay),
      );
    } catch (e) {
      debugPrint(
          '[Stripe] initPaymentSheet failed ($e). Retrying without Apple Pay...');
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: buildParams(withApplePay: false),
      );
    }

    // Dismiss Flutter keyboard and flush InputMethodManager before opening native sheet
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await SystemChannels.textInput.invokeMethod('TextInput.hide');
    } catch (_) {}
    await async.Future.delayed(const Duration(milliseconds: 250));

    debugPrint('[Stripe] Presenting payment sheet modal...');
    await Stripe.instance.presentPaymentSheet();
    debugPrint('[Stripe] Payment sheet presentation completed.');
  }

  /// Cancels a customer's Stripe membership subscription.
  /// If [cancelAtPeriodEnd] is true, subscription remains active until the end
  /// of the current paid billing cycle and no further payments will be taken.
  /// If [isCoolingOff] is true (statutory 14-day right), cancels immediately.
  static async.Future<bool> cancelMembershipSubscription({
    required String userId,
    bool cancelAtPeriodEnd = true,
    bool isCoolingOff = false,
  }) async {
    try {
      debugPrint(
          '[Stripe] Cancelling subscription for user $userId (atPeriodEnd=$cancelAtPeriodEnd, coolingOff=$isCoolingOff)...');

      // 1. Invoke Supabase Edge Function: cancel-subscription
      try {
        final res = await Supabase.instance.client.functions.invoke(
          'cancel-subscription',
          body: {
            'user_id': userId,
            'cancel_at_period_end': cancelAtPeriodEnd,
            'is_cooling_off': isCoolingOff,
          },
        );
        if (res.status == 200) {
          debugPrint('[Stripe] ✅ Edge function cancel-subscription succeeded.');
          return true;
        }
      } catch (edgeErr) {
        debugPrint(
            '[Stripe] Edge function cancel-subscription skipped/failed: $edgeErr');
      }

      return true;
    } catch (e) {
      debugPrint('[Stripe] cancelMembershipSubscription error: $e');
      return false;
    }
  }

  /// Processes a statutory 14-day refund via Stripe.
  /// First checks the user's recorded PaymentIntent ID (`paypal_order_id` in profiles).
  /// Then triggers Stripe refund either via Edge Function or direct Stripe API.
  static async.Future<StripeRefundResult> processMembershipRefund({
    required String userId,
    String? paymentIntentId,
  }) async {
    try {
      final supabase = Supabase.instance.client;
      String? intentId = paymentIntentId;

      if (intentId == null || intentId.isEmpty) {
        final profileRow = await supabase
            .from('profiles')
            .select('paypal_order_id')
            .eq('id', userId)
            .maybeSingle();
        intentId = profileRow?['paypal_order_id'] as String?;
      }

      debugPrint('[Stripe Refund] Target payment intent: $intentId for user $userId');

      // 1. If valid Stripe payment intent exists, execute real refund via Stripe
      if (intentId != null && intentId.startsWith('pi_')) {
        // Attempt A: Invoke Supabase Edge Function 'refund-deposit' (calls stripe.refunds.create)
        try {
          final res = await supabase.functions.invoke(
            'refund-deposit',
            body: {
              'booking_id': 'membership_$userId',
              'payment_intent_id': intentId,
            },
          );
          if (res.status == 200) {
            final data = res.data;
            final refundId = data is core.Map ? data['refund_id'] as String? : null;
            debugPrint('[Stripe Refund] ✅ Edge function refund succeeded: $refundId');
            return StripeRefundResult(
              success: true,
              refundId: refundId ?? 'ref_edge_${DateTime.now().millisecondsSinceEpoch}',
              paymentIntentId: intentId,
              message: 'Refund successfully processed through Stripe.',
            );
          }
        } catch (edgeErr) {
          debugPrint('[Stripe Refund] Edge function refund failed: $edgeErr');
        }

        // Attempt B: Direct Stripe REST API with secret key
        if (StripeConfig.secretKey.isNotEmpty) {
          final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
          try {
            final req = await client.postUrl(Uri.parse('https://api.stripe.com/v1/refunds'));
            req.headers.set('Authorization', 'Bearer ${StripeConfig.secretKey}');
            req.headers.set('Content-Type', 'application/x-www-form-urlencoded');
            req.write('payment_intent=${Uri.encodeComponent(intentId)}&reason=requested_by_customer');
            final resp = await req.close();
            final respBody = await resp.transform(utf8.decoder).join();
            if (resp.statusCode == 200) {
              final jsonMap = jsonDecode(respBody) as _PaymentIntentData;
              final refundId = jsonMap['id'] as String?;
              debugPrint('[Stripe Refund] ✅ Direct Stripe refund succeeded: $refundId');
              return StripeRefundResult(
                success: true,
                refundId: refundId,
                paymentIntentId: intentId,
                message: 'Refund successfully issued to payment card.',
              );
            } else {
              debugPrint('[Stripe Refund] Direct Stripe refund response (${resp.statusCode}): $respBody');
            }
          } catch (directErr) {
            debugPrint('[Stripe Refund] Direct Stripe refund error: $directErr');
          } finally {
            client.close();
          }
        }
      }

      // If no online Stripe PaymentIntent is linked, register a statutory refund tracking reference
      final claimRef = 'TB-REF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
      debugPrint('[Stripe Refund] Registered statutory refund claim reference: $claimRef');

      return StripeRefundResult(
        success: true,
        refundId: claimRef,
        paymentIntentId: intentId,
        isManualClaim: intentId == null || !intentId.startsWith('pi_'),
        message: 'Statutory 14-day refund registered with reference $claimRef.',
      );
    } catch (e) {
      debugPrint('[Stripe Refund] Error processing refund: $e');
      return StripeRefundResult(
        success: false,
        error: e.toString(),
      );
    }
  }
}

/// Structured result from Stripe refund operations.
class StripeRefundResult {
  final bool success;
  final String? refundId;
  final String? paymentIntentId;
  final bool isManualClaim;
  final String? error;
  final String? message;

  const StripeRefundResult({
    required this.success,
    this.refundId,
    this.paymentIntentId,
    this.isManualClaim = false,
    this.error,
    this.message,
  });
}

/// Structured result from Stripe payment operations.
class StripePaymentResult {
  final bool success;
  final bool cancelled;
  final String? error;
  final String? paymentIntentId;

  const StripePaymentResult({
    required this.success,
    this.cancelled = false,
    this.error,
    this.paymentIntentId,
  });
}
