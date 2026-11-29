import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Client-only preferences stored in secure storage.
///
/// Nothing here is sent to the server: theme, auto-lock and share TTL are
/// device-local choices made inside the zero-knowledge boundary.
class PreferencesService {
  static const _storage = FlutterSecureStorage();
  static const _themeKey = 'cv_theme_mode';
  static const _autoLockKey = 'cv_auto_lock_minutes';
  static const _shareTtlKey = 'cv_share_ttl_hours';
  static const _shareLinksKey = 'cv_share_links_v1';

  /// One of `dark`, `light` or `system`. Defaults to `dark`.
  static Future<String> getThemeMode() async =>
      (await _storage.read(key: _themeKey)) ?? 'dark';

  static Future<void> setThemeMode(String value) =>
      _storage.write(key: _themeKey, value: value);

  /// Minutes of inactivity before the master key is dropped; `0` disables it.
  static Future<int> getAutoLockMinutes() async {
    final v = await _storage.read(key: _autoLockKey);
    return int.tryParse(v ?? '') ?? 15;
  }

  static Future<void> setAutoLockMinutes(int value) =>
      _storage.write(key: _autoLockKey, value: '$value');

  /// Default expiry, in hours, offered when creating a share (default 7 days).
  static Future<int> getShareTtlHours() async {
    final v = await _storage.read(key: _shareTtlKey);
    return int.tryParse(v ?? '') ?? 168;
  }

  static Future<void> setShareTtlHours(int value) =>
      _storage.write(key: _shareTtlKey, value: '$value');

  /// Public documentation site used by the help links in the UI.
  static Future<String> docsUrl() async =>
      'https://cryptavault.dhruvmulani.com/docs';

  /// Full share capabilities (key + original metadata) saved on this device.
  ///
  /// These are client-only records: the server never receives the fragment,
  /// but a recipient who opens the full link once can reopen it from their
  /// inbox later with the exact file name and decryption key.
  static Future<Map<String, String>> shareLinks() async {
    final raw = await _storage.read(key: _shareLinksKey);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return <String, String>{};
    }
  }

  static Future<String?> shareLinkForToken(String token) async {
    if (token.isEmpty) return null;
    return (await shareLinks())[token];
  }

  static Future<void> rememberShareLink(String token, String link) async {
    final trimmed = link.trim();
    if (token.isEmpty || trimmed.isEmpty) return;
    final links = await shareLinks();
    links[token] = trimmed;
    // Keep the store bounded; the oldest saved capability is evicted first.
    while (links.length > 200) {
      links.remove(links.keys.first);
    }
    await _storage.write(key: _shareLinksKey, value: jsonEncode(links));
  }
}
