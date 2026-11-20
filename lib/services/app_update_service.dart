import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:tigerbay_app/core/config/env_config.dart';
import 'package:tigerbay_app/shared/widgets/app_update_dialog.dart';

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay App Update Information Model
/// ═══════════════════════════════════════════════════════════════════════════
class AppUpdateInfo {
  final bool hasUpdate;
  final String currentVersion;
  final String latestVersion;
  final String? releaseNotes;
  final String storeUrl;
  final bool isForced;

  const AppUpdateInfo({
    required this.hasUpdate,
    required this.currentVersion,
    required this.latestVersion,
    this.releaseNotes,
    required this.storeUrl,
    this.isForced = false,
  });

  @override
  String toString() {
    return 'AppUpdateInfo(hasUpdate: $hasUpdate, current: $currentVersion, latest: $latestVersion, forced: $isForced)';
  }
}

/// ═══════════════════════════════════════════════════════════════════════════
/// TigerBay App Update Service
/// Checks Play Store and App Store for newly published releases and
/// presents a luxury update dialog to members.
/// ═══════════════════════════════════════════════════════════════════════════
class AppUpdateService {
  AppUpdateService._();

  static const String _keyLastDismissedTime = 'tb_update_last_dismissed_time';
  static const String _keyDismissedVersion = 'tb_update_dismissed_version';
  static const int _dismissCooldownMillis = 24 * 60 * 60 * 1000; // 24 hours

  // Cached update info for current session
  static AppUpdateInfo? _cachedUpdateInfo;
  static bool _isChecking = false;

  /// Retrieves the current installed version of the app.
  static Future<String> getCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.isNotEmpty) {
        return info.version;
      }
    } catch (e) {
      debugPrint('[AppUpdateService] Error reading PackageInfo: $e');
    }
    return EnvConfig.appVersion;
  }

  /// Retrieves the current installed build number.
  static Future<String> getCurrentBuildNumber() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.buildNumber.isNotEmpty) {
        return info.buildNumber;
      }
    } catch (_) {}
    return EnvConfig.buildNumber;
  }

  /// Checks whether an update is available on the respective store (or Supabase remote config).
  static Future<AppUpdateInfo?> checkUpdate({bool forceRefresh = false}) async {
    if (kIsWeb) return null; // Web clients always receive the latest deployment

    if (!forceRefresh && _cachedUpdateInfo != null) {
      return _cachedUpdateInfo;
    }

    if (_isChecking) return _cachedUpdateInfo;
    _isChecking = true;

    try {
      final currentVersion = await getCurrentVersion();
      String? latestVersion;
      String? storeUrl;
      String? releaseNotes;
      bool isForced = false;

      // ── 1. Check Store APIs directly ───────────────────────────────────────
      if (Platform.isIOS) {
        final iosStoreData = await _fetchIosStoreVersion();
        if (iosStoreData != null) {
          latestVersion = iosStoreData['version'];
          storeUrl = iosStoreData['storeUrl'];
          releaseNotes = iosStoreData['releaseNotes'];
        }
      } else if (Platform.isAndroid) {
        final androidStoreData = await _fetchAndroidStoreVersion();
        if (androidStoreData != null) {
          latestVersion = androidStoreData['version'];
          storeUrl = androidStoreData['storeUrl'];
        }
      }

      // ── 2. Check Supabase Remote Config / app_versions table (if configured)
      try {
        final platformStr = Platform.isIOS ? 'ios' : 'android';
        final remoteData = await Supabase.instance.client
            .from('app_versions')
            .select()
            .eq('platform', platformStr)
            .maybeSingle();

        if (remoteData != null) {
          final remoteVer = remoteData['latest_version']?.toString();
          if (remoteVer != null && remoteVer.isNotEmpty) {
            // If remote config has a newer version than store scrape, respect remote
            if (latestVersion == null || isVersionNewer(remoteVer, latestVersion)) {
              latestVersion = remoteVer;
            }
            if (remoteData['store_url'] != null) {
              storeUrl = remoteData['store_url'].toString();
            }
            if (remoteData['is_forced'] == true) {
              isForced = true;
            }
            if (remoteData['release_notes'] != null) {
              releaseNotes = remoteData['release_notes'].toString();
            }
          }
        }
      } catch (e) {
        // Table does not exist or unauthenticated; normal fallback to store
        debugPrint('[AppUpdateService] Supabase remote version query skipped: $e');
      }

      // Default store URLs if not populated
      if (storeUrl == null || storeUrl.isEmpty) {
        if (Platform.isIOS) {
          storeUrl = 'https://apps.apple.com/app/tigerbay-international/id${EnvConfig.iosAppId}';
        } else {
          storeUrl = 'https://play.google.com/store/apps/details?id=${EnvConfig.androidPackageName}';
        }
      }

      if (latestVersion == null || latestVersion.isEmpty) {
        debugPrint('[AppUpdateService] Could not resolve store version.');
        _cachedUpdateInfo = null;
        return null;
      }

      final hasUpdate = isVersionNewer(latestVersion, currentVersion);
      debugPrint('[AppUpdateService] Current: $currentVersion, Latest: $latestVersion, HasUpdate: $hasUpdate');

      _cachedUpdateInfo = AppUpdateInfo(
        hasUpdate: hasUpdate,
        currentVersion: currentVersion,
        latestVersion: latestVersion,
        releaseNotes: releaseNotes,
        storeUrl: storeUrl,
        isForced: isForced,
      );

      return _cachedUpdateInfo;
    } catch (e) {
      debugPrint('[AppUpdateService] Check update error: $e');
      return null;
    } finally {
      _isChecking = false;
    }
  }

  /// Compares two semver version strings (e.g. "2.0.1" vs "2.0.0").
  /// Returns true if [storeVersion] is strictly newer than [currentVersion].
  static bool isVersionNewer(String storeVersion, String currentVersion) {
    try {
      final cleanStore = storeVersion.split('+').first.trim();
      final cleanCurrent = currentVersion.split('+').first.trim();

      final storeParts = cleanStore
          .split('.')
          .map((s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();
      final currentParts = cleanCurrent
          .split('.')
          .map((s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
          .toList();

      final maxLength = storeParts.length > currentParts.length
          ? storeParts.length
          : currentParts.length;

      while (storeParts.length < maxLength) {
        storeParts.add(0);
      }
      while (currentParts.length < maxLength) {
        currentParts.add(0);
      }

      for (int i = 0; i < maxLength; i++) {
        if (storeParts[i] > currentParts[i]) return true;
        if (storeParts[i] < currentParts[i]) return false;
      }
      return false;
    } catch (e) {
      debugPrint('[AppUpdateService] Version parse error: $e');
      return false;
    }
  }

  /// Automatically shows the luxury update dialog if an update is available
  /// and the user hasn't recently dismissed it.
  static Future<void> showUpdateDialogIfAvailable(
    BuildContext context, {
    bool forceCheck = false,
  }) async {
    if (kIsWeb || !context.mounted) return;

    final info = await checkUpdate(forceRefresh: forceCheck);
    if (info == null || !info.hasUpdate || !context.mounted) return;

    // Check rate limiting if not forced update
    if (!info.isForced && !forceCheck) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final lastDismissed = prefs.getInt(_keyLastDismissedTime) ?? 0;
        final dismissedVersion = prefs.getString(_keyDismissedVersion);
        final now = DateTime.now().millisecondsSinceEpoch;

        if (dismissedVersion == info.latestVersion &&
            (now - lastDismissed) < _dismissCooldownMillis) {
          debugPrint('[AppUpdateService] Update prompt throttled (dismissed within 24h).');
          return;
        }
      } catch (e) {
        debugPrint('[AppUpdateService] Error reading shared preferences: $e');
      }
    }

    if (!context.mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: !info.isForced,
      barrierColor: Colors.black87,
      builder: (dialogCtx) => AppUpdateDialog(
        updateInfo: info,
        onDismiss: () async {
          Navigator.of(dialogCtx).pop();
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt(_keyLastDismissedTime, DateTime.now().millisecondsSinceEpoch);
            await prefs.setString(_keyDismissedVersion, info.latestVersion);
          } catch (_) {}
        },
        onUpdate: () async {
          await launchStore(info.storeUrl);
        },
      ),
    );
  }

  /// Opens the native store app or fallback web URL.
  static Future<void> launchStore(String storeUrl) async {
    try {
      Uri uri;
      if (Platform.isAndroid) {
        // Try native Google Play Store scheme first
        final marketUri = Uri.parse('market://details?id=${EnvConfig.androidPackageName}');
        if (await canLaunchUrl(marketUri)) {
          await launchUrl(marketUri, mode: LaunchMode.externalApplication);
          return;
        }
        uri = Uri.parse(storeUrl.isNotEmpty
            ? storeUrl
            : 'https://play.google.com/store/apps/details?id=${EnvConfig.androidPackageName}');
      } else if (Platform.isIOS) {
        // Try native App Store scheme first
        final itmsUri = Uri.parse('itms-apps://itunes.apple.com/app/id${EnvConfig.iosAppId}');
        if (await canLaunchUrl(itmsUri)) {
          await launchUrl(itmsUri, mode: LaunchMode.externalApplication);
          return;
        }
        uri = Uri.parse(storeUrl.isNotEmpty
            ? storeUrl
            : 'https://apps.apple.com/app/tigerbay-international/id${EnvConfig.iosAppId}');
      } else {
        uri = Uri.parse(storeUrl);
      }

      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[AppUpdateService] Failed to launch store URL: $e');
    }
  }

  // ── Private Store Scrapers & Lookup ────────────────────────────────────────

  /// Queries the official Apple iTunes Search API for latest published App Store version.
  static Future<Map<String, String>?> _fetchIosStoreVersion() async {
    try {
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        headers: {'User-Agent': 'TigerBay-App/${EnvConfig.appVersion} (iOS)'},
      ));

      // Query UK store first, with fallback to global store
      final urls = [
        'https://itunes.apple.com/gb/lookup?bundleId=${EnvConfig.iosBundleId}',
        'https://itunes.apple.com/lookup?bundleId=${EnvConfig.iosBundleId}',
      ];

      for (final url in urls) {
        try {
          final res = await dio.get(url);
          if (res.statusCode == 200 && res.data != null) {
            final data = res.data is Map ? res.data : jsonDecode(res.data.toString());
            final results = data['results'] as List<dynamic>?;
            if (results != null && results.isNotEmpty) {
              final first = results.first as Map<String, dynamic>;
              final version = first['version']?.toString();
              final trackViewUrl = first['trackViewUrl']?.toString();
              final releaseNotes = first['releaseNotes']?.toString();
              if (version != null && version.isNotEmpty) {
                return {
                  'version': version,
                  'storeUrl': trackViewUrl ??
                      'https://apps.apple.com/app/tigerbay-international/id${EnvConfig.iosAppId}',
                  if (releaseNotes != null) 'releaseNotes': releaseNotes,
                };
              }
            }
          }
        } catch (_) {}
      }
    } catch (e) {
      debugPrint('[AppUpdateService] iOS iTunes lookup error: $e');
    }
    return null;
  }

  /// Scrapes the Google Play Store web listing for current published version.
  static Future<Map<String, String>?> _fetchAndroidStoreVersion() async {
    try {
      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
        headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Accept-Language': 'en-US,en;q=0.9',
        },
      ));

      const url = 'https://play.google.com/store/apps/details?id=${EnvConfig.androidPackageName}&hl=en';
      final res = await dio.get(url);

      if (res.statusCode == 200 && res.data != null) {
        final html = res.data.toString();

        // Regex pattern 1: Standard Play Store JSON data structure [[[ "x.y.z" ]]]
        final reg1 = RegExp(r'\[\[\["([0-9]+\.[0-9]+(?:\.[0-9]+)?)"\]\]');
        final match1 = reg1.firstMatch(html);
        if (match1 != null && match1.group(1) != null) {
          final version = match1.group(1)!;
          return {
            'version': version,
            'storeUrl': 'https://play.google.com/store/apps/details?id=${EnvConfig.androidPackageName}',
          };
        }

        // Regex pattern 2: Quoted semantic version in script tags
        final reg2 = RegExp(r'"([0-9]+\.[0-9]+\.[0-9]+)"');
        for (final m in reg2.allMatches(html)) {
          final v = m.group(1);
          if (v != null && (v.startsWith('1.') || v.startsWith('2.') || v.startsWith('3.'))) {
            return {
              'version': v,
              'storeUrl': 'https://play.google.com/store/apps/details?id=${EnvConfig.androidPackageName}',
            };
          }
        }
      }
    } catch (e) {
      debugPrint('[AppUpdateService] Android Play Store lookup error: $e');
    }
    return null;
  }
}
