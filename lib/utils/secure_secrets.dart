import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stores SMTP/app passwords in the operating system's protected storage.
/// Existing values are migrated from SharedPreferences on first read.
class SecureSecrets {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static Future<String?> read(String key) async {
    final stored = await _storage.read(key: key);
    if (stored != null) return stored;

    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(key);
    if (legacy == null || legacy.isEmpty) return null;

    await _storage.write(key: key, value: legacy);
    await prefs.remove(key);
    return legacy;
  }

  static Future<void> write(String key, String value) async {
    await _storage.write(key: key, value: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }

  static Future<void> delete(String key) async {
    await _storage.delete(key: key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
