import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tigerbay_app/core/constants/app_routes.dart';
import 'package:tigerbay_app/core/theme/app_typography.dart';
import 'package:tigerbay_app/shared/widgets/tiger_bay_emblem.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay International — Apple Obsidian Brand Header Widget
/// ═══════════════════════════════════════════════════════════════════════════
class TigerBayBrandHeader extends StatelessWidget {
  final bool showBackButton;
  final List<Widget>? actions;
  final String? subtitle;

  const TigerBayBrandHeader({
    super.key,
    this.showBackButton = false,
    this.actions,
    this.subtitle,
  });

  static const Color _obsidianBg = Color(0xFF050507);
  static const Color _ivoryText = Color(0xFFF5F5F7);
  static const Color _champagne = Color(0xFFD4AF37);
  static const Color _tonalSurface = Color(0xFF111114);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _obsidianBg,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 14,
        left: 20,
        right: 20,
        bottom: 14,
      ),
      child: Row(
        children: [
          if (showBackButton)
            GestureDetector(
              onTap: () {
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                } else {
                  context.go(AppRoutes.home);
                }
              },
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _tonalSurface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 0.5,
                    ),
                  ),
                  child: const Icon(
                    CupertinoIcons.chevron_back,
                    color: _ivoryText,
                    size: 16,
                  ),
                ),
              ),
            ),

          // Softly Blended TigerBay Emblem
          const TigerBayEmblem(size: 38),

          const SizedBox(width: 11),

          // Brand text stack (Unified SF Pro)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'TigerBay',
                style: AppTypography.sfPro(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFE2231A),
                  letterSpacing: -0.6,
                  height: 1.15,
                ),
              ),
              Text(
                (subtitle ?? 'INTERNATIONAL').toUpperCase(),
                style: AppTypography.sfPro(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: _champagne,
                  letterSpacing: 2.0,
                  height: 1.2,
                ),
              ),
            ],
          ),

          const Spacer(),

          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

/// Convenience wrapper that returns a PreferredSizeWidget for use in
/// Scaffold's appBar parameter.
class TigerBayAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool showBackButton;
  final List<Widget>? actions;
  final String? subtitle;

  const TigerBayAppBar({
    super.key,
    this.showBackButton = false,
    this.actions,
    this.subtitle,
  });

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    return TigerBayBrandHeader(
      showBackButton: showBackButton,
      actions: actions,
      subtitle: subtitle,
    );
  }
}
