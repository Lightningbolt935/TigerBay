import 'dart:convert';
import 'package:flutter/foundation.dart';

@immutable
class Branch {
  final int id;
  final String title;
  final String name;
  final String imageUrl;
  final String? city;
  final String? address;
  final bool isActive;
  final double? latitude;
  final double? longitude;
  final String? phone;
  final String? whatsapp;
  final String? email;
  final String? collinsVenueId;
  final double? geofenceRadiusMeters;
  final String? openingTime;
  final String? closingTime;
  final String? openingHours;
  final Map<String, String> weeklySchedule;
  final List<String> images;
  final List<String> bannerImages;
  final String? description;
  final DateTime? createdAt;
  final String? websiteUrl;
  final String? instagramUrl;
  final String? mapsUrl;

  const Branch({
    required this.id,
    required this.title,
    String? name,
    this.imageUrl = '',
    this.city,
    this.address,
    this.isActive = true,
    this.latitude,
    this.longitude,
    this.phone,
    this.whatsapp,
    this.email,
    this.collinsVenueId,
    this.geofenceRadiusMeters,
    this.openingTime,
    this.closingTime,
    this.openingHours,
    this.weeklySchedule = const {},
    this.websiteUrl,
    this.instagramUrl,
    this.mapsUrl,
    this.images = const [],
    this.bannerImages = const [],
    this.description,
    this.createdAt,
  }) : name = name ?? title;

  /// Address from backend
  String get addressFormatted => address?.trim() ?? '';

  /// Coordinates from backend
  double? get effectiveLatitude => latitude;
  double? get effectiveLongitude => longitude;

  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude != 0.0 &&
      longitude != 0.0;

  /// Phone number from backend
  String get phoneFormatted => phone?.trim() ?? '';

  /// Clean digits for dialer/SMS URLs
  String get cleanPhoneNumber =>
      phoneFormatted.replaceAll(RegExp(r'[^\d+]'), '');

  /// WhatsApp digits from backend (`whatsapp` or `whatsapp_number`)
  String get whatsappNumber =>
      (whatsapp ?? '').trim().replaceAll(RegExp(r'[^\d]'), '');

  /// Direct WhatsApp chat URL built from backend `whatsapp` column
  String whatsappChatUrl({String? customMessage}) {
    final targetPhone = whatsappNumber;
    if (targetPhone.isEmpty) return '';
    final msg = customMessage ??
        (title.isNotEmpty
            ? "Hi I'd like to make an enquiry for $title"
            : "Hi I'd like to make an enquiry");
    final encoded = Uri.encodeComponent(msg);
    return 'https://api.whatsapp.com/send/?phone=$targetPhone&text=$encoded&type=phone_number&app_absent=0';
  }

  /// Website URL from backend
  String get effectiveWebsite => websiteUrl?.trim() ?? '';

  /// Support & booking email address from backend (`email` / `support_email`)
  String get supportEmail => email?.trim() ?? '';

  static const List<String> _orderedDays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// Today's opening & closing hours derived from backend `weekly_schedule` or `opening_hours`
  String get todayHoursFormatted {
    final schedule = weeklySchedule;
    if (schedule.isNotEmpty) {
      final todayName = _orderedDays[DateTime.now().weekday - 1];
      final match =
          schedule[todayName] ?? schedule[todayName.toLowerCase()];
      if (match != null && match.trim().isNotEmpty) {
        return match.trim();
      }
    }
    if (openingHours != null && openingHours!.trim().isNotEmpty) {
      return openingHours!.trim();
    }
    if ((openingTime ?? '').trim().isNotEmpty &&
        (closingTime ?? '').trim().isNotEmpty) {
      return '${openingTime!.trim()} – ${closingTime!.trim()}';
    }
    return '';
  }

  /// Live open/closed calculation based on today's backend schedule or `opening_time`/`closing_time`
  bool get isOpenNow {
    final todayStr = todayHoursFormatted;
    final rangeMatch = RegExp(
      r'(\d{1,2}:\d{2}\s*(?:AM|PM)?)\s*[-–—]\s*(\d{1,2}:\d{2}\s*(?:AM|PM)?)',
      caseSensitive: false,
    ).firstMatch(todayStr);

    final openStr = rangeMatch?.group(1) ?? openingTime;
    final closeStr = rangeMatch?.group(2) ?? closingTime;

    final openMinutes = _parseTimeToMinutes(openStr);
    final closeMinutes = _parseTimeToMinutes(closeStr);

    if (openMinutes != null && closeMinutes != null) {
      final now = DateTime.now();
      final nowMinutes = now.hour * 60 + now.minute;
      if (closeMinutes > openMinutes) {
        return nowMinutes >= openMinutes && nowMinutes < closeMinutes;
      } else {
        // Overnight schedule (e.g. 12:00 PM - 3:00 AM)
        return nowMinutes >= openMinutes || nowMinutes < closeMinutes;
      }
    }
    return isActive;
  }

  String get statusBadgeText {
    if (isOpenNow) return 'OPEN NOW';
    final todayStr = todayHoursFormatted;
    final openMatch = RegExp(
      r'^(\d{1,2}:\d{2}\s*(?:AM|PM)?)',
      caseSensitive: false,
    ).firstMatch(todayStr);
    final openLabel = openMatch?.group(1) ?? openingTime;
    if (openLabel != null && openLabel.trim().isNotEmpty) {
      return 'OPENS AT ${openLabel.trim().toUpperCase()}';
    }
    return 'CLOSED';
  }

  /// Gallery & cover image URLs strictly from backend (`images`, `banner_images`, `image_url`)
  List<String> get effectiveImages {
    final result = <String>[];
    for (final url in images) {
      final trimmed = url.trim();
      if (trimmed.isNotEmpty && !result.contains(trimmed)) {
        result.add(trimmed);
      }
    }
    if (result.isEmpty) {
      for (final url in bannerImages) {
        final trimmed = url.trim();
        if (trimmed.isNotEmpty && !result.contains(trimmed)) {
          result.add(trimmed);
        }
      }
    }
    final cover = imageUrl.trim();
    if (cover.isNotEmpty && !result.contains(cover)) {
      result.insert(0, cover);
    }
    return result;
  }

  /// Google Maps URL from backend `maps_url`, coordinates, or address
  String get googleMapsUrl {
    if (mapsUrl != null && mapsUrl!.trim().isNotEmpty) {
      return mapsUrl!.trim();
    }
    if (hasCoordinates) {
      return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    }
    final query = Uri.encodeComponent(
      addressFormatted.isNotEmpty ? addressFormatted : title,
    );
    return 'https://www.google.com/maps/search/?api=1&query=$query';
  }

  factory Branch.fromJson(Map<String, dynamic> json) {
    List<String> parseImages(dynamic raw) {
      if (raw == null) return [];
      if (raw is List) {
        return raw
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      if (raw is String && raw.trim().isNotEmpty) {
        final str = raw.trim();
        if (str.startsWith('[') && str.endsWith(']')) {
          try {
            final decoded = jsonDecode(str);
            if (decoded is List) {
              return decoded
                  .map((e) => e.toString().trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
            }
          } catch (_) {}
        }
        return str
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return [];
    }

    Map<String, String> parseSchedule(dynamic rawSchedule, String? rawHours) {
      if (rawSchedule is Map) {
        return rawSchedule.map(
          (k, v) => MapEntry(k.toString().trim(), v?.toString().trim() ?? ''),
        );
      }
      if (rawSchedule is String && rawSchedule.trim().startsWith('{')) {
        try {
          final decoded = jsonDecode(rawSchedule.trim());
          if (decoded is Map) {
            return decoded.map(
              (k, v) =>
                  MapEntry(k.toString().trim(), v?.toString().trim() ?? ''),
            );
          }
        } catch (_) {}
      }
      if (rawHours != null && rawHours.trim().isNotEmpty) {
        return _parseOpeningHoursString(rawHours);
      }
      return const {};
    }

    final rawOpeningHours =
        (json['opening_hours'] as String?) ?? (json['hours'] as String?);

    return Branch(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '') ?? 0,
      title: (json['title'] as String?) ?? (json['name'] as String?) ?? '',
      name: (json['name'] as String?) ?? (json['title'] as String?) ?? '',
      imageUrl: (json['image_url'] as String?) ?? '',
      city: json['city'] as String?,
      address: json['address'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      latitude: _parseDouble(json['latitude']),
      longitude: _parseDouble(json['longitude']),
      phone: (json['phone'] as String?) ?? (json['support_phone'] as String?),
      whatsapp: (json['whatsapp'] as String?) ??
          (json['whatsapp_number'] as String?) ??
          (json['support_whatsapp'] as String?),
      email: (json['email'] as String?) ??
          (json['support_email'] as String?) ??
          (json['contact_email'] as String?) ??
          (json['booking_email'] as String?),
      collinsVenueId: json['collins_venue_id'] as String?,
      geofenceRadiusMeters: _parseDouble(json['geofence_radius_meters']),
      openingTime:
          (json['opening_time'] as String?) ?? (json['opens_at'] as String?),
      closingTime:
          (json['closing_time'] as String?) ?? (json['closes_at'] as String?),
      openingHours: rawOpeningHours,
      weeklySchedule: parseSchedule(json['weekly_schedule'], rawOpeningHours),
      websiteUrl: json['website_url'] as String?,
      instagramUrl:
          (json['instagram_url'] as String?) ?? (json['instagram'] as String?),
      mapsUrl: json['maps_url'] as String?,
      images: parseImages(
        json['images'] ??
            json['gallery_images'] ??
            json['photos'] ??
            json['image_urls'],
      ),
      bannerImages: parseImages(json['banner_images']),
      description:
          (json['description'] as String?) ?? (json['about'] as String?),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  /// Parses backend strings like:
  /// "Sun - Thu: 12:00 PM - 3:00 AM | Fri - Sat: 12:00 PM - 4:00 AM"
  /// into a 7-day Monday..Sunday map.
  static Map<String, String> _parseOpeningHoursString(String raw) {
    final result = <String, String>{};
    final segments = raw.split(RegExp(r'\||\n'));
    for (final segment in segments) {
      final idx = segment.indexOf(':');
      if (idx == -1) continue;
      final dayPart = segment.substring(0, idx).trim();
      final timePart = segment.substring(idx + 1).trim();
      if (dayPart.isEmpty || timePart.isEmpty) continue;

      final rangeSplit = dayPart.split(RegExp(r'\s*[-–—]\s*'));
      if (rangeSplit.length == 2) {
        final startIdx = _dayNameToIndex(rangeSplit[0]);
        final endIdx = _dayNameToIndex(rangeSplit[1]);
        if (startIdx != -1 && endIdx != -1) {
          var i = startIdx;
          while (true) {
            result[_orderedDays[i]] = timePart;
            if (i == endIdx) break;
            i = (i + 1) % 7;
          }
          continue;
        }
      }

      final singleIdx = _dayNameToIndex(dayPart);
      if (singleIdx != -1) {
        result[_orderedDays[singleIdx]] = timePart;
      }
    }
    return result;
  }

  static int _dayNameToIndex(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.startsWith('mon')) return 0;
    if (lower.startsWith('tue')) return 1;
    if (lower.startsWith('wed')) return 2;
    if (lower.startsWith('thu')) return 3;
    if (lower.startsWith('fri')) return 4;
    if (lower.startsWith('sat')) return 5;
    if (lower.startsWith('sun')) return 6;
    return -1;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _parseTimeToMinutes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim().toUpperCase();
    final match =
        RegExp(r'^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$').firstMatch(clean);
    if (match == null) return null;
    var hour = int.tryParse(match.group(1)!) ?? 0;
    final minute = int.tryParse(match.group(2)!) ?? 0;
    final period = match.group(3);
    if (period == 'PM' && hour < 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return hour * 60 + minute;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'name': name,
        'image_url': imageUrl,
        'city': city,
        'address': address,
        'is_active': isActive,
        'latitude': latitude,
        'longitude': longitude,
        'phone': phone,
        'whatsapp': whatsapp,
        'whatsapp_number': whatsapp,
        'email': email,
        'collins_venue_id': collinsVenueId,
        'geofence_radius_meters': geofenceRadiusMeters,
        'opening_time': openingTime,
        'closing_time': closingTime,
        'opening_hours': openingHours,
        'weekly_schedule': weeklySchedule,
        'website_url': websiteUrl,
        'instagram_url': instagramUrl,
        'maps_url': mapsUrl,
        'images': images,
        'banner_images': bannerImages,
        'description': description,
        'created_at': createdAt?.toIso8601String(),
      };

  Branch copyWith({
    int? id,
    String? title,
    String? name,
    String? imageUrl,
    String? city,
    String? address,
    bool? isActive,
    double? latitude,
    double? longitude,
    String? phone,
    String? whatsapp,
    String? email,
    String? collinsVenueId,
    double? geofenceRadiusMeters,
    String? openingTime,
    String? closingTime,
    String? openingHours,
    Map<String, String>? weeklySchedule,
    String? websiteUrl,
    String? instagramUrl,
    String? mapsUrl,
    List<String>? images,
    List<String>? bannerImages,
    String? description,
    DateTime? createdAt,
  }) =>
      Branch(
        id: id ?? this.id,
        title: title ?? this.title,
        name: name ?? this.name,
        imageUrl: imageUrl ?? this.imageUrl,
        city: city ?? this.city,
        address: address ?? this.address,
        isActive: isActive ?? this.isActive,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        phone: phone ?? this.phone,
        whatsapp: whatsapp ?? this.whatsapp,
        email: email ?? this.email,
        collinsVenueId: collinsVenueId ?? this.collinsVenueId,
        geofenceRadiusMeters: geofenceRadiusMeters ?? this.geofenceRadiusMeters,
        openingTime: openingTime ?? this.openingTime,
        closingTime: closingTime ?? this.closingTime,
        openingHours: openingHours ?? this.openingHours,
        weeklySchedule: weeklySchedule ?? this.weeklySchedule,
        websiteUrl: websiteUrl ?? this.websiteUrl,
        instagramUrl: instagramUrl ?? this.instagramUrl,
        mapsUrl: mapsUrl ?? this.mapsUrl,
        images: images ?? this.images,
        bannerImages: bannerImages ?? this.bannerImages,
        description: description ?? this.description,
        createdAt: createdAt ?? this.createdAt,
      );

  @override
  bool operator ==(Object other) =>
      other is Branch &&
      other.id == id &&
      other.email == email &&
      other.phone == phone &&
      other.whatsapp == whatsapp &&
      other.address == address &&
      other.title == title &&
      other.openingHours == openingHours;

  @override
  int get hashCode =>
      Object.hash(id, email, phone, whatsapp, address, title, openingHours);

  @override
  String toString() => 'Branch(id: $id, title: $title, email: $email)';

  static const List<Branch> defaultBranches = <Branch>[];
}