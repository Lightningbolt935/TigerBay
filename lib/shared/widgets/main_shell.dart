import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_colors.dart';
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
      if (isExpired) {
        debugPrint('[TigerBay MainShell] Plan expired while in app! Redirecting to membership wall...');
        context.go(AppRoutes.membershipPaywall);
      }
    });

    final currentIndex = _currentIndex(context);

    return Scaffold(
      backgroundColor: AppColors.brandBlack,
      extendBody: true,
      body: widget.child,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Container(
          height: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 32,
                spreadRadius: -4,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.glassBackground,
                  borderRadius: BorderRadius.circular(34),
                  border: Border.all(
                    color: AppColors.glassBorder,
                    width: 0.8,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: List.generate(_items.length, (i) {
                    final item = _items[i];
                    final isSelected = i == currentIndex;

                    return Expanded(
                      child: AppleTouchFeedback(
                        pressedScale: 0.92,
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
                                ? AppColors.gold.withValues(alpha: 0.16)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(24),
                            border: isSelected
                                ? Border.all(
                                    color: AppColors.gold.withValues(alpha: 0.35),
                                    width: 0.8,
                                  )
                                : null,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedScale(
                                duration: const Duration(milliseconds: 200),
                                scale: isSelected ? 1.08 : 1.0,
                                curve: Curves.easeOutBack,
                                child: Icon(
                                  isSelected ? item.activeIcon : item.icon,
                                  size: 22,
                                  color: isSelected
                                      ? AppColors.gold
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                style: AppTypography.caption2.copyWith(
                                  fontSize: 10,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? AppColors.gold
                                      : AppColors.textHint,
                                  letterSpacing: 0.3,
                                ),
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
