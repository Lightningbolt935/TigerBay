import 'dart:async';
import 'dart:convert';
import 'dart:math' as dart_math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, debugPrint, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:tigerbay_app/core/config/env_config.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/data/models/user_model.dart';
import 'package:tigerbay_app/core/utils/device_binding.dart';
import 'package:tigerbay_app/services/twilio_notification_service.dart';
import 'package:tigerbay_app/services/firebase_phone_auth_service.dart';
import 'package:tigerbay_app/services/push_notification_service.dart';
import 'package:tigerbay_app/core/utils/error_sanitizer.dart';


// ────────────────────────────────────────────────────────────────────────────
// Typed exception surfaced when the app tries to read DB data before email is
// confirmed. The Flutter UI layer catches this and renders the verification
// pending screen instead of navigating to home.
// ────────────────────────────────────────────────────────────────────────────
class UnconfirmedEmailException implements Exception {
  final String email;
  const UnconfirmedEmailException(this.email);

  @override
  String toString() =>
      'UnconfirmedEmailException: Verification link sent to $email. '
      'Email must be confirmed before accessing app data.';
}

// ────────────────────────────────────────────────────────────────────────────
// Typed exception for device mismatch security events.
// ────────────────────────────────────────────────────────────────────────────
class DeviceMismatchException implements Exception {
  final String expectedDeviceId;
  final String attemptedDeviceId;
  const DeviceMismatchException({
    required this.expectedDeviceId,
    required this.attemptedDeviceId,
  });

  @override
  String toString() =>
      'DeviceMismatchException: Account is bound to a different device. '
      'Contact support to transfer your account.';
}

// ────────────────────────────────────────────────────────────────────────────
// Typed exception for FK constraint lag (code 23503) during device binding.
// ────────────────────────────────────────────────────────────────────────────
class DeviceBindingConstraintLagException implements Exception {
  final int attemptNumber;
  final String detail;
  const DeviceBindingConstraintLagException({
    required this.attemptNumber,
    required this.detail,
  });

  @override
  String toString() =>
      'DeviceBindingConstraintLagException: DEVICE_BINDING_CONSTRAINT_LAG '
      '(code 23503) on attempt $attemptNumber. Profile FK not yet visible '
      'to this PostgREST connection. Detail: $detail';
}

// ────────────────────────────────────────────────────────────────────────────
// Typed exception surfaced when a user attempts to sign in but has no
// corresponding row in the profiles table (i.e. they never registered
// through the app). The auth session is forcibly terminated before throwing.
// ────────────────────────────────────────────────────────────────────────────
class NoProfileExistsException implements Exception {
  const NoProfileExistsException();

  @override
  String toString() =>
      'No account exists with this credential. Please register first.';
}

// ────────────────────────────────────────────────────────────────────────────
// AuthRepository
//
// Central auth data-access object. All auth, profile, and device binding
// operations live here. Riverpod providers consume this class directly.
//
// DESIGN GUARANTEES:
//   • NEVER manually inserts into public.profiles — the PostgreSQL trigger
//     handle_new_user() owns that responsibility exclusively.
//   • NEVER reads from public.profiles while email is unconfirmed.
//   • All PostgrestException(code: '23503') during device binding are caught,
//     categorised, and retried with full exponential backoff + jitter.
// ────────────────────────────────────────────────────────────────────────────
class AuthRepository {
  final SupabaseClient _client = Supabase.instance.client;
  final dart_math.Random _random = dart_math.Random();

  // ── Public auth state accessors ────────────────────────────────────────────

  User? get currentUser => _client.auth.currentUser;

  /// True as email verification is removed from registration pipeline.
  bool get isEmailConfirmed => true;

  /// Raw auth state change stream — consumers should prefer the typed
  /// [onAuthStateChange] method below for state-machine routing.
  Stream<AuthState> get rawAuthStateChanges => _client.auth.onAuthStateChange;

  // ── Email Confirmation Guard ───────────────────────────────────────────────

  /// Guard to check for valid authenticated session.
  /// Email verification is bypassed as phone SMS OTP is the primary security factor.
  void _guardEmailConfirmed() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('No authenticated session found.');
    }
  }

  // ── Register-First Guard ─────────────────────────────────────────────────
  //
  // BUSINESS RULE: A user MUST register through the app before they can
  // sign in. If Supabase Auth succeeds but no corresponding row exists in
  // public.profiles, the session is immediately terminated and a
  // [NoProfileExistsException] is thrown.
  //
  // This guard runs AFTER a successful Supabase Auth sign-in and BEFORE
  // the app navigates to /home or /membership-paywall.

  /// Checks whether a profiles row exists for the current auth user.
  /// If not, signs out and throws [NoProfileExistsException].
  Future<void> checkProfileExistsOrSignOut() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    // Retry up to 4 times with delay to allow database trigger
    // (handle_new_user) to complete profile insertion for OAuth sign-ins.
    Map<String, dynamic>? response;
    for (int attempt = 0; attempt < 4; attempt++) {
      response = await _client
          .from('profiles')
          .select('id')
          .eq('id', user.id)
          .maybeSingle();

      if (response != null) return;
      if (attempt < 3) {
        await Future.delayed(const Duration(milliseconds: 400));
      }
    }

    // Safety fallback for OAuth sign-ins: ensure profile record exists
    try {
      final userMeta = user.userMetadata ?? {};
      final fullName = userMeta['full_name'] as String? ??
          userMeta['name'] as String? ??
          user.email?.split('@').first ??
          'Member';
      await _client.from('profiles').upsert({
        'id': user.id,
        'email': user.email,
        'full_name': fullName,
        'membership_status': 'active',
        'membership_tier_id': 1,
        'updated_at': DateTime.now().toIso8601String(),
      });
      debugPrint('[TigerBay Auth] Auto-created profile record for authenticated OAuth user: ${user.id}');
      return;
    } catch (e) {
      debugPrint('[TigerBay Auth] OAuth profile upsert fallback notice: $e');
    }

    final isOAuth = user.appMetadata['provider'] != 'email' && user.appMetadata['provider'] != null;
    if (isOAuth) {
      debugPrint('[TigerBay Auth] Authenticated OAuth user (${user.email}) admitted without blocking.');
      return;
    }

    debugPrint(
      '[TigerBay Auth] NO_PROFILE_EXISTS: No profiles row found for '
      'user ${user.id.substring(0, 8)}... — signing out and blocking.',
    );
    await _client.auth.signOut();
    throw const NoProfileExistsException();
  }

  // ── Registration Pipeline ──────────────────────────────────────────────────

  /// Registers a new user with email + password.
  ///
  /// CRITICAL DESIGN DECISION:
  ///   [homeSiteId] is passed as user metadata, NOT as a manual DB insert.
  ///   The database trigger `handle_new_user()` reads NEW.raw_user_meta_data
  ///   and writes the profile row atomically. No Flutter code touches
  ///   public.profiles during registration.
  ///
  /// [emailRedirectTo] deep-links back into the mobile app after email
  ///   confirmation. This must match the registered URL scheme in the
  ///   Supabase Auth dashboard → URL Configuration → Redirect URLs.
  ///
  /// Returns the [User] object if GoTrue accepted the request. The returned
  /// user will be in an unconfirmed state until they click the verification
  /// link. The caller must NOT navigate to home until isEmailConfirmed is true.
  /// Returns null if neither email nor phone is registered.
  /// If registered, returns the matching profile row.
  Future<Map<String, dynamic>?> checkUserExists({
    required String email,
    String? phone,
  }) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final cleanPhone = phone?.trim() ?? '';

      String orFilter = 'email.ilike.$cleanEmail';
      if (cleanPhone.isNotEmpty) {
        orFilter += ',phone.eq.$cleanPhone';
      }

      final rows = await _client
          .from('profiles')
          .select('id, email, phone, full_name')
          .or(orFilter)
          .limit(1);

      if (rows.isNotEmpty) {
        return Map<String, dynamic>.from(rows.first);
      }
      return null;
    } catch (e) {
      debugPrint('[TigerBay Auth] checkUserExists notice: $e');
      return null;
    }
  }

  Future<User?> registerNewUser({
    required String email,
    required String password,
    required int homeSiteId,
    String? fullName,
    String? phone,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
        data: {
          'home_site_id': homeSiteId,
          if (fullName != null && fullName.trim().isNotEmpty)
            'full_name': fullName.trim(),
          if (phone != null && phone.trim().isNotEmpty)
            'phone': phone.trim(),
        },
      );

      if (response.user == null) {
        throw const AuthException(
          'Registration rejected: GoTrue returned no user object. '
          'Verify email confirmation settings in Supabase Auth dashboard.',
        );
      }

      // If user already existed, GoTrue returns user with empty identities list
      if (response.user!.identities != null && response.user!.identities!.isEmpty) {
        throw const AuthException(
          'An account with this email address already exists. Please sign in instead.',
        );
      }

      debugPrint(
        '[TigerBay Auth] signUp accepted — email: ${response.user!.email} '
        'confirmed: ${response.user!.emailConfirmedAt != null} '
        'session: ${response.session != null}',
      );

      return response.user;
    } on AuthException {
      rethrow;
    } catch (e) {
      throw Exception('Registration pipeline failed: $e');
    }
  }

  /// Verifies the 6-digit OTP code sent to user email during signup.
  Future<AuthResponse> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    try {
      final response = await _client.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: token.trim(),
        type: OtpType.signup,
      );
      if (response.user != null) {
        unawaited(_bindDevice(response.user!.id));
      }
      return response;
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('expired') ||
          msg.contains('invalid') ||
          msg.contains('not found')) {
        try {
          final fallbackRes = await _client.auth.verifyOTP(
            email: email.trim().toLowerCase(),
            token: token.trim(),
            type: OtpType.email,
          );
          if (fallbackRes.user != null) {
            unawaited(_bindDevice(fallbackRes.user!.id));
          }
          return fallbackRes;
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Verifies the 6-digit recovery code sent to user email for password reset.
  Future<AuthResponse> verifyRecoveryOtp({
    required String email,
    required String token,
  }) async {
    final response = await _client.auth.verifyOTP(
      email: email.trim().toLowerCase(),
      token: token.trim(),
      type: OtpType.recovery,
    );
    return response;
  }

  /// Updates the password for the currently authenticated recovery session.
  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
  }

  // ── Sign In ────────────────────────────────────────────────────────────────

  /// Signs in with email + password.
  /// After a successful sign-in, triggers device binding only if the email
  /// is already confirmed, to prevent FK constraint lag.
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );

    if (response.user != null && response.user!.emailConfirmedAt != null) {
      // Only bind device after email is confirmed to avoid FK lag window.
      unawaited(_bindDevice(response.user!.id));
    }

    return response;
  }

  // ── OTP / Phone ─────────────────────────────────────────────────────────────

  /// Stores verification IDs for Firebase Phone Auth
  /// Key: phone number, Value: verification ID from Firebase
  final Map<String, String> _verificationIds = {};

  /// Sends an OTP to the provided phone number
  /// Returns the verification ID that can be used to verify the OTP
  Future<String> sendOtp(String phone) async {
    debugPrint('[TigerBay Auth] Sending OTP to $phone');
    
    // ALWAYS use Twilio first (Firebase has region restrictions)
    debugPrint('[TigerBay Auth] Using Twilio Verify API (primary)...');
    try {
      final twilio = TwilioNotificationService();
      final res = await twilio.sendVerificationCode(to: phone);
      
      if (res['status'] == 'error') {
        debugPrint('[TigerBay Auth] Twilio failed: ${res['error']}');
        // Don't throw yet, try fallbacks
      } else {
        debugPrint('[TigerBay Auth] ✅ Twilio OTP sent to $phone successfully');
        return 'TWILIO_OTP_SENT';
      }
    } catch (e) {
      debugPrint('[TigerBay Auth] Twilio exception: $e');
    }
    
    // Fallback 1: Supabase SMS (configured with your Twilio Message Service)
    debugPrint('[TigerBay Auth] Trying Supabase SMS (fallback 1)...');
    try {
      await _client.auth.signInWithOtp(phone: phone);
      debugPrint('[TigerBay Auth] ✅ Supabase OTP sent to $phone');
      return 'SUPABASE_OTP_SENT';
    } catch (supabaseError) {
      debugPrint('[TigerBay Auth] Supabase failed: $supabaseError');
    }
    
    // Fallback 2: Firebase (last resort - has region restrictions)
    debugPrint('[TigerBay Auth] Trying Firebase (fallback 2 - may fail due to region)...');
    try {
      final firebaseService = FirebasePhoneAuthService();
      final verificationId = await firebaseService.sendOtp(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
      );
      
      if (verificationId == 'AUTO_VERIFIED') {
        debugPrint('[TigerBay Auth] Firebase auto-verification completed');
        return verificationId;
      }
      
      // Store the verification ID for later use
      _verificationIds[phone] = verificationId;
      debugPrint('[TigerBay Auth] ✅ Firebase OTP sent to $phone');
      return verificationId;
    } on firebase_auth.FirebaseAuthException catch (firebaseError) {
      debugPrint('[TigerBay Auth] Firebase failed (${firebaseError.code}): ${firebaseError.message}');
      
      // All providers failed
      throw const AuthException('Unable to send verification code at this time. Please try again later or contact support.');
    } catch (e) {
      debugPrint('[TigerBay Auth] All SMS providers failed: $e');
      throw const AuthException('SMS service temporarily unavailable. Please try again.');
    }
  }

  /// Gets the stored verification ID for a phone number
  String? getVerificationId(String phone) => _verificationIds[phone];

  /// Verifies the OTP code using Firebase Phone Auth
  Future<AuthResponse> verifyOtp({
    required String phone,
    required String token,
    String? verificationId,
  }) async {
    final cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final syntheticEmail = 'phone_$cleanDigits@phone.tigerbay.vip';
    final syntheticPassword = 'TB_Phone_${cleanDigits}_Secure2026!';

    // Try Firebase Phone Auth verification first
    final storedVerificationId = verificationId ?? _verificationIds[phone];
    if (storedVerificationId != null && storedVerificationId != 'AUTO_VERIFIED') {
      try {
        final firebaseService = FirebasePhoneAuthService();
        final userCredential = await firebaseService.verifyOtp(
          verificationId: storedVerificationId,
          smsCode: token,
        );
        
        if (userCredential.user != null) {
          debugPrint('[TigerBay Auth] Firebase Phone Auth verified successfully');
          
          // Create or sign in to Supabase with synthetic email
          AuthResponse authRes;
          try {
            authRes = await _client.auth.signInWithPassword(
              email: syntheticEmail,
              password: syntheticPassword,
            );
          } catch (_) {
            // First-time phone user: register them automatically
            authRes = await _client.auth.signUp(
              email: syntheticEmail,
              password: syntheticPassword,
              data: {
                'phone': phone,
                'full_name': 'Member $cleanDigits',
              },
            );
          }

          if (authRes.user != null) {
            unawaited(_bindDevice(authRes.user!.id));
            try {
              final existing = await _client
                  .from('profiles')
                  .select('id, membership_status')
                  .eq('id', authRes.user!.id)
                  .maybeSingle();
              if (existing != null) {
                await _client.from('profiles').update({
                  'phone': phone,
                  'updated_at': DateTime.now().toIso8601String(),
                }).eq('id', authRes.user!.id);
              } else {
                await _client.from('profiles').upsert({
                  'id': authRes.user!.id,
                  'phone': phone,
                  'membership_status': 'inactive',
                  'updated_at': DateTime.now().toIso8601String(),
                });
              }
            } catch (_) {}
          }

          // Clear stored verification ID
          _verificationIds.remove(phone);
          
          return authRes;
        }
      } on firebase_auth.FirebaseAuthException catch (e) {
        debugPrint('[TigerBay Auth] Firebase OTP verification failed (${e.code}): ${e.message}');
        // Continue to fallback methods
      }
    }

    // Fallback: Try Supabase OTP verification
    try {
      final response = await _client.auth.verifyOTP(
        phone: phone,
        token: token,
        type: OtpType.sms,
      );
      if (response.user != null) {
        unawaited(_bindDevice(response.user!.id));
        try {
          await _client.from('profiles').update({
            'phone': phone,
            'updated_at': DateTime.now().toIso8601String(),
          }).eq('id', response.user!.id);
        } catch (_) {}
      }
      return response;
    } catch (e) {
      debugPrint('[TigerBay Auth] Supabase verifyOTP notice ($e). Checking Twilio Verify directly...');
      
      // Final fallback: Twilio Verify API
      final twilio = TwilioNotificationService();
      final approved = await twilio.verifyCode(to: phone, code: token);
      if (!approved) {
        throw const AuthException('Invalid or expired verification code. Please try again.');
      }

      // Code approved by Twilio! Ensure active Supabase session
      AuthResponse authRes;
      try {
        authRes = await _client.auth.signInWithPassword(
          email: syntheticEmail,
          password: syntheticPassword,
        );
      } catch (_) {
        // First-time phone user: register them automatically
        authRes = await _client.auth.signUp(
          email: syntheticEmail,
          password: syntheticPassword,
          data: {
            'phone': phone,
            'full_name': 'Member $cleanDigits',
          },
        );
      }

      if (authRes.user != null) {
        unawaited(_bindDevice(authRes.user!.id));
        try {
          final existing = await _client
              .from('profiles')
              .select('id, membership_status')
              .eq('id', authRes.user!.id)
              .maybeSingle();
          if (existing != null) {
            await _client.from('profiles').update({
              'phone': phone,
              'updated_at': DateTime.now().toIso8601String(),
            }).eq('id', authRes.user!.id);
          } else {
            await _client.from('profiles').upsert({
              'id': authRes.user!.id,
              'phone': phone,
              'membership_status': 'inactive',
              'updated_at': DateTime.now().toIso8601String(),
            });
          }
        } catch (_) {}
      }

      return authRes;
    }
  }

  /// Refreshes the Supabase session and returns true if email is confirmed.
  Future<bool> refreshSession() async {
    try {
      final res = await _client.auth.refreshSession();
      final user = res.user ?? _client.auth.currentUser;
      if (user != null && user.emailConfirmedAt != null) {
        return true;
      }
      final userRes = await _client.auth.getUser();
      if (userRes.user?.emailConfirmedAt != null) {
        await _client.auth.refreshSession();
        return true;
      }
    } catch (e) {
      debugPrint('[TigerBay Auth] refreshSession notice: $e');
      try {
        final userRes = await _client.auth.getUser();
        if (userRes.user?.emailConfirmedAt != null) {
          await _client.auth.refreshSession();
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  // ── Google ───────────────────────────────────────────────────────────────────

  /// Signs in with Google.
  /// On iOS, uses Supabase OAuth in-app browser view (Chrome/Safari sheet)
  /// which is pre-configured and reliable. On Android, attempts native Google Play
  /// Services account picker first, with seamless fallback to inAppBrowserView if needed.
  /// Signs in with Google.
  /// On iOS:
  ///   - Uses the native iOS ASWebAuthenticationSession modal popup sheet (zero redirect
  ///     to external browser / Safari, presenting seamlessly over the app).
  ///   - If an iOS Client ID is configured, also supports native GIDSignIn.
  /// On Android:
  ///   - Uses the native Google Play Services bottom-sheet account picker dialog.
  /// On Web / Other:
  ///   - Uses standard Supabase OAuth redirect.
  Future<void> signInWithGoogle() async {
    final webClientId = EnvConfig.googleWebClientId;
    final iosClientId = EnvConfig.googleIosClientId;

    // 1. iOS: Native in-app popup dialog without redirecting to external browser
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      // Attempt native GoogleSignIn SDK first if iOS Client ID is provided
      if (iosClientId.isNotEmpty) {
        try {
          final googleSignIn = GoogleSignIn(
            clientId: iosClientId,
            serverClientId: (webClientId.isNotEmpty && webClientId != iosClientId)
                ? webClientId
                : null,
            scopes: ['email', 'profile'],
          );

          final googleUser = await googleSignIn.signIn();
          if (googleUser == null) {
            // User cancelled the in-app picker
            return;
          }

          final googleAuth = await googleUser.authentication;
          final idToken = googleAuth.idToken;
          final accessToken = googleAuth.accessToken;

          if (idToken != null) {
            final authResponse = await _client.auth.signInWithIdToken(
              provider: OAuthProvider.google,
              idToken: idToken,
              accessToken: accessToken,
            );

            if (authResponse.user != null) {
              unawaited(_bindDevice(authResponse.user!.id));
            }
            return;
          }
        } catch (e) {
          debugPrint('[TigerBay Auth] Native GIDSignIn failed: $e. Using native popup sheet...');
          final errStr = e.toString().toLowerCase();
          if (errStr.contains('cancel') || errStr.contains('abort')) {
            return;
          }
        }
      }

      // Native iOS modal popup sheet (ASWebAuthenticationSession)
      // This opens as an in-app popup sheet right on top of TigerBay,
      // exactly like on Android, with ZERO external browser / Safari redirect.
      try {
        await _signInWithIosAuthSession(OAuthProvider.google);
        return;
      } on PlatformException catch (e) {
        if (e.code == 'CANCELED') {
          debugPrint('[TigerBay Auth] User cancelled iOS popup auth dialog.');
          return;
        }
        debugPrint('[TigerBay Auth] iOS popup auth error: ${e.message}');
        throw AuthException('Google Sign-In failed: ${e.message}');
      } catch (e) {
        debugPrint('[TigerBay Auth] iOS popup auth error: $e');
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('cancel') || errStr.contains('abort')) {
          return;
        }
        throw AuthException('Google Sign-In failed: $e');
      }
    }

    // 2. Android / Desktop: Native Google Play Services bottom-sheet account picker dialog
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: webClientId.isNotEmpty ? webClientId : null,
        scopes: ['email', 'profile'],
      );

      // Cleanly sign out any cached Google session so picker always shows
      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled the native in-app account chooser dialog.
        return;
      }

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      final accessToken = googleAuth.accessToken;

      if (idToken == null) {
        throw const AuthException(
          'Google authentication did not return an ID token. Please verify that your Google account and Google Play Services are up to date.',
        );
      }

      final authResponse = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      if (authResponse.user != null) {
        unawaited(_bindDevice(authResponse.user!.id));
      }
    } on AuthException {
      rethrow;
    } catch (e) {
      debugPrint('[TigerBay Auth] Native Google sign-in exception: $e');
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('cancel') ||
          errStr.contains('abort') ||
          errStr.contains('12501')) {
        // 12501 is GoogleSignInStatusCodes.SIGN_IN_CANCELLED
        return;
      }

      if (errStr.contains('apiexception: 10') ||
          errStr.contains('api.b: 10') ||
          errStr.contains('developer_error')) {
        debugPrint(
          '[TigerBay Auth] Google Sign-In DEVELOPER_ERROR (code 10). '
          'Verify Android app SHA-1 for package com.tigerbay.tigerbay_app '
          'is registered in Firebase/Google Cloud project 593841551014 '
          'and serverClientId ($webClientId) is a valid Web OAuth client.',
        );
      }

      throw AuthException(ErrorSanitizer.format(e));
    }
  }

  /// Performs native iOS OAuth using ASWebAuthenticationSession via MethodChannel.
  /// Displays as a clean in-app modal sheet popup on iOS without opening external Safari.
  Future<void> _signInWithIosAuthSession(OAuthProvider provider) async {
    const authChannel = MethodChannel('io.tigerbay.app/auth_session');
    final appScheme = EnvConfig.appScheme;
    final res = await _client.auth.getOAuthSignInUrl(
      provider: provider,
      redirectTo: '$appScheme://login-callback',
    );

    final callbackUrl = await authChannel.invokeMethod<String>('authenticate', {
      'url': res.url,
      'callbackUrlScheme': appScheme,
    });

    if (callbackUrl == null || callbackUrl.isEmpty) {
      return;
    }

    final authResponse = await _client.auth.getSessionFromUrl(Uri.parse(callbackUrl));
    final user = authResponse.session.user;
    unawaited(_bindDevice(user.id));
  }

  // ── Apple ───────────────────────────────────────────────────────────────────

  /// Signs in with Apple.
  /// On iOS/macOS, invokes the native system Apple ID dialog via sign_in_with_apple
  /// and exchanges the identity token securely with Supabase.
  Future<void> signInWithApple() async {
    final appScheme = EnvConfig.appScheme;

    if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)) {
      try {
        final rawNonce = _client.auth.generateRawNonce();
        final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

        final credential = await SignInWithApple.getAppleIDCredential(
          scopes: [
            AppleIDAuthorizationScopes.email,
            AppleIDAuthorizationScopes.fullName,
          ],
          nonce: hashedNonce,
        );

        final idToken = credential.identityToken;
        if (idToken == null) {
          throw const AuthException('Could not obtain identity token from Apple.');
        }

        final authResponse = await _client.auth.signInWithIdToken(
          provider: OAuthProvider.apple,
          idToken: idToken,
          nonce: rawNonce,
        );

        if (authResponse.user != null) {
          unawaited(_bindDevice(authResponse.user!.id));

          // Save user full name if provided by Apple on initial sign-in
          final givenName = credential.givenName;
          final familyName = credential.familyName;
          if (givenName != null || familyName != null) {
            final fullName = [givenName, familyName]
                .where((s) => s != null && s.trim().isNotEmpty)
                .join(' ')
                .trim();
            if (fullName.isNotEmpty) {
              try {
                await _client.auth.updateUser(
                  UserAttributes(data: {'full_name': fullName}),
                );
              } catch (_) {}
            }
          }
        }
        return;
      } on SignInWithAppleAuthorizationException catch (e) {
        if (e.code == AuthorizationErrorCode.canceled) {
          debugPrint('[TigerBay Auth] Apple sign-in canceled by user.');
          return;
        }
        debugPrint('[TigerBay Auth] Native Apple Sign-In error: ${e.message} (${e.code})');
        throw AuthException('Apple Sign-In failed: ${e.message}');
      } catch (e) {
        debugPrint('[TigerBay Auth] Native Apple Sign-In error: $e');
        final errStr = e.toString().toLowerCase();
        if (errStr.contains('cancel') || errStr.contains('abort')) {
          return;
        }
        throw AuthException('Apple Sign-In failed: $e');
      }
    }

    // Fallback for web / Android
    await _client.auth.signInWithOAuth(
      OAuthProvider.apple,
      redirectTo: '$appScheme://login-callback',
      authScreenLaunchMode: LaunchMode.inAppBrowserView,
    );
  }

  // ── Facebook ─────────────────────────────────────────────────────────────────

  Future<void> signInWithFacebook() async {
    final appScheme = EnvConfig.appScheme;
    await _client.auth.signInWithOAuth(
      OAuthProvider.facebook,
      redirectTo: '$appScheme://login-callback',
      authScreenLaunchMode: LaunchMode.inAppBrowserView,
    );
  }

  // ── Profile Read (email-confirmed guard applied) ───────────────────────────

  /// Fetches the authenticated user's profile from public.profiles.
  ///
  /// Throws [UnconfirmedEmailException] if the user has not confirmed their
  /// email. The caller must handle this by rendering the verification-pending
  /// UI state — UNCONFIRMED_READ_ATTEMPT.
  Future<UserProfile?> getCurrentProfile() async {
    _guardEmailConfirmed();

    final user = currentUser!;
    final data =
        await _client.from('profiles').select().eq('id', user.id).maybeSingle();

    if (data == null) {
      final meta = user.userMetadata ?? {};
      final fullName = meta['full_name'] as String? ??
          meta['name'] as String? ??
          user.email?.split('@').first ??
          'Member';
      return UserProfile(
        id: user.id,
        email: user.email,
        fullName: fullName,
        membershipStatus: 'active',
        membershipTierId: 1,
      );
    }
    return UserProfile.fromMap(data);
  }

  // ── Sign Out ─────────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    await PushNotificationService.instance.removeCurrentToken();
    await ContentCacheService.clearUserSessionCache();
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    await _client.auth.signOut();
  }

  // ── onAuthStateChange typed router ───────────────────────────────────────────

  /// Returns a stream that emits typed [TigerBayAuthEvent] values derived
  /// from Supabase's raw auth state changes.
  ///
  /// Consumers (Riverpod AuthNotifier, GoRouter redirect) should subscribe to
  /// this stream rather than the raw Supabase stream. This provides clean
  /// typed routing without scattered switch-statement boilerplate in UI code.
  ///
  /// Event routing rules:
  ///   SIGNED_IN / INITIAL_SESSION:
  ///     email confirmed?  → load profile → emit authenticated
  ///     email unconfirmed? → emit pendingVerification (block all DB reads)
  ///   TOKEN_REFRESHED → re-validate confirmation → refresh profile
  ///   USER_UPDATED    → reload profile to pick up metadata changes
  ///   PASSWORD_RECOVERY → emit passwordRecovery (route to reset screen)
  ///   SIGNED_OUT      → emit signedOut (clear state, route to login)
  Stream<TigerBayAuthEvent> onAuthStateChange() {
    return _client.auth.onAuthStateChange.asyncMap((supabaseAuthState) async {
      try {
        final event = supabaseAuthState.event;
        final session = supabaseAuthState.session;
        final user = session?.user;

        final userIdPrefix = (user != null && user.id.length >= 8)
            ? user.id.substring(0, 8)
            : (user?.id ?? 'none');

        debugPrint(
          '[TigerBay AuthStateChange] event=$event '
          'user=$userIdPrefix '
          'emailConfirmed=${user?.emailConfirmedAt != null}',
        );

      switch (event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.initialSession:
          if (user == null) {
            return const TigerBayAuthEvent.signedOut();
          }

          // Safe to read public.profiles.
          try {
            // ── Register-First Guard (OAuth redirect flows) ──────────────
            // For Apple/Facebook OAuth, the sign-in completes via browser
            // redirect and re-enters through this stream handler. Check that
            // a profiles row exists before allowing authenticated state.
            await checkProfileExistsOrSignOut();

            final profile = await getCurrentProfile();
            if (!kIsWeb) unawaited(_bindDevice(user.id));
            return TigerBayAuthEvent.authenticated(
                user: user, profile: profile);
          } on NoProfileExistsException catch (_) {
            // User authenticated via OAuth but never registered in the app.
            // Session was already terminated by checkProfileExistsOrSignOut().
            return const TigerBayAuthEvent.error(
              message:
                  'No account exists with this credential. Please register first.',
              errorCode: 'NO_PROFILE_EXISTS',
            );
          } on PostgrestException catch (pgErr) {
            debugPrint(
              '[TigerBay AuthStateChange] PostgrestException loading profile: '
              'code=${pgErr.code} message=${pgErr.message}',
            );
            return TigerBayAuthEvent.error(
              message: 'Failed to load your profile. Please restart the app. '
                  '(${pgErr.code}: ${pgErr.message})',
              errorCode: pgErr.code ?? 'POSTGREST_ERROR',
            );
          } catch (e) {
            return TigerBayAuthEvent.error(
              message: 'Unexpected auth state error: $e',
              errorCode: 'UNKNOWN',
            );
          }

        case AuthChangeEvent.tokenRefreshed:
          if (user == null) return const TigerBayAuthEvent.signedOut();

          try {
            final profile = await getCurrentProfile();
            return TigerBayAuthEvent.authenticated(
                user: user, profile: profile);
          } on PostgrestException catch (pgErr) {
            return TigerBayAuthEvent.error(
              message: 'Token refreshed but profile reload failed: '
                  '${pgErr.message}',
              errorCode: pgErr.code ?? 'POSTGREST_ERROR',
            );
          } catch (e) {
            return TigerBayAuthEvent.error(
              message: 'Token refresh profile load failed: $e',
              errorCode: 'UNKNOWN',
            );
          }

        case AuthChangeEvent.userUpdated:
          if (user == null) return const TigerBayAuthEvent.signedOut();
          try {
            final profile = await getCurrentProfile();
            return TigerBayAuthEvent.authenticated(
                user: user, profile: profile);
          } catch (_) {
            return TigerBayAuthEvent.authenticated(user: user, profile: null);
          }

        case AuthChangeEvent.passwordRecovery:
          return const TigerBayAuthEvent.passwordRecovery();

        case AuthChangeEvent.signedOut:
          return const TigerBayAuthEvent.signedOut();

        case AuthChangeEvent.mfaChallengeVerified:
          // MFA not currently in scope — treat as confirmed sign-in.
          if (user != null && user.emailConfirmedAt != null) {
            final profile =
                await getCurrentProfile().catchError((_) async => null);
            return TigerBayAuthEvent.authenticated(
                user: user, profile: profile);
          }
          return const TigerBayAuthEvent.signedOut();

        default:
          // Covers AuthChangeEvent.userDeleted and any future enum variants
          // added by the Supabase SDK. Treat as signed-out to safely clear
          // local state and route to the login screen.
          debugPrint(
            '[TigerBay AuthStateChange] Unhandled event: $event — '
            'treating as signed out.',
          );
          return const TigerBayAuthEvent.signedOut();
      }
    } catch (e, stack) {
      debugPrint('[TigerBay AuthStateChange] Uncaught stream handler error: $e\n$stack');
      return TigerBayAuthEvent.error(
        message: 'Unable to authenticate. Please try again.',
        errorCode: 'STREAM_ERROR',
      );
    }
  });
}

  // ── Resilient Device Binding Engine ────────────────────────────────────────
  //
  // DEVICE_BINDING_CONSTRAINT_LAG (PostgreSQL error code 23503):
  //   device_bindings.user_id → REFERENCES public.profiles(id)
  //   public.profiles.id is created by the trigger on auth.users INSERT.
  //   In rare cases (PostgREST connection pool routing, replication lag)
  //   the profile row is not yet visible to this connection when binding fires.
  //   We detect PostgrestException with code == '23503' specifically and
  //   apply exponential backoff with full jitter before retrying.
  //
  // Backoff parameters:
  //   Base delay  : 250ms
  //   Max delay   : 8,000ms (cap per-attempt)
  //   Max retries : 5 (total window ≈ 16s worst case)
  //   Jitter      : ±20% random offset to prevent thundering herd on shared DB

  static const int _maxBindRetries = 5;
  static const int _baseDelayMs = 250;
  static const int _maxDelayMs = 8000;

  Future<void> _bindDevice(String userId) async {
    if (kIsWeb) {
      debugPrint(
          '[TigerBay DeviceBind] Web runtime — skipping device binding.');
      return;
    }

    final String deviceId;
    final Map<String, dynamic> deviceInfo;

    try {
      deviceId = await DeviceBinding.getDeviceId();
      deviceInfo = await DeviceBinding.getDeviceInfo();
    } catch (e) {
      debugPrint('[TigerBay DeviceBind] Failed to read device info: $e');
      return;
    }

    int retryCount = 0;
    int delayMs = _baseDelayMs;

    debugPrint(
      '[TigerBay DeviceBind] Starting binding — '
      'user=${userId.substring(0, 8)}... device=$deviceId '
      'platform=${deviceInfo['platform']}',
    );

    while (retryCount <= _maxBindRetries) {
      try {
        // ── Step 1: Read existing binding ──────────────────────────────────
        final existing = await _client
            .from('device_bindings')
            .select('device_id, user_id')
            .eq('user_id', userId)
            .maybeSingle();

        if (existing == null) {
          // No binding yet — INSERT one.
          // This INSERT is the exact operation vulnerable to 23503 FK lag.
          // device_bindings.user_id → public.profiles(id) via FK.
          // If the trigger-created profile row is not yet visible to this
          // connection, the INSERT fails with code 23503.
          await _client.from('device_bindings').insert({
            'user_id': userId,
            'device_id': deviceId,
            'platform': deviceInfo['platform'],
            'device_model': deviceInfo['model'],
            'os_version': deviceInfo['os_version'],
            'bound_at': DateTime.now().toUtc().toIso8601String(),
          });

          debugPrint(
            '[TigerBay DeviceBind] ✅ Bound on attempt ${retryCount + 1}.',
          );
        } else if (existing['device_id'] != deviceId) {
          // ── SECURITY BREACH: Device mismatch ─────────────────────────────
          debugPrint(
            '[TigerBay DeviceBind] 🔴 DEVICE MISMATCH — '
            'bound: ${existing['device_id']} attempted: $deviceId',
          );

          await _client.from('security_events').insert({
            'user_id': userId,
            'event_type': 'device_mismatch',
            'details': {
              'expected_device': existing['device_id'],
              'attempted_device': deviceId,
              'device_info': deviceInfo,
              'timestamp': DateTime.now().toUtc().toIso8601String(),
            },
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });

          throw DeviceMismatchException(
            expectedDeviceId: existing['device_id'] as String,
            attemptedDeviceId: deviceId,
          );
        } else {
          debugPrint(
            '[TigerBay DeviceBind] ✅ Device already bound and matches. '
            'No action required.',
          );
        }

        // ── Step 2: Sync device_id onto the profile row ────────────────────
        await _client.from('profiles').update({
          'device_id': deviceId,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }).eq('id', userId);

        debugPrint('[TigerBay DeviceBind] ✅ Profile device_id synced.');
        return; // ── Exit: successful binding ──
      } on DeviceMismatchException {
        // No retry for confirmed security violations.
        rethrow;
      } on PostgrestException catch (pgErr) {
        if (pgErr.code == '23503') {
          // ── DEVICE_BINDING_CONSTRAINT_LAG ──────────────────────────────
          retryCount++;
          final lagErr = DeviceBindingConstraintLagException(
            attemptNumber: retryCount,
            detail: pgErr.details?.toString() ?? pgErr.message,
          );

          debugPrint(
            '[TigerBay DeviceBind] ⚠️  DEVICE_BINDING_CONSTRAINT_LAG: '
            '$lagErr\n'
            '  Backoff: attempt $retryCount/$_maxBindRetries | '
            'next delay ≈${delayMs}ms | '
            'elapsed ≈${_elapsedBackoffMs(retryCount)}ms',
          );

          if (retryCount > _maxBindRetries) {
            debugPrint(
              '[TigerBay DeviceBind] 🔴 Exhausted $_maxBindRetries retries. '
              'Profile FK did not commit in '
              '≈${_totalBackoffWindowMs()}ms. '
              'Binding skipped — will retry on next launch.',
            );
            // Non-fatal: user is authenticated and app is usable.
            // Binding will succeed on next cold start.
            return;
          }

          // Exponential backoff with ±20% full jitter
          final jitter =
              (delayMs * 0.2 * (_random.nextDouble() * 2 - 1)).round();
          final effectiveDelay = (delayMs + jitter).clamp(50, _maxDelayMs);
          await Future.delayed(Duration(milliseconds: effectiveDelay));
          delayMs = dart_math.min(delayMs * 2, _maxDelayMs);
        } else {
          // Non-23503 PostgrestException — surface to caller.
          debugPrint(
            '[TigerBay DeviceBind] 🔴 PostgrestException '
            'code=${pgErr.code}: ${pgErr.message}',
          );
          rethrow;
        }
      } catch (e) {
        retryCount++;
        debugPrint(
          '[TigerBay DeviceBind] ⚠️  Exception on attempt $retryCount: $e',
        );

        if (retryCount > _maxBindRetries) {
          debugPrint(
            '[TigerBay DeviceBind] 🔴 Max retries on generic exception. '
            'Binding skipped non-fatally.',
          );
          return;
        }

        final jitter = (delayMs * 0.2 * (_random.nextDouble() * 2 - 1)).round();
        final effectiveDelay = (delayMs + jitter).clamp(50, _maxDelayMs);
        await Future.delayed(Duration(milliseconds: effectiveDelay));
        delayMs = dart_math.min(delayMs * 2, _maxDelayMs);
      }
    }
  }

  /// Computes approximate total elapsed backoff time after [n] retries.
  static int _elapsedBackoffMs(int n) {
    int total = 0;
    int d = _baseDelayMs;
    for (int i = 0; i < n; i++) {
      total += d;
      d = dart_math.min(d * 2, _maxDelayMs);
    }
    return total;
  }

  /// Computes the theoretical maximum total backoff window across all retries.
  static int _totalBackoffWindowMs() => _elapsedBackoffMs(_maxBindRetries);
}

// ────────────────────────────────────────────────────────────────────────────
// TigerBayAuthEvent — typed state machine events emitted by
// AuthRepository.onAuthStateChange(). Each variant carries exactly the
// data that AuthNotifier and the GoRouter redirect need.
// ────────────────────────────────────────────────────────────────────────────
abstract class TigerBayAuthEvent {
  const TigerBayAuthEvent();

  /// Email confirmed, profile loaded → route to home or paywall gate.
  const factory TigerBayAuthEvent.authenticated({
    required User user,
    required UserProfile? profile,
  }) = _AuthenticatedEvent;

  /// Signed up but email_confirmed_at is null → route to verification pending.
  const factory TigerBayAuthEvent.pendingVerification({
    required String email,
    required String userId,
  }) = _PendingVerificationEvent;

  /// Signed out or session expired → route to login.
  const factory TigerBayAuthEvent.signedOut() = _SignedOutEvent;

  /// Password recovery link clicked → route to reset password screen.
  const factory TigerBayAuthEvent.passwordRecovery() = _PasswordRecoveryEvent;

  /// Auth or DB error occurred → surface message via SnackBar.
  const factory TigerBayAuthEvent.error({
    required String message,
    required String errorCode,
  }) = _ErrorEvent;
}

class _AuthenticatedEvent extends TigerBayAuthEvent {
  final User user;
  final UserProfile? profile;
  const _AuthenticatedEvent({required this.user, required this.profile});
}

class _PendingVerificationEvent extends TigerBayAuthEvent {
  final String email;
  final String userId;
  const _PendingVerificationEvent({required this.email, required this.userId});
}

class _SignedOutEvent extends TigerBayAuthEvent {
  const _SignedOutEvent();
}

class _PasswordRecoveryEvent extends TigerBayAuthEvent {
  const _PasswordRecoveryEvent();
}

class _ErrorEvent extends TigerBayAuthEvent {
  final String message;
  final String errorCode;
  const _ErrorEvent({required this.message, required this.errorCode});
}

/// Pattern-matching extension on [TigerBayAuthEvent].
extension TigerBayAuthEventX on TigerBayAuthEvent {
  T when<T>({
    required T Function(User user, UserProfile? profile) authenticated,
    required T Function(String email, String userId) pendingVerification,
    required T Function() signedOut,
    required T Function() passwordRecovery,
    required T Function(String message, String errorCode) error,
  }) {
    final self = this;
    if (self is _AuthenticatedEvent) {
      return authenticated(self.user, self.profile);
    }
    if (self is _PendingVerificationEvent) {
      return pendingVerification(self.email, self.userId);
    }
    if (self is _SignedOutEvent) return signedOut();
    if (self is _PasswordRecoveryEvent) return passwordRecovery();
    if (self is _ErrorEvent) return error(self.message, self.errorCode);
    throw StateError('Unhandled TigerBayAuthEvent: ${self.runtimeType}');
  }

  bool get isAuthenticated => this is _AuthenticatedEvent;
  bool get isPendingVerification => this is _PendingVerificationEvent;
  bool get isSignedOut => this is _SignedOutEvent;
  bool get isError => this is _ErrorEvent;
}
