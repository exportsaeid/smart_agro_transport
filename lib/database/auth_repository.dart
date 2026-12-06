import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'database_helper.dart';

/// Local authentication with PBKDF2-HMAC-SHA256 password storage.
/// Legacy plain-text passwords are accepted only to authenticate an existing
/// user during the one-time forced password migration.
class AuthRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  static const int _iterations = 310000;
  static const int _keyLength = 32;

  Future<bool> hasAnyUsers() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return ((rows.first['c'] as int?) ?? 0) > 0;
  }

  Future<bool> requiresPasswordChange(String username) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'users',
      columns: ['password_change_required'],
      where: 'username = ?',
      whereArgs: [username],
      limit: 1,
    );
    return rows.isNotEmpty && (rows.first['password_change_required'] as int? ?? 0) == 1;
  }

  Future<bool> hasPendingPasswordChanges() async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM users WHERE password_change_required = 1',
    );
    return ((rows.first['c'] as int?) ?? 0) > 0;
  }

  Future<Map<String, dynamic>?> login(String username, String password) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'users',
      where: 'username = ?',
      whereArgs: [username],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final user = Map<String, dynamic>.from(rows.first);
    final stored = (user['password'] as String?) ?? '';
    final valid = stored.startsWith(r'pbkdf2_sha256$')
        ? _verifyPassword(password, stored)
        : _constantTimeEquals(password, stored);
    if (!valid) return null;
    return user;
  }

  Future<bool> createInitialAdmin(String username, String password) async {
    final cleanUsername = username.trim();
    if (cleanUsername.isEmpty || password.length < 4 || await hasAnyUsers()) {
      return false;
    }
    final db = await _dbHelper.database;
    try {
      await db.insert('users', {
        'username': cleanUsername,
        'password': _hashPassword(password),
        'role': 'مدیر سیستم',
        'password_change_required': 0,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> changePassword(String username, String newPassword) async {
    if (newPassword.length < 4) return false;
    final db = await _dbHelper.database;
    final count = await db.update(
      'users',
      {
        'password': _hashPassword(newPassword),
        'password_change_required': 0,
      },
      where: 'username = ?',
      whereArgs: [username],
    );
    return count > 0;
  }

  String _hashPassword(String password) {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final derived = _pbkdf2(utf8.encode(password), salt, _iterations, _keyLength);
    return 'pbkdf2_sha256\$$_iterations\$${base64UrlEncode(salt)}\$${base64UrlEncode(derived)}';
  }

  bool _verifyPassword(String password, String encoded) {
    try {
      final parts = encoded.split(r'$');
      if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;
      final iterations = int.parse(parts[1]);
      if (iterations < 100000 || iterations > 1000000) return false;
      final salt = base64Url.decode(base64Url.normalize(parts[2]));
      final expected = base64Url.decode(base64Url.normalize(parts[3]));
      final actual = _pbkdf2(utf8.encode(password), salt, iterations, expected.length);
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }

  List<int> _pbkdf2(List<int> password, List<int> salt, int iterations, int length) {
    final hmac = Hmac(sha256, password);
    final blocks = (length / 32).ceil();
    final output = <int>[];
    for (var block = 1; block <= blocks; block++) {
      final blockInput = <int>[...salt, (block >> 24) & 0xff, (block >> 16) & 0xff,
        (block >> 8) & 0xff, block & 0xff];
      var u = hmac.convert(blockInput).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      output.addAll(t);
    }
    return output.sublist(0, length);
  }

  bool _constantTimeEquals(String a, String b) {
    final aa = utf8.encode(a);
    final bb = utf8.encode(b);
    var diff = aa.length ^ bb.length;
    final maxLength = max(aa.length, bb.length);
    for (var i = 0; i < maxLength; i++) {
      diff |= (i < aa.length ? aa[i] : 0) ^ (i < bb.length ? bb[i] : 0);
    }
    return diff == 0;
  }
}
