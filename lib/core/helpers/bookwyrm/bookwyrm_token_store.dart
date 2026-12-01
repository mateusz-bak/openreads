import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// OAuth tokens for one BookWyrm instance. Never log or print these.
class BookwyrmTokens {
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;

  const BookwyrmTokens({
    required this.accessToken,
    required this.expiresAt,
    this.refreshToken,
  });

  factory BookwyrmTokens.fromTokenResponse(Map<String, dynamic> json,
      {DateTime? now}) {
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    return BookwyrmTokens(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String?,
      expiresAt: (now ?? DateTime.now()).add(Duration(seconds: expiresIn)),
    );
  }

  /// Expired, or about to expire within a minute.
  bool isExpired([DateTime? now]) => !(now ?? DateTime.now())
      .isBefore(expiresAt.subtract(const Duration(minutes: 1)));

  String encode() => jsonEncode({
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': expiresAt.toUtc().toIso8601String(),
      });

  static BookwyrmTokens? decode(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      final json = jsonDecode(value) as Map<String, dynamic>;
      return BookwyrmTokens(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String?,
        expiresAt: DateTime.parse(json['expires_at'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  // Keep tokens out of logs and error messages.
  @override
  String toString() => 'BookwyrmTokens(expiresAt: $expiresAt)';
}

abstract class BookwyrmTokenStore {
  Future<BookwyrmTokens?> read();
  Future<void> write(BookwyrmTokens tokens);
  Future<void> clear();
}

/// Keychain (iOS/macOS), Keystore-backed storage (Android), libsecret (Linux).
class SecureBookwyrmTokenStore implements BookwyrmTokenStore {
  static const _key = 'bookwyrm_tokens';

  final FlutterSecureStorage _storage;

  SecureBookwyrmTokenStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<BookwyrmTokens?> read() async =>
      BookwyrmTokens.decode(await _storage.read(key: _key));

  @override
  Future<void> write(BookwyrmTokens tokens) =>
      _storage.write(key: _key, value: tokens.encode());

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

class MemoryBookwyrmTokenStore implements BookwyrmTokenStore {
  BookwyrmTokens? tokens;

  MemoryBookwyrmTokenStore([this.tokens]);

  @override
  Future<BookwyrmTokens?> read() async => tokens;

  @override
  Future<void> write(BookwyrmTokens tokens) async => this.tokens = tokens;

  @override
  Future<void> clear() async => tokens = null;
}
