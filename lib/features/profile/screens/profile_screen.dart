import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/models/branch_model.dart';
import '../../../data/models/user_model.dart';
import '../../../shared/widgets/apple_touch_feedback.dart';
import '../../../shared/widgets/safe_network_image.dart';
import '../../../shared/widgets/tiger_bay_emblem.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/providers/home_provider.dart';
import '../../../services/biometric_service.dart';
import '../../../services/firebase_phone_auth_service.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../../data/models/booking_model.dart';
import '../../../services/app_update_service.dart';
import '../../../core/config/env_config.dart';
import '../providers/profile_provider.dart';

// ═══════════════════════════════════════════════════════════════════════════
// TigerBay International — Redesigned Profile Screen
// ═══════════════════════════════════════════════════════════════════════════
// Full dark-luxury profile page with:
//  • Hero avatar + name + membership badge
//  • Strips balance card with gold shimmer
//  • Settings tiles for account, legal, sign-out
// NOT an edit form — editing happens via the separate EditProfileScreen.

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileState = ref.watch(profileProvider);
    final branches = ref.watch(branchesProvider);
    final selectedBranch = ref.watch(selectedBranchProvider);
    final bookingsAsync = ref.watch(userBookingsStreamProvider);
    final upcomingCount = bookingsAsync.valueOrNull
            ?.where((b) => b.status == BookingStatus.upcoming)
            .length ??
        0;

    if (profileState.isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF050507),
        body: Center(
          child: CupertinoActivityIndicator(color: Color(0xFFD4AF37)),
        ),
      );
    }

    final profile = profileState.profile;

    return Scaffold(
      backgroundColor: const Color(0xFF050507),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Collapsible Header ──────────────────────────────────────────
          SliverToBoxAdapter(
            child: _ProfileHero(
              profile: profile,
              branches: branches,
              selectedBranch: selectedBranch,
              onBranchTap: () =>
                  _showBranchPicker(context, ref, branches.asData?.value ?? []),
              onEditTap: () => context.push(AppRoutes.editProfile),
            ),
          ),

          // ── Strips Balance Card ─────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: _StripsCard(stripsBalance: profile?.stripsBalance ?? 0),
            ),
          ),

          // ── ACCOUNT section ────────────────────────────────────────────
          const SliverToBoxAdapter(
            child: _SectionLabel('ACCOUNT'),
          ),
          SliverToBoxAdapter(
            child: _SettingsCard(
              tiles: [
                _SettingsTile(
                  icon: CupertinoIcons.person_crop_circle,
                  label: 'Edit Profile',
                  subtitle: profile?.fullName ?? 'Update your details',
                  onTap: () => context.push(AppRoutes.editProfile),
                ),
                _SettingsTile(
                  icon: CupertinoIcons.calendar_badge_plus,
                  label: 'My Reservations',
                  subtitle: upcomingCount > 0
                      ? '$upcomingCount Upcoming ${upcomingCount == 1 ? 'Booking' : 'Bookings'}'
                      : 'View past & upcoming tables',
                  trailing: upcomingCount > 0
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppColors.success.withValues(alpha: 0.4),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$upcomingCount Active',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 14,
                                color: AppColors.success,
                              ),
                            ],
                          ),
                        )
                      : null,
                  onTap: () => context.push(AppRoutes.myBookings),
                ),
                _SettingsTile(
                  icon: CupertinoIcons.bell_fill,
                  label: 'Notifications',
                  subtitle: 'Manage alerts & preferences',
                  onTap: () => context.push(AppRoutes.notificationPrefs),
                ),
                const _SettingsTile(
                  icon: CupertinoIcons.viewfinder,
                  label: 'Face ID & Biometrics',
                  subtitle: 'Quick unlock & VIP security',
                  trailing: _BiometricSwitch(),
                ),
              ],
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // ── MEMBERSHIP section ─────────────────────────────────────────
          const SliverToBoxAdapter(
            child: _SectionLabel('MEMBERSHIP'),
          ),
          SliverToBoxAdapter(
            child: _SettingsCard(
              tiles: [
                _SettingsTile(
                  icon: CupertinoIcons.sparkles,
                  label: 'Manage Membership',
                  subtitle: _membershipLabel(profile),
                  subtitleColor: _membershipColor(profile),
                  onTap: () => context.push(AppRoutes.manageMembership),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MembershipBadge(profile: profile),
                      const SizedBox(width: 4),
                      const Icon(
                        CupertinoIcons.chevron_right,
                        color: AppColors.textHint,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // ── INFORMATION & LEGAL section ────────────────────────────────
          const SliverToBoxAdapter(
            child: _SectionLabel('INFORMATION & LEGAL'),
          ),
          SliverToBoxAdapter(
            child: _SettingsCard(
              tiles: [
                _SettingsTile(
                  icon: CupertinoIcons.shield_lefthalf_fill,
                  label: 'Privacy Policy',
                  labelColor: AppColors.gold,
                  onTap: () => _launch(
                      'https://www.tigerbayshisha.co.uk/privacy-policy.html'),
                ),
                _SettingsTile(
                  icon: CupertinoIcons.doc_text_fill,
                  label: 'Terms & Conditions',
                  labelColor: AppColors.gold,
                  onTap: () => _launch(
                      'https://www.tigerbayshisha.co.uk/terms-conditions.html'),
                ),
                _SettingsTile(
                  icon: CupertinoIcons.house_fill,
                  label: 'House Rules',
                  labelColor: AppColors.gold,
                  onTap: () => _launch(
                      'https://www.tigerbayshisha.co.uk/house-rules.html'),
                ),
              ],
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // Sign Out
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _SignOutButton(onTap: () => _confirmSignOut(context, ref)),
            ),
          ),

          // Delete Account
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: _DeleteAccountButton(
                onTap: () => _showDeleteAccountDialog(context, ref),
              ),
            ),
          ),

          // App version & Update check
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 96),
              child: Center(
                child: FutureBuilder<String>(
                  future: AppUpdateService.getCurrentVersion(),
                  builder: (context, snapshot) {
                    final version = snapshot.data ?? EnvConfig.appVersion;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'TigerBay International v$version (Build ${EnvConfig.buildNumber})',
                          style: AppTypography.sfPro(
                            fontSize: 11.5,
                            color: const Color(0xFF8E8E93),
                          ),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () async {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Checking for updates...'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                            final info = await AppUpdateService.checkUpdate(forceRefresh: true);
                            if (!context.mounted) return;
                            if (info != null && info.hasUpdate) {
                              AppUpdateService.showUpdateDialogIfAvailable(context, forceCheck: true);
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('You are on the latest version (v$version).'),
                                  backgroundColor: const Color(0xFF111114),
                                ),
                              );
                            }
                          },
                          child: Text(
                            'Check for Updates',
                            style: AppTypography.sfPro(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFFD4AF37),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  String _membershipLabel(profile) {
    if (profile == null) return 'No membership';
    if (profile.membershipStatus == 'cancelled') return 'Membership cancelled';
    final status = profile.membershipStatus;
    if (status == 'active') return 'Active member';
    if (status == 'expired') return 'Membership expired';
    return 'Lite (Free)';
  }

  Color _membershipColor(profile) {
    if (profile?.membershipStatus == 'cancelled') return const Color(0xFFE8C55A);
    if (profile?.membershipStatus == 'active') return AppColors.success;
    if (profile?.membershipStatus == 'expired') return AppColors.warning;
    return AppColors.textSecondary;
  }

  void _showBranchPicker(BuildContext context, WidgetRef ref, List branches) {
    final selectedBranch = ref.read(selectedBranchProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111114),
      barrierColor: Colors.black.withValues(alpha: 0.72),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(CupertinoIcons.location_solid,
                    color: Color(0xFFD4AF37), size: 17),
                const SizedBox(width: 8),
                Text(
                  'Select Branch',
                  style: AppTypography.sfPro(
                    color: const Color(0xFFF5F5F7),
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                itemCount: branches.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (ctx, index) {
                  final b = branches[index];
                  final bool isSelected = selectedBranch?.id == b.id;
                  return _BranchTile(
                    name: b.title as String,
                    city: (b.city ?? '') as String,
                    isSelected: isSelected,
                    onTap: () {
                      ref.read(selectedBranchProvider.notifier).changeBranch(b);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _confirmSignOut(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF111114),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 0.5,
          ),
        ),
        title: Text(
          'Sign Out?',
          style: AppTypography.sfPro(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: const Color(0xFFF5F5F7),
          ),
        ),
        content: Text(
          'You will be returned to the login screen.',
          style: AppTypography.sfPro(
            fontSize: 13.5,
            color: const Color(0xFF8E8E93),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(
              'Cancel',
              style: AppTypography.sfPro(
                color: const Color(0xFF8E8E93),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              WidgetsBinding.instance.addPostFrameCallback((_) {
                ref.read(authProvider.notifier).signOut();
              });
            },
            child: Text(
              'Sign Out',
              style: AppTypography.sfPro(
                color: const Color(0xFFFF453A),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Shows the "type DELETE" confirmation dialog.
  ///
  /// The dialog performs the deletion itself and calls [onAccountDeleted]
  /// as soon as the server-side deletion succeeded. Session clearing is
  /// triggered through that callback (not through the dialog's return value),
  /// so the user is always signed out locally even if the dialog was
  /// dismissed or disposed while the deletion was running.
  Future<void> _showDeleteAccountDialog(
      BuildContext context, WidgetRef ref) async {
    // Grab the notifier up-front so we never touch `ref` after this widget
    // might have been disposed.
    final authNotifier = ref.read(authProvider.notifier);

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(
        onAccountDeleted: () {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _clearSessionAfterDeletion(() => authNotifier.signOut());
          });
        },
      ),
    );
  }

  /// Clears every local session after the account has been purged server-side.
  ///
  /// The auth user no longer exists, so a normal (global) sign-out can fail
  /// with an AuthException (session / user not found). Each step is therefore
  /// isolated in its own try/catch so a failure in one never prevents the
  /// others — the user always ends up signed out and routed to login.
  Future<void> _clearSessionAfterDeletion(
      Future<void> Function() appSignOut) async {
    // 1) Wipe the local Supabase session only. `SignOutScope.local` does not
    //    call the server, so it cannot fail because the user is gone.
    try {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } catch (e) {
      debugPrint('[DeleteAccount] Local Supabase sign-out failed: $e');
    }

    // 2) App-level sign-out (your authProvider: clears state, tokens,
    //    biometric flags, triggers the router redirect to login).
    try {
      await appSignOut();
    } catch (e) {
      debugPrint('[DeleteAccount] App sign-out failed: $e');
    }

    // 3) Make sure no Firebase session lingers either.
    try {
      await FirebasePhoneAuthService().signOut();
    } catch (e) {
      debugPrint('[DeleteAccount] Firebase sign-out failed: $e');
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Hero Section
// ═══════════════════════════════════════════════════════════════════════════

class _ProfileHero extends StatelessWidget {
  final UserProfile? profile;
  final AsyncValue<List<Branch>> branches;
  final Branch? selectedBranch;
  final VoidCallback onBranchTap;
  final VoidCallback onEditTap;

  const _ProfileHero({
    required this.profile,
    required this.branches,
    required this.selectedBranch,
    required this.onBranchTap,
    required this.onEditTap,
  });

  @override
  Widget build(BuildContext context) {
    final authUser = Supabase.instance.client.auth.currentUser;
    final displayName =
        (profile?.fullName != null && profile!.fullName!.trim().isNotEmpty)
            ? profile!.fullName!
            : (authUser?.userMetadata?['full_name'] as String? ??
                authUser?.userMetadata?['name'] as String? ??
                authUser?.userMetadata?['user_name'] as String? ??
                'TigerBay Member');
    final displayEmail =
        (profile?.email != null && profile!.email!.trim().isNotEmpty)
            ? profile!.email!
            : (authUser?.email ?? authUser?.userMetadata?['email'] as String?);
    final displayAvatar = profile?.avatarUrl ??
        authUser?.userMetadata?['avatar_url'] as String? ??
        authUser?.userMetadata?['picture'] as String?;
    final initials = profile?.initials ??
        (displayName != 'TigerBay Member' && displayName.isNotEmpty
            ? displayName[0].toUpperCase()
            : '?');

    return Container(
      color: const Color(0xFF050507),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Seamless Obsidian Header (Unboxed Logo + Title + Branch Pill)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  const TigerBayEmblem(
                    size: 38,
                    fallbackIcon: CupertinoIcons.person_fill,
                  ),
                  const SizedBox(width: 11),
                  Text(
                    'Profile',
                    style: AppTypography.sfPro(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: const Color(0xFFF5F5F7),
                    ),
                  ),
                  const Spacer(),
                  branches.when(
                    data: (list) => _BranchPill(
                      label: selectedBranch?.title ?? 'Select Branch',
                      onTap: onBranchTap,
                    ),
                    loading: () => const _BranchPill(label: 'Loading...'),
                    error: (_, __) => const _BranchPill(label: 'Select Branch'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Avatar
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFD4AF37).withValues(alpha: 0.55),
                      width: 1.5,
                    ),
                  ),
                  child: ClipOval(
                    child: SafeNetworkImage(
                      imageUrl: displayAvatar,
                      width: 92,
                      height: 92,
                      fit: BoxFit.cover,
                      fallback: Container(
                        color: const Color(0xFF111114),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: AppTypography.sfPro(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFF5F5F7),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Edit avatar button
                GestureDetector(
                  onTap: onEditTap,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4AF37),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF050507),
                        width: 2,
                      ),
                    ),
                    child: const Icon(CupertinoIcons.camera_fill,
                        size: 13, color: Colors.black),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Name
            Text(
              displayName,
              style: AppTypography.sfPro(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.35,
                color: const Color(0xFFF5F5F7),
              ),
            ),

            const SizedBox(height: 4),

            // Email
            if (displayEmail != null && displayEmail.isNotEmpty)
              Text(
                displayEmail,
                style: AppTypography.sfPro(
                  fontSize: 13.5,
                  color: const Color(0xFF8E8E93),
                ),
              ),

            const SizedBox(height: 10),

            // 6-Digit Member ID
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF111114),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.5,
                ),
              ),
              child: Text(
                'MEMBER ID · ${profile?.formattedMemberCode ?? 'TB-100000'}',
                style: AppTypography.sfPro(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: const Color(0xFFD4AF37),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // Membership tier chip
            _TierChip(profile: profile),

            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Tier chip under the name
// ═══════════════════════════════════════════════════════════════════════════

class _TierChip extends StatelessWidget {
  final dynamic profile;
  const _TierChip({required this.profile});

  @override
  Widget build(BuildContext context) {
    final isActive = profile?.isMembershipActive == true ||
        profile?.membershipStatus == 'active';
    final tierLabel = isActive
        ? 'Tier ${profile?.membershipTierId ?? ''} Member'
        : 'No Active Membership';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFFD4AF37).withValues(alpha: 0.14)
            : const Color(0xFF111114),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive
              ? const Color(0xFFD4AF37).withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive
                ? CupertinoIcons.checkmark_seal_fill
                : CupertinoIcons.lock,
            size: 13,
            color: isActive
                ? const Color(0xFFD4AF37)
                : const Color(0xFF8E8E93),
          ),
          const SizedBox(width: 6),
          Text(
            tierLabel,
            style: AppTypography.sfPro(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isActive
                  ? const Color(0xFFD4AF37)
                  : const Color(0xFF8E8E93),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Strips Balance Card
// ═══════════════════════════════════════════════════════════════════════════

class _StripsCard extends StatelessWidget {
  final int stripsBalance;
  const _StripsCard({required this.stripsBalance});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF111114),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.5,
        ),
      ),
      child: Row(
        children: [
          // Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFD4AF37).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              CupertinoIcons.sparkles,
              color: Color(0xFFD4AF37),
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          // Balance info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STRIPES BALANCE',
                  style: AppTypography.sfPro(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.3,
                    color: const Color(0xFF8E8E93),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$stripsBalance Stripes',
                  style: AppTypography.sfPro(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: const Color(0xFFF5F5F7),
                  ),
                ),
              ],
            ),
          ),
          // Redeem arrow
          const Icon(
            CupertinoIcons.chevron_forward,
            size: 15,
            color: Color(0xFFD4AF37),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Section Label
// ═══════════════════════════════════════════════════════════════════════════

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Text(
        text,
        style: AppTypography.sfPro(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.4,
          color: const Color(0xFF8E8E93),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Settings Card (grouped tiles with hairlines)
// ═══════════════════════════════════════════════════════════════════════════

class _SettingsCard extends StatelessWidget {
  final List<_SettingsTile> tiles;
  const _SettingsCard({required this.tiles});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Column(
          children: [
            for (int i = 0; i < tiles.length; i++) ...[
              tiles[i],
              if (i < tiles.length - 1)
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  color: Colors.white.withValues(alpha: 0.08),
                  indent: 66,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Individual Settings Tile
// ═══════════════════════════════════════════════════════════════════════════

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? subtitleColor;
  final Color? labelColor;
  final VoidCallback? onTap;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.subtitleColor,
    this.labelColor,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // Icon container
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: const Color(0xFFD4AF37), size: 17),
            ),
            const SizedBox(width: 14),
            // Label + subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTypography.sfPro(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: labelColor ?? const Color(0xFFF5F5F7),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle!,
                      style: AppTypography.sfPro(
                        fontSize: 12,
                        color: subtitleColor ?? const Color(0xFF8E8E93),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            // Trailing widget or default chevron
            trailing ??
                (onTap != null
                    ? const Icon(
                        CupertinoIcons.chevron_forward,
                        color: Color(0xFF8E8E93),
                        size: 16,
                      )
                    : const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Membership Badge (trailing widget on the membership tile)
// ═══════════════════════════════════════════════════════════════════════════

class _MembershipBadge extends StatelessWidget {
  final dynamic profile;
  const _MembershipBadge({required this.profile});

  @override
  Widget build(BuildContext context) {
    final isActive = profile?.isMembershipActive == true ||
        profile?.membershipStatus == 'active';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFFD4AF37).withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'ACTIVE' : 'INACTIVE',
        style: AppTypography.sfPro(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: isActive ? const Color(0xFFD4AF37) : const Color(0xFF8E8E93),
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Sign Out Button
// ═══════════════════════════════════════════════════════════════════════════

class _SignOutButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SignOutButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF111114),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(CupertinoIcons.square_arrow_right,
                color: Color(0xFFFF453A), size: 17),
            const SizedBox(width: 8),
            Text(
              'Sign Out',
              style: AppTypography.sfPro(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFF453A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Delete Account Button (below Sign Out)
// ═══════════════════════════════════════════════════════════════════════════

class _DeleteAccountButton extends StatelessWidget {
  final VoidCallback onTap;
  const _DeleteAccountButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppleTouchFeedback(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFFF453A).withValues(alpha: 0.22),
            width: 0.5,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(CupertinoIcons.trash,
                color: const Color(0xFFFF453A).withValues(alpha: 0.85),
                size: 16),
            const SizedBox(width: 8),
            Text(
              'Delete Account',
              style: AppTypography.sfPro(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFFFF453A).withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Delete Account Dialog (type DELETE to confirm)
// ═══════════════════════════════════════════════════════════════════════════

class _DeleteAccountDialog extends StatefulWidget {
  /// Called once the server-side deletion has succeeded. It is invoked even if
  /// the dialog was disposed in the meantime, so the session is always cleared.
  final VoidCallback onAccountDeleted;

  const _DeleteAccountDialog({required this.onAccountDeleted});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  static const String _confirmWord = 'DELETE';
  static const String _appVersion = '1.0.0';

  final TextEditingController _controller = TextEditingController();
  bool _isDeleting = false;
  String? _error;

  bool get _canDelete =>
      !_isDeleting && _controller.text.trim() == _confirmWord;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _deleteAccount() async {
    if (!_canDelete) return;

    // Capture everything that depends on `context` / `widget` BEFORE any
    // `await`, so nothing context-related is read across async gaps.
    final navigator = Navigator.of(context);
    final onDeleted = widget.onAccountDeleted;

    setState(() {
      _isDeleting = true;
      _error = null;
    });

    // 1) Server side: log the request + delete the user (RPC)
    try {
      final platform =
          defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android';

      await Supabase.instance.client.rpc(
        'delete_my_account',
        params: {
          'p_deletion_reason': 'User requested via app profile',
          'p_metadata': {
            'platform': platform,
            'app_version': _appVersion,
            'confirmation_text': _confirmWord,
          },
        },
      );
    } catch (e) {
      debugPrint('[DeleteAccount] Supabase deletion failed: $e');
      if (!mounted) return;
      setState(() {
        _isDeleting = false;
        _error = 'Could not delete your account. Please check your '
            'connection and try again.';
      });
      return;
    }

    // 2) Firebase (phone auth) user — best effort, never blocks the flow
    try {
      await FirebasePhoneAuthService().deleteCurrentUser();
    } catch (e) {
      debugPrint('[DeleteAccount] Firebase user deletion failed: $e');
      try {
        await FirebasePhoneAuthService().signOut();
      } catch (_) {}
    }

    // 3) Close the dialog using the navigator captured before the awaits.
    //    `navigator.mounted` guards against the route having been removed.
    if (navigator.mounted) {
      navigator.pop(true);
    }

    // 4) The account is gone: always clear the local session, regardless of
    //    whether this dialog is still mounted.
    onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDeleting,
      child: AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: AppColors.brandRed.withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        title: Row(
          children: [
            const Icon(CupertinoIcons.exclamationmark_triangle_fill,
                color: AppColors.brandRed, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Delete Account?',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This will permanently delete your account, membership, '
                'Stripes balance and all associated data. This action '
                'cannot be undone.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              RichText(
                text: TextSpan(
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                  children: [
                    const TextSpan(text: 'To confirm, type '),
                    TextSpan(
                      text: _confirmWord,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandRed,
                      ),
                    ),
                    const TextSpan(text: ' below.'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _controller,
                enabled: !_isDeleting,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _deleteAccount(),
                style: GoogleFonts.poppins(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                ),
                cursorColor: AppColors.brandRed,
                decoration: InputDecoration(
                  hintText: 'Type DELETE',
                  hintStyle: GoogleFonts.poppins(
                    color: AppColors.textHint,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                  ),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  disabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: AppColors.brandRed,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.brandRed,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed:
                _isDeleting ? null : () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: _canDelete ? _deleteAccount : null,
            child: _isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.brandRed,
                    ),
                  )
                : Text(
                    'Delete',
                    style: GoogleFonts.poppins(
                      color: _canDelete
                          ? AppColors.brandRed
                          : AppColors.brandRed.withValues(alpha: 0.35),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Branch Pill (top-right location selector)
// ═══════════════════════════════════════════════════════════════════════════

class _BranchPill extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const _BranchPill({required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: const Color(0xFF111114),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.10),
              width: 0.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(CupertinoIcons.location_solid,
                  color: Color(0xFFD4AF37), size: 12),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  label,
                  style: AppTypography.sfPro(
                    color: const Color(0xFFF5F5F7),
                    fontWeight: FontWeight.w500,
                    fontSize: 12.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(CupertinoIcons.chevron_down,
                  color: Color(0xFF8E8E93), size: 11),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// Branch Tile (bottom sheet list item)
// ═══════════════════════════════════════════════════════════════════════════

class _BranchTile extends StatelessWidget {
  final String name, city;
  final bool isSelected;
  final VoidCallback onTap;

  const _BranchTile({
    required this.name,
    required this.city,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? const Color(0xFFD4AF37).withValues(alpha: 0.12)
                : const Color(0xFF16161B),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.08),
              width: isSelected ? 0.8 : 0.5,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTypography.sfPro(
                        color: const Color(0xFFF5F5F7),
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 15,
                      ),
                    ),
                    if (city.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        city,
                        style: AppTypography.sfPro(
                          color: isSelected
                              ? const Color(0xFFD4AF37)
                              : const Color(0xFF8E8E93),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (isSelected)
                Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: Color(0xFFD4AF37),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(CupertinoIcons.checkmark,
                      color: Colors.black, size: 13),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BiometricSwitch extends ConsumerStatefulWidget {
  const _BiometricSwitch();

  @override
  ConsumerState<_BiometricSwitch> createState() => _BiometricSwitchState();
}

class _BiometricSwitchState extends ConsumerState<_BiometricSwitch> {
  bool _isEnabled = false;
  bool _isChecking = true;

  @override
  void initState() {
    super.initState();
    _checkStatus();
  }

  Future<void> _checkStatus() async {
    final bio = ref.read(biometricServiceProvider);
    final enabled = await bio.isBiometricEnabled();
    if (mounted) {
      setState(() {
        _isEnabled = enabled;
        _isChecking = false;
      });
    }
  }

  Future<void> _toggle(bool val) async {
    final bio = ref.read(biometricServiceProvider);
    if (val) {
      final success = await bio.authenticate(
        reason: 'Confirm Face ID / Touch ID to enable biometric unlock.',
      );
      if (success) {
        await bio.setBiometricEnabled(true);
        if (mounted) setState(() => _isEnabled = true);
      }
    } else {
      await bio.setBiometricEnabled(false);
      if (mounted) setState(() => _isEnabled = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const SizedBox(
        width: 32,
        height: 20,
        child: CupertinoActivityIndicator(radius: 8),
      );
    }

    return CupertinoSwitch(
      value: _isEnabled,
      activeTrackColor: AppColors.gold,
      onChanged: _toggle,
    );
  }
}
