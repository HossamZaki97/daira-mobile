import 'dart:async';
import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Read in main, before the API client exists. Tests and builds without Firebase use the defaults (nothing set).
final remoteSettingsProvider = Provider<RemoteSettings>((_) => const RemoteSettings());

/// Settings kept outside our server, in Firebase Remote Config, so they still work when the server or its
/// domain cannot be reached. How to use them: docs/REMOTE-CONFIG.md.
///
/// - `api_base_url`: another address for the same Daira server (store builds only).
/// - `outage_active`, `outage_message_ar`, `outage_message_en`: shown instead of «Can't reach Daira».
class RemoteSettings {
  const RemoteSettings({this.apiBaseUrl, this.outageActive = false, this.outageMessageAr, this.outageMessageEn});

  factory RemoteSettings.fromJson(Map<String, dynamic> json) => RemoteSettings(
    apiBaseUrl: cleanUrl(json['api_base_url'] as String?),
    outageActive: json['outage_active'] == true,
    outageMessageAr: _text(json['outage_message_ar'] as String?),
    outageMessageEn: _text(json['outage_message_en'] as String?),
  );

  /// `https://host` with nothing after it, or null (empty, plain HTTP or anything odd is ignored).
  final String? apiBaseUrl;
  final bool outageActive;
  final String? outageMessageAr;
  final String? outageMessageEn;

  /// The outage message in the app language (the other language if only one was written), or null.
  String? outageMessage(String lang) {
    if (!outageActive) return null;
    return lang.startsWith('en') ? outageMessageEn ?? outageMessageAr : outageMessageAr ?? outageMessageEn;
  }

  Map<String, dynamic> toJson() => {
    'api_base_url': apiBaseUrl ?? '',
    'outage_active': outageActive,
    'outage_message_ar': outageMessageAr ?? '',
    'outage_message_en': outageMessageEn ?? '',
  };

  static const _storageKey = 'remote_settings';

  /// How long a start may wait for Firebase; after that the last known values are used.
  static const fetchTimeout = Duration(seconds: 2);

  /// Firebase serves cached values for this long; a change in the console reaches phones within it.
  static const refreshInterval = Duration(minutes: 30);

  /// The last values this phone saw (instant), then a fresh fetch of at most [fetchTimeout]. A failed fetch
  /// (no internet, Firebase down) keeps the last values, so a server move keeps working offline from Google too.
  static Future<RemoteSettings> load(SharedPreferences preferences, {required bool firebase}) async {
    var current = cached(preferences);
    if (!firebase) return current;
    try {
      final config = FirebaseRemoteConfig.instance;
      await config.setConfigSettings(
        RemoteConfigSettings(fetchTimeout: fetchTimeout, minimumFetchInterval: refreshInterval),
      );
      await config.fetchAndActivate().timeout(fetchTimeout + const Duration(milliseconds: 500));
      current = RemoteSettings.fromJson({
        'api_base_url': config.getString('api_base_url'),
        'outage_active': config.getBool('outage_active'),
        'outage_message_ar': config.getString('outage_message_ar'),
        'outage_message_en': config.getString('outage_message_en'),
      });
      await preferences.setString(_storageKey, jsonEncode(current.toJson()));
    } catch (error) {
      debugPrint('[remote] kept the last values: $error');
    }
    return current;
  }

  static RemoteSettings cached(SharedPreferences preferences) {
    try {
      final saved = preferences.getString(_storageKey);
      if (saved != null) return RemoteSettings.fromJson(Map<String, dynamic>.from(jsonDecode(saved) as Map));
    } catch (_) {
      // A damaged copy is ignored; the next fetch replaces it.
    }
    return const RemoteSettings();
  }

  static String? cleanUrl(String? value) {
    final uri = Uri.tryParse((value ?? '').trim());
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) return null;
    if (uri.hasQuery || uri.hasFragment || (uri.path.isNotEmpty && uri.path != '/')) return null;
    return uri.origin;
  }

  static String? _text(String? value) {
    final text = (value ?? '').trim();
    return text.isEmpty ? null : text;
  }
}
