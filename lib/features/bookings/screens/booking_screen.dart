import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/constants/dmn_config.dart';
import 'package:tigerbay_app/core/services/content_cache_service.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/data/models/branch_model.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/features/bookings/providers/booking_provider.dart';
import 'package:tigerbay_app/features/home/providers/home_provider.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Reserve a Table / Spot Screen (Apple HIG Edition)
/// ═══════════════════════════════════════════════════════════════════════════
class BookingScreen extends ConsumerStatefulWidget {
  const BookingScreen({super.key});

  @override
  ConsumerState<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends ConsumerState<BookingScreen>
    with WidgetsBindingObserver {
  WebViewController? _webViewController;
  bool _isLoading = true;
  String? _lastLoadedVenueId;
  bool _confirmationHandled = false;
  bool _openedExternalBrowser = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _openedExternalBrowser) {
      _openedExternalBrowser = false;
      _syncExternalCollinsBookings();
    }
  }

  Future<void> _syncExternalCollinsBookings() async {
    try {
      final branch = _resolveEffectiveBranch();
      await Supabase.instance.client.functions
          .invoke(
            'sync-collins-bookings',
            body: {'branch_id': branch.id},
          )
          .timeout(const Duration(seconds: 4));
      ref.invalidate(userBookingsStreamProvider);
    } catch (_) {}
  }

  Branch _resolveEffectiveBranch() {
    final selected = ref.read(selectedBranchProvider);
    if (selected != null) return selected;
    final list = ref.read(branchesProvider).valueOrNull ??
        ContentCacheService.getCachedBranches();
    return list.firstOrNull ??
        Branch.defaultBranches.firstOrNull ??
        const Branch(
          id: 1,
          title: 'TigerBay',
          name: 'TigerBay',
          imageUrl: '',
        );
  }

  void _handleBack(BuildContext context) {
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.home);
    }
  }

  /// Injects customer name, email, phone, and dining preferences into the Collins/DMN form,
  /// and installs a comprehensive SPA / postMessage / DOM confirmation detector.
  Future<void> _injectCollinsBridge({
    required String name,
    required String email,
    required String phone,
    List<String> diningPreferences = const [],
  }) async {
    final prefsText = diningPreferences.isNotEmpty
        ? 'Special Requests / Dietary: ${diningPreferences.join(', ')}'
        : '';

    final script = '''
      (function() {
        function setNativeValue(el, value) {
          if (!el || !value || el.value) return;
          try {
            const proto = el.tagName === 'TEXTAREA'
              ? window.HTMLTextAreaElement.prototype
              : window.HTMLInputElement.prototype;
            const setter = Object.getOwnPropertyDescriptor(proto, 'value')?.set;
            if (setter) {
              setter.call(el, value);
            } else {
              el.value = value;
            }
            el.dispatchEvent(new Event('input', { bubbles: true }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
          } catch (_) {
            el.value = value;
          }
        }

        // 1. Auto-fill member contact & dining preferences
        const nameField = document.querySelector('input[name="name"], input[name*="first" i], input[placeholder*="name" i], input[id*="name" i]');
        const emailField = document.querySelector('input[name="email"], input[type="email"], input[placeholder*="email" i]');
        const phoneField = document.querySelector('input[name="phone"], input[type="tel"], input[placeholder*="phone" i], input[placeholder*="mobile" i]');
        setNativeValue(nameField, ${jsonEncode(name)});
        setNativeValue(emailField, ${jsonEncode(email)});
        setNativeValue(phoneField, ${jsonEncode(phone)});

        const prefs = ${jsonEncode(prefsText)};
        if (prefs && prefs.length > 0) {
          const notesFields = document.querySelectorAll('textarea[name*="note" i], textarea[name*="request" i], textarea[name*="comment" i], textarea[name*="special" i], textarea[name*="diet" i], textarea[placeholder*="request" i], textarea[placeholder*="diet" i], textarea[placeholder*="note" i], textarea[id*="note" i], textarea[id*="request" i], textarea[id*="comment" i], textarea[id*="special" i]');
          notesFields.forEach(function(field) {
            if (!field.value || field.value.trim() === '') {
              setNativeValue(field, prefs);
            }
          });
        }

        if (window.__tbBookingHooked) return;
        window.__tbBookingHooked = true;
        window.__tbDraft = window.__tbDraft || {};

        function notifyConfirmed(payload) {
          if (window.__tbConfirmedSent) return;
          window.__tbConfirmedSent = true;
          try {
            const merged = Object.assign({}, window.__tbDraft || {}, payload || {});
            TigerBayBooking.postMessage(JSON.stringify({
              type: 'BOOKING_CONFIRMED',
              data: merged
            }));
          } catch (_) {}
        }

        // 2. Capture user's in-progress form selections (date, time, guests)
        function captureDraftFromDom() {
          try {
            const text = document.body ? (document.body.innerText || '') : '';
            const guestSelect = document.querySelector('select[name*="people" i], select[name*="guest" i], input[name*="people" i], input[name*="guest" i]');
            if (guestSelect && guestSelect.value) {
              const g = parseInt(guestSelect.value, 10);
              if (!isNaN(g) && g > 0) window.__tbDraft.guests = g;
            }
            const dateInput = document.querySelector('input[type="date"], input[name*="date" i]');
            if (dateInput && dateInput.value) window.__tbDraft.date = dateInput.value;
            const timeInput = document.querySelector('select[name*="time" i], input[type="time"], input[name*="time" i]');
            if (timeInput && timeInput.value) window.__tbDraft.time = timeInput.value;

            const refMatch = text.match(/(?:booking\\s*ref(?:erence)?|reference(?:\\s*number)?|ref)\\s*[:#]?\\s*([A-Z0-9-]{5,18})/i);
            if (refMatch && refMatch[1]) window.__tbDraft.reference = refMatch[1];

            const timeMatch = text.match(/\\b([01]?\\d|2[0-3]):[0-5]\\d\\b/);
            if (timeMatch && !window.__tbDraft.time) window.__tbDraft.time = timeMatch[0];

            const guestMatch = text.match(/(\\d+)\\s*(?:guests?|people|covers?)\\b/i);
            if (guestMatch && !window.__tbDraft.guests) window.__tbDraft.guests = parseInt(guestMatch[1], 10);
          } catch (_) {}
        }

        // 3. Listen for DesignMyNight / Access Collins postMessage events
        window.addEventListener('message', function(event) {
          try {
            let raw = event.data;
            if (typeof raw === 'string') {
              try { raw = JSON.parse(raw); } catch (_) {}
            }
            if (!raw) return;
            const str = JSON.stringify(raw).toLowerCase();
            if (
              str.includes('booking_complete') ||
              str.includes('booking-confirmed') ||
              str.includes('bookingconfirmed') ||
              str.includes('booking.confirmed') ||
              str.includes('reservation_confirmed') ||
              (str.includes('confirmed') && (str.includes('booking') || str.includes('reference')))
            ) {
              captureDraftFromDom();
              notifyConfirmed(typeof raw === 'object' ? raw : { raw: String(event.data) });
            }
          } catch (_) {}
        });

        // 4. Hook SPA history navigation
        ['pushState', 'replaceState'].forEach(function(method) {
          const orig = history[method];
          history[method] = function() {
            const ret = orig.apply(this, arguments);
            try {
              const href = window.location.href.toLowerCase();
              if (
                href.includes('booking-confirmed') ||
                href.includes('thank-you') ||
                href.includes('confirmation') ||
                href.includes('booking_confirmed')
              ) {
                captureDraftFromDom();
                notifyConfirmed({ url: window.location.href });
              }
            } catch (_) {}
            return ret;
          };
        });

        // 5. Watch DOM mutations for confirmation screens inside Collins v2 SPA
        function checkDomForConfirmation() {
          captureDraftFromDom();
          const text = (document.body?.innerText || '').toLowerCase();
          const hasConfirmPhrase =
            text.includes('booking confirmed') ||
            text.includes('reservation confirmed') ||
            text.includes('your booking is confirmed') ||
            text.includes('your table is booked') ||
            text.includes('thank you for your booking') ||
            text.includes('thank you for booking') ||
            (text.includes('booking reference') && text.includes('confirmed'));
          if (hasConfirmPhrase) {
            captureDraftFromDom();
            notifyConfirmed({ source: 'dom_observer' });
          }
        }

        const observer = new MutationObserver(function() {
          checkDomForConfirmation();
        });
        if (document.body) {
          observer.observe(document.body, { childList: true, subtree: true });
        }
      })();
    ''';
    try {
      await _webViewController?.runJavaScript(script);
    } catch (_) {}
  }

  Future<void> _onBookingSuccess({Map<String, dynamic>? details}) async {
    if (_confirmationHandled) return;
    _confirmationHandled = true;
    HapticFeedback.heavyImpact();

    final branch = _resolveEffectiveBranch();
    final refCode = details?['reference']?.toString() ??
        details?['booking_reference']?.toString() ??
        details?['booking_id']?.toString();
    final rawDate = details?['date']?.toString();
    final rawTime = details?['time']?.toString();
    final rawGuests = details?['guests'] ?? details?['num_people'];

    final parsedDate = _parseBookingDate(rawDate);
    final parsedTime = _parseBookingTime(rawTime);
    final parsedGuests = int.tryParse(rawGuests?.toString() ?? '') ?? 2;

    // 1. Try server-side Access Collins sync Edge Function
    try {
      await Supabase.instance.client.functions
          .invoke(
            'sync-collins-bookings',
            body: {
              'branch_id': branch.id,
              if (refCode != null && refCode.isNotEmpty) 'reference': refCode,
            },
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {}

    // 2. Guarantee the confirmed reservation exists in `public.bookings` so it
    //    immediately appears in My Reservations & the Home Upcoming Booking Pass.
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null && userId.isNotEmpty) {
      try {
        final recentCutoff =
            DateTime.now().subtract(const Duration(minutes: 3)).toIso8601String();
        final recent = await Supabase.instance.client
            .from('bookings')
            .select('id')
            .eq('user_id', userId)
            .eq('branch_id', branch.id)
            .gte('created_at', recentCutoff)
            .limit(1);

        if ((recent as List).isEmpty) {
          final notes = refCode != null && refCode.isNotEmpty
              ? 'Access Collins Confirmed • Ref: $refCode'
              : 'Access Collins Confirmed Reservation';
          await Supabase.instance.client.from('bookings').insert({
            'user_id': userId,
            'branch_id': branch.id,
            'branch_name': branch.title,
            'booking_date': parsedDate.toIso8601String().substring(0, 10),
            'booking_time': parsedTime,
            'guest_count': parsedGuests.clamp(1, 30),
            'status': 'upcoming',
            'strips_awarded': false,
            'special_requests': notes,
            'created_at': DateTime.now().toIso8601String(),
          });
        }

        // Best-effort in-app confirmation notification
        await Supabase.instance.client.from('notifications').insert({
          'user_id': userId,
          'title': 'Table Reservation Confirmed',
          'body':
              'Your table at TigerBay ${branch.title} is confirmed for ${parsedDate.day}/${parsedDate.month}/${parsedDate.year} at $parsedTime ($parsedGuests guests)${refCode != null ? ' • Ref: $refCode' : ''}.',
          'type': 'booking_confirmed',
          'created_at': DateTime.now().toIso8601String(),
        }).catchError((_) {});
      } catch (e) {
        debugPrint('[Booking] Local fallback record notice: $e');
      }
    }

    ref.invalidate(userBookingsStreamProvider);

    if (!mounted) return;
    _showBookingSuccessSheet(
      branchName: branch.title,
      date: parsedDate,
      time: parsedTime,
      guests: parsedGuests,
      referenceCode: refCode,
    );
  }

  DateTime _parseBookingDate(String? raw) {
    if (raw != null && raw.trim().isNotEmpty) {
      final parsed = DateTime.tryParse(raw.trim());
      if (parsed != null) return parsed;
    }
    return DateTime.now().add(const Duration(days: 1));
  }

  String _parseBookingTime(String? raw) {
    if (raw != null && RegExp(r'^\d{1,2}:\d{2}').hasMatch(raw.trim())) {
      final match = RegExp(r'(\d{1,2}:\d{2})').firstMatch(raw.trim());
      if (match != null) return match.group(1)!.padLeft(5, '0');
    }
    return '19:30';
  }

  void _showBookingSuccessSheet({
    required String branchName,
    required DateTime date,
    required String time,
    required int guests,
    String? referenceCode,
  }) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final dateLabel = '${date.day} ${months[date.month - 1]} ${date.year}';

    showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: const Color(0xFF141418),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (bContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 34),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.gold.withValues(alpha: 0.25),
                    blurRadius: 18,
                  ),
                ],
              ),
              child: const Icon(
                CupertinoIcons.checkmark_alt,
                color: AppColors.champagneGold,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Reservation Confirmed!',
              style: AppTypography.headline.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your Access Collins booking at TigerBay $branchName has been synced to your account.',
              textAlign: TextAlign.center,
              style: AppTypography.subheadline.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1C1C22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Date & Time',
                        style: AppTypography.footnote.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        '$dateLabel • $time',
                        style: AppTypography.subheadline.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Party Size',
                        style: AppTypography.footnote.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        '$guests Guests',
                        style: AppTypography.subheadline.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  if (referenceCode != null && referenceCode.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Collins Ref',
                          style: AppTypography.footnote.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          referenceCode,
                          style: AppTypography.subheadline.copyWith(
                            color: AppColors.champagneGold,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: AppleTouchFeedback(
                onTap: () {
                  Navigator.pop(bContext);
                  context.go(AppRoutes.myBookings);
                },
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFE5C068),
                        Color(0xFFD4AF37),
                        Color(0xFFB38927),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Center(
                    child: Text(
                      'VIEW MY RESERVATIONS',
                      style: AppTypography.sfPro(
                        color: const Color(0xFF050507),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                Navigator.pop(bContext);
                context.go(AppRoutes.home);
              },
              child: Text(
                'Back to Lounge Home',
                style: AppTypography.callout.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds (or rebuilds) the WebView controller for the given DMN [venueId].
  void _initWebView(String venueId) {
    if (_lastLoadedVenueId == venueId && _webViewController != null) return;
    _lastLoadedVenueId = venueId;
    _confirmationHandled = false;

    final bookingUrl = DmnConfig.getBookingUrl(venueId);
    debugPrint('[Booking] Loading URL: $bookingUrl');

    late final WebViewController controller;
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel(
        'TigerBayBooking',
        onMessageReceived: (JavaScriptMessage message) {
          try {
            final decoded = jsonDecode(message.message) as Map<String, dynamic>;
            if (decoded['type'] == 'BOOKING_CONFIRMED') {
              final data = decoded['data'] is Map<String, dynamic>
                  ? decoded['data'] as Map<String, dynamic>
                  : null;
              _onBookingSuccess(details: data);
            }
          } catch (_) {
            _onBookingSuccess();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _isLoading = false);
              final profile = ref.read(profileStateProvider).profile;
              _injectCollinsBridge(
                name: profile?.fullName ?? '',
                email: profile?.email ?? '',
                phone: profile?.phone ?? '',
                diningPreferences: profile?.diningPreferences ?? const [],
              );
            }
          },
          onNavigationRequest: (request) {
            final url = request.url.toLowerCase();
            final confirmationPatterns = [
              'booking-confirmed',
              'thank-you',
              'confirmation',
              'booking_confirmed',
            ];
            for (final pattern in confirmationPatterns) {
              if (url.contains(pattern)) {
                _onBookingSuccess();
                return NavigationDecision.navigate;
              }
            }
            return NavigationDecision.navigate;
          },
          onHttpError: (error) {
            debugPrint(
                'WebView HTTP ${error.response?.statusCode}: ${error.request?.uri}');
          },
          onWebResourceError: (error) {
            debugPrint(
                'WebView error [${error.errorCode}]: ${error.description}');
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      );

    controller.loadRequest(Uri.parse(bookingUrl));

    setState(() {
      _webViewController = controller;
      _isLoading = true;
    });
  }

  void _onBranchChanged(Branch branch, List<Branch> list) {
    ref.read(selectedBranchProvider.notifier).changeBranch(branch);
    final newVenueId = DmnConfig.getDmnVenueId(branch.title);
    debugPrint('[Booking] Branch: "${branch.title}" → venueId: $newVenueId');
    if (newVenueId != null) {
      _lastLoadedVenueId = null;
      _initWebView(newVenueId);
    } else {
      setState(() {
        _webViewController = null;
        _lastLoadedVenueId = null;
        _isLoading = false;
      });
    }
  }

  Future<void> _openInBrowser(String branchTitle, String venueId) async {
    _openedExternalBrowser = true;
    final directUrl = DmnConfig.getDirectBookingUrl(branchTitle, venueId);
    final uri = Uri.parse(directUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[Booking] Could not launch URL: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final branches = ref.watch(branchesProvider);
    final selectedBranch = ref.watch(selectedBranchProvider);
    final branchList =
        branches.valueOrNull ?? ContentCacheService.getCachedBranches();
    final effectiveBranch = selectedBranch ??
        branchList.firstOrNull ??
        Branch.defaultBranches.firstOrNull;
    if (effectiveBranch == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF050507),
        body: Center(
          child: CupertinoActivityIndicator(color: Color(0xFFD4AF37)),
        ),
      );
    }

    // Resolve the DMN venue ID from the effective branch title.
    final venueId = DmnConfig.getDmnVenueId(effectiveBranch.title);

    // Auto-init WebView when branch becomes available and we haven't loaded yet.
    if (venueId != null && _webViewController == null) {
      Future.microtask(() {
        if (mounted) _initWebView(venueId);
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack(context);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF050507),
        appBar: AppBar(
          backgroundColor: const Color(0xFF050507),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: AppleTouchFeedback(
            onTap: () => _handleBack(context),
            child: Padding(
              padding: const EdgeInsets.only(left: 14, top: 8, bottom: 8),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF111114),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 0.5,
                  ),
                ),
                child: const Icon(
                  CupertinoIcons.chevron_back,
                  size: 16,
                  color: Color(0xFFF5F5F7),
                ),
              ),
            ),
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Reserve a Table',
                style: AppTypography.sfPro(
                  color: const Color(0xFFF5F5F7),
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'TIGERBAY CONCIERGE',
                style: AppTypography.sfPro(
                  color: const Color(0xFFD4AF37),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          centerTitle: true,
          actions: [
            if (venueId != null) ...[
              // Open in External Browser
              AppleTouchFeedback(
                onTap: () => _openInBrowser(
                  effectiveBranch.title,
                  venueId,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111114),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.compass,
                      size: 16,
                      color: Color(0xFFD4AF37),
                    ),
                  ),
                ),
              ),
              // Refresh WebView
              AppleTouchFeedback(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _lastLoadedVenueId = null;
                  _initWebView(venueId);
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 3, right: 14),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111114),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.5,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.arrow_clockwise,
                      size: 15,
                      color: Color(0xFFF5F5F7),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // ── Black & Gold Branch Selector ─────────────────────────────────
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF111114),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.25),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        CupertinoIcons.building_2_fill,
                        size: 17,
                        color: Color(0xFFD4AF37),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: () {
                        final list = branchList.isNotEmpty
                            ? branchList
                            : Branch.defaultBranches;
                        final activeId = list.any((b) => b.id == effectiveBranch.id)
                            ? effectiveBranch.id
                            : (list.firstOrNull?.id ?? effectiveBranch.id);
                        return DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: activeId,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF16161B),
                            borderRadius: BorderRadius.circular(14),
                            icon: const Icon(
                              CupertinoIcons.chevron_down,
                              size: 13,
                              color: Color(0xFFD4AF37),
                            ),
                            style: AppTypography.sfPro(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFF5F5F7),
                            ),
                            onChanged: (id) {
                              if (id == null) return;
                              final b = list.firstWhere((b) => b.id == id);
                              _onBranchChanged(b, list);
                            },
                            items: list
                                .map((b) => DropdownMenuItem(
                                      value: b.id,
                                      child: Text(
                                        'TigerBay ${b.title}',
                                        style: AppTypography.sfPro(
                                          fontSize: 15,
                                          color: const Color(0xFFF5F5F7),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                        );
                      }(),
                    ),
                  ],
                ),
              ),

              // ── WebView / Loading / Fallback Body ────────────────────────────
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xFF050507),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(22)),
                    border: Border(
                      top: BorderSide(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.20),
                        width: 0.6,
                      ),
                    ),
                  ),
                  child: _buildBody(venueId, effectiveBranch),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(String? venueId, dynamic selectedBranch) {
    // No branch matched a DMN venue
    if (venueId == null) {
      return Container(
        color: const Color(0xFF050507),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                      width: 0.6,
                    ),
                  ),
                  child: const Icon(
                    CupertinoIcons.calendar_badge_minus,
                    size: 32,
                    color: Color(0xFFD4AF37),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Online Booking Not Available',
                  textAlign: TextAlign.center,
                  style: AppTypography.sfPro(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFF5F5F7),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  selectedBranch != null
                      ? 'Online booking is not currently available for ${selectedBranch.title}. Please call the restaurant directly to make a reservation.'
                      : 'Please select a venue to book a table.',
                  textAlign: TextAlign.center,
                  style: AppTypography.sfPro(
                    fontSize: 14,
                    color: const Color(0xFF8E8E93),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // WebView controller not yet created — show subtle dark loader while microtask fires
    if (_webViewController == null) {
      return Container(
        color: const Color(0xFF050507),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CupertinoActivityIndicator(
              color: Color(0xFFD4AF37),
            ),
            const SizedBox(height: 14),
            Text(
              'Connecting to Access Collins…',
              style: AppTypography.sfPro(
                fontSize: 13,
                color: const Color(0xFF8E8E93),
              ),
            ),
          ],
        ),
      );
    }

    // WebView ready — show it with an overlay loader while page finishes
    return Stack(
      children: [
        WebViewWidget(controller: _webViewController!),
        if (_isLoading)
          Container(
            color: const Color(0xFF050507),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CupertinoActivityIndicator(
                  color: Color(0xFFD4AF37),
                ),
                const SizedBox(height: 14),
                Text(
                  'Preparing reservation suite…',
                  style: AppTypography.sfPro(
                    fontSize: 13,
                    color: const Color(0xFFD4AF37),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
