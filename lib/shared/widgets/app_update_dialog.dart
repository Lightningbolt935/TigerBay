import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tigerbay_app/services/app_update_service.dart';
import 'package:tigerbay_app/shared/widgets/apple_touch_feedback.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay Luxury App Update Modal Dialog
/// Presents a sleek, gold-accented dialog prompting members to update
/// to the latest store release.
/// ═══════════════════════════════════════════════════════════════════════════
class AppUpdateDialog extends StatelessWidget {
  final AppUpdateInfo updateInfo;
  final VoidCallback onDismiss;
  final VoidCallback onUpdate;

  const AppUpdateDialog({
    super.key,
    required this.updateInfo,
    required this.onDismiss,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final isIOS = Platform.isIOS;
    final storeName = isIOS ? 'App Store' : 'Google Play Store';

    return PopScope(
      canPop: !updateInfo.isForced,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: const Color(0xFF141418),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 36,
                spreadRadius: 4,
                offset: const Offset(0, 16),
              ),
              BoxShadow(
                color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
                blurRadius: 24,
                spreadRadius: -4,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ── Luxury Top Icon Badge ─────────────────────────────────────
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFFD4AF37).withValues(alpha: 0.25),
                        const Color(0xFFB38F26).withValues(alpha: 0.08),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.system_update_rounded,
                      color: Color(0xFFD4AF37),
                      size: 32,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ── Title ───────────────────────────────────────────────────
                Text(
                  'Update Available',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),

                // ── Subtitle ────────────────────────────────────────────────
                Text(
                  'A new version of TigerBay is available on the $storeName. Update now to enjoy the latest features, security improvements, and exclusive member perks.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    height: 1.45,
                    color: Colors.white70,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

                // ── Version Comparison Badges ───────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildVersionPill(
                        label: 'Current',
                        version: 'v${updateInfo.currentVersion}',
                        isNew: false,
                      ),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: const Color(0xFFD4AF37).withValues(alpha: 0.7),
                      ),
                      _buildVersionPill(
                        label: 'Latest',
                        version: 'v${updateInfo.latestVersion}',
                        isNew: true,
                      ),
                    ],
                  ),
                ),

                // ── Release Notes (if available) ────────────────────────────
                if (updateInfo.releaseNotes != null &&
                    updateInfo.releaseNotes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxHeight: 90),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        updateInfo.releaseNotes!,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.white60,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),

                // ── Action Buttons ──────────────────────────────────────────
                Column(
                  children: [
                    // Primary: Update Now
                    AppleTouchFeedback(
                      pressedScale: 0.96,
                      onTap: onUpdate,
                      child: Container(
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE8C55A),
                              Color(0xFFD4AF37),
                              Color(0xFFB38F26),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                                color: Color(0xFF0F0F13),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Update on $storeName',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0F0F13),
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Secondary: Later (only if not forced)
                    if (!updateInfo.isForced) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: onDismiss,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white60,
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                        ),
                        child: Text(
                          'Remind Me Later',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: Colors.white54,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVersionPill({
    required String label,
    required String version,
    required bool isNew,
  }) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: GoogleFonts.poppins(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: isNew ? const Color(0xFFD4AF37) : Colors.white38,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isNew
                ? const Color(0xFFD4AF37).withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isNew
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
                  : Colors.white.withValues(alpha: 0.1),
            ),
          ),
          child: Text(
            version,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: isNew ? FontWeight.w700 : FontWeight.w500,
              color: isNew ? const Color(0xFFF5E6BE) : Colors.white70,
            ),
          ),
        ),
      ],
    );
  }
}
