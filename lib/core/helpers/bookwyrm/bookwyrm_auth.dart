import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_token_store.dart';

class BookwyrmConfig {
  /// Public OAuth client registered on bookwyrm.tr for Openreads. Other
  /// instances register their own app with the same redirect URI.
  static const defaultInstance = 'https://bookwyrm.tr';
  static const defaultClientId = 'bYVOLKzTwNe3dsbRpUInhqkcaf2Iiu0ix1FGHEBc';
  static const callbackScheme = 'openreads';
  static const redirectUri = 'openreads://oauth';
  static const scopes = 'read write';
}

/// `https://host[:port]` without a trailing slash; null when not a valid
/// http(s) URL. Plain http is accepted only for localhost (development).
String? normalizeInstanceUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) return null;
  if (!value.contains('://')) value = 'https://$value';
  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) return null;
  final isLocal = uri.host == 'localhost' || uri.host == '127.0.0.1';
  if (uri.scheme != 'https' && !(uri.scheme == 'http' && isLocal)) {
    return null;
  }
  final port = uri.hasPort ? ':${uri.port}' : '';
  return '${uri.scheme}://${uri.host}$port';
}

class PkcePair {
  final String verifier;
  final String challenge;

  const PkcePair(this.verifier, this.challenge);

  static const _chars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

  factory PkcePair.generate([Random? random]) {
    final rnd = random ?? Random.secure();
    final verifier =
        List.generate(64, (_) => _chars[rnd.nextInt(_chars.length)]).join();
    return PkcePair(verifier, challengeFor(verifier));
  }

  /// S256: base64url(sha256(verifier)) without padding (RFC 7636).
  static String challengeFor(String verifier) => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
}

String randomState([Random? random]) {
  final rnd = random ?? Random.secure();
  return base64Url
      .encode(List<int>.generate(16, (_) => rnd.nextInt(256)))
      .replaceAll('=', '');
}

class BookwyrmAuthException implements Exception {
  final String code;
  final String? detail;

  BookwyrmAuthException(this.code, [this.detail]);

  @override
  String toString() => detail == null ? code : '$code: $detail';
}

/// OAuth 2 authorization code + PKCE against django-oauth-toolkit (`/o/`).
class BookwyrmOAuth {
  final String instance;
  final String clientId;
  final http.Client _client;

  BookwyrmOAuth({
    required this.instance,
    this.clientId = BookwyrmConfig.defaultClientId,
    http.Client? client,
  }) : _client = client ?? http.Client();

  Uri authorizeUrl({required PkcePair pkce, required String state}) {
    return Uri.parse('$instance/o/authorize/').replace(queryParameters: {
      'response_type': 'code',
      'client_id': clientId,
      'redirect_uri': BookwyrmConfig.redirectUri,
      'scope': BookwyrmConfig.scopes,
      'state': state,
      'code_challenge': pkce.challenge,
      'code_challenge_method': 'S256',
    });
  }

  /// Reads the `code` out of the redirect, checking [expectedState].
  String codeFromRedirect(String redirect, String expectedState) {
    final uri = Uri.parse(redirect);
    final params = uri.queryParameters;
    if (params['error'] != null) {
      throw BookwyrmAuthException(
          params['error']!, params['error_description']);
    }
    if (params['state'] != expectedState) {
      throw BookwyrmAuthException('state_mismatch');
    }
    final code = params['code'];
    if (code == null || code.isEmpty) {
      throw BookwyrmAuthException('missing_code');
    }
    return code;
  }

  Future<BookwyrmTokens> exchangeCode(String code, PkcePair pkce) => _token({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': BookwyrmConfig.redirectUri,
        'client_id': clientId,
        'code_verifier': pkce.verifier,
      });

  Future<BookwyrmTokens> refresh(String refreshToken) => _token({
        'grant_type': 'refresh_token',
        'refresh_token': refreshToken,
        'client_id': clientId,
      });

  Future<void> revoke(String token) async {
    try {
      await _client.post(
        Uri.parse('$instance/o/revoke_token/'),
        body: {'token': token, 'client_id': clientId},
      );
    } catch (_) {
      // Signing out locally must work offline too.
    }
  }

  Future<BookwyrmTokens> _token(Map<String, String> form) async {
    final response =
        await _client.post(Uri.parse('$instance/o/token/'), body: form);
    Map<String, dynamic>? json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      json = null;
    }
    if (response.statusCode != 200 || json?['access_token'] == null) {
      // Never include the request (it holds the code/refresh token).
      throw BookwyrmAuthException(
        (json?['error'] ?? 'token_error').toString(),
        json?['error_description']?.toString() ?? 'HTTP ${response.statusCode}',
      );
    }
    return BookwyrmTokens.fromTokenResponse(json!);
  }
}
