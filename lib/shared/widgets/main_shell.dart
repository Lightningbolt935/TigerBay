import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/features/auth/providers/profile_state_provider.dart';
import 'package:tigerbay_app/services/app_update_service.dart';
import 'apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Main Shell (Apple Floating Frosted Glass Dock)
/// ═══════════════════════════════════════════════════════════════════════════
class MainShell extends ConsumerStatefulWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.showUpdateDialogIfAvailable(context);
      }
    });
  }

  static const List<_NavItem> _items = [
    _NavItem(
      label: 'Lounges',
      icon: CupertinoIcons.compass,
      activeIcon: CupertinoIcons.compass_fill,
      route: AppRoutes.home,
    ),
    _NavItem(
      label: "What's On",
      icon: CupertinoIcons.sparkles,
      activeIcon: CupertinoIcons.sparkles,
      route: AppRoutes.whatsOn,
    ),
    _NavItem(
      label: 'Menu',
      icon: CupertinoIcons.book,
      activeIcon: CupertinoIcons.book_fill,
      route: AppRoutes.menu,
    ),
    _NavItem(
      label: 'Wallet',
      icon: CupertinoIcons.creditcard,
      activeIcon: CupertinoIcons.creditcard_fill,
      route: AppRoutes.loyalty,
    ),
    _NavItem(
      label: 'Profile',
      icon: CupertinoIcons.person_crop_circle,
      activeIcon: CupertinoIcons.person_crop_circle_fill,
      route: AppRoutes.profile,
    ),
  ];

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith(AppRoutes.profile)) return 4;
    if (location.startsWith(AppRoutes.loyalty) ||
        location.startsWith(AppRoutes.rewardStore) ||
        location.startsWith(AppRoutes.qrDisplay)) {
      return 3;
    }
    if (location.startsWith(AppRoutes.menu)) return 2;
    if (location.startsWith(AppRoutes.whatsOn) ||
        location.startsWith(AppRoutes.packages)) {
      return 1;
    }
    return 0; // Default to Lounges
  }

  @override
  Widget build(BuildContext context) {
    // ── Navigate to Membership Paywall when Plan Expires while inside shell ───
    ref.listen<bool>(isMembershipExpiredProvider, (previous, isExpired) {
      final profileState = ref.read(profileStateProvider);
      final isActive = profileState.profile?.isMembershipActive ?? true;
      if (previous == false &&
          isExpired &&
          profileState.isReady &&
          profileState.profile != null &&
          !isActive) {
        debugPrint(
            '[TigerBay MainShell] Plan expired while in app! Redirecting to membership wall...');
        context.go(AppRoutes.membershipPaywall);
      }
    });

    final currentIndex = _currentIndex(context);

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      extendBody: true,
      body: widget.child,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 28,
                spreadRadius: -2,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xD80D0D10),
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 0.6,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_items.length, (i) {
                    final item = _items[i];
                    final isSelected = i == currentIndex;

                    return Expanded(
                      child: AppleTouchFeedback(
                        pressedScale: 0.93,
                        onTap: () {
                          if (!isSelected) {
                            HapticFeedback.selectionClick();
                            context.go(item.route);
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white.withValues(alpha: 0.09)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(26),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 200),
                                scale: isSelected ? 1.06 : 1.0,
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  isSelected ? item.activeIcon : item.icon,
                                  size: 21,
                                  color: isSelected
                                      ? const Color(0xFFD4AF37)
                                      : Colors.white.withValues(alpha: 0.48),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                style: AppTypography.sfPro(
                                  fontSize: 10,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? const Color(0xFFF5F5F7)
                                      : Colors.white.withValues(alpha: 0.48),
                                  letterSpacing: -0.1,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
  });
}
