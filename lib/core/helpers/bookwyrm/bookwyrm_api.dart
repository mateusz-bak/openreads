import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_auth.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_token_store.dart';

/// A `YYYY-MM-DD` day as sent to the API: noon of that day in the
/// BookWyrm user's time zone. BookWyrm stores dates in UTC; noon keeps the
/// calendar day the same when it is read back on a device whose time zone
/// differs from the account's by less than 12 hours.
String apiDateOf(String day) => day.contains('T') ? day : '${day}T12:00:00';

class BookwyrmApiException implements Exception {
  final int status;
  final String error;
  final String? detail;

  BookwyrmApiException(this.status, this.error, [this.detail]);

  bool get isUnauthorized => status == 401;
  bool get isNotFound => status == 404;

  @override
  String toString() =>
      'BookWyrm API $status $error${detail != null ? ': $detail' : ''}';
}

/// The session ended (refresh token expired or revoked): sign in again.
class BookwyrmSignedOutException implements Exception {
  @override
  String toString() => 'BookWyrm session expired, sign in again';
}

/// The operations the sync engine needs; a fake implements this in tests.
abstract class BookwyrmApi {
  Future<BookwyrmAccount> me();
  Future<List<RemoteBook>> allBooks({DateTime? updatedSince});
  Future<List<BookIdShelf>> bookIds();
  Future<RemoteBook> book(int id);
  Future<SearchResults> search({String? query, String? isbn});
  Future<RemoteBook> resolve(String remoteId);
  Future<RemoteBook> setStatus(int id, String shelf,
      {String? startDate, String? finishDate, String? stoppedDate});
  Future<void> removeStatus(int id);
  Future<RemoteBook> setRating(int id, double rating);
  Future<RemoteReview> createReview(int id, String content);
  Future<RemoteReview> updateReview(int reviewId, String content);
  Future<void> deleteReview(int reviewId);
  Future<RemoteReadthrough> createReadthrough(int id,
      {String? startDate, String? finishDate, String? stoppedDate});
  Future<void> deleteReadthrough(int readthroughId);

  /// Cover image bytes, or null. Only fetched from the instance itself.
  Future<Uint8List?> cover(String url);
}

class HttpBookwyrmApi implements BookwyrmApi {
  final String instance;
  final BookwyrmTokenStore tokenStore;
  final BookwyrmOAuth oauth;
  final http.Client _client;
  final Duration timeout;

  /// Privacy of ratings posted from Openreads. In BookWyrm a rating is a
  /// status, so keep it to the user unless they choose otherwise.
  final String ratingPrivacy;

  BookwyrmTokens? _tokens;
  Future<BookwyrmTokens>? _refreshing;

  HttpBookwyrmApi({
    required this.instance,
    required this.tokenStore,
    BookwyrmOAuth? oauth,
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
    this.ratingPrivacy = 'direct',
  })  : _client = client ?? http.Client(),
        oauth = oauth ??
            BookwyrmOAuth(instance: instance, client: client ?? http.Client());

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$instance/api/v1$path').replace(
          queryParameters: query == null || query.isEmpty ? null : query);

  Future<BookwyrmTokens> _validTokens({bool forceRefresh = false}) async {
    _tokens ??= await tokenStore.read();
    final tokens = _tokens;
    if (tokens == null) throw BookwyrmSignedOutException();
    if (!forceRefresh && !tokens.isExpired()) return tokens;
    return _refreshing ??= _refresh(tokens).whenComplete(() {
      _refreshing = null;
    });
  }

  Future<BookwyrmTokens> _refresh(BookwyrmTokens tokens) async {
    final refreshToken = tokens.refreshToken;
    if (refreshToken == null) throw BookwyrmSignedOutException();
    try {
      final fresh = await oauth.refresh(refreshToken);
      await tokenStore.write(fresh);
      _tokens = fresh;
      return fresh;
    } on BookwyrmAuthException {
      // invalid_grant: the refresh token expired or was revoked.
      await tokenStore.clear();
      _tokens = null;
      throw BookwyrmSignedOutException();
    }
  }

  Future<dynamic> _send(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final tokens = await _validTokens(forceRefresh: attempt > 0);
      final request = http.Request(method, _uri(path, query))
        ..headers['Authorization'] = 'Bearer ${tokens.accessToken}'
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final streamed = await _client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode == 401 && attempt == 0) continue;
      if (response.statusCode == 204 || response.body.isEmpty) {
        if (response.statusCode >= 400) {
          throw BookwyrmApiException(response.statusCode, 'http_error');
        }
        return null;
      }

      dynamic json;
      try {
        json = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw BookwyrmApiException(response.statusCode, 'invalid_response',
            'not JSON (is this a BookWyrm with the client API?)');
      }
      if (response.statusCode >= 400) {
        final map = json is Map ? json : const {};
        if (response.statusCode == 401) throw BookwyrmSignedOutException();
        throw BookwyrmApiException(
          response.statusCode,
          (map['error'] ?? 'http_error').toString(),
          map['detail']?.toString(),
        );
      }
      return json;
    }
    throw BookwyrmSignedOutException();
  }

  Map<String, String> _dates(
          String? startDate, String? finishDate, String? stoppedDate) =>
      {
        if (startDate != null) 'start_date': apiDateOf(startDate),
        if (finishDate != null) 'finish_date': apiDateOf(finishDate),
        if (stoppedDate != null) 'stopped_date': apiDateOf(stoppedDate),
      };

  @override
  Future<BookwyrmAccount> me() async =>
      BookwyrmAccount.fromJson(await _send('GET', '/me'));

  @override
  Future<List<RemoteBook>> allBooks({DateTime? updatedSince}) async {
    final books = <RemoteBook>[];
    var page = 1;
    while (true) {
      final json = await _send('GET', '/books', query: {
        'page': '$page',
        'page_size': '100',
        if (updatedSince != null)
          'updated_since': updatedSince.toUtc().toIso8601String(),
      }) as Map<String, dynamic>;
      books.addAll((json['results'] as List)
          .map((e) => RemoteBook.fromJson(e as Map<String, dynamic>)));
      if (json['next'] != true) break;
      page++;
    }
    return books;
  }

  @override
  Future<List<BookIdShelf>> bookIds() async {
    final json = await _send('GET', '/books/ids') as Map<String, dynamic>;
    return (json['results'] as List)
        .map((e) => BookIdShelf(e['id'] as int, e['shelf'] as String?))
        .toList();
  }

  @override
  Future<RemoteBook> book(int id) async =>
      RemoteBook.fromJson(await _send('GET', '/books/$id'));

  @override
  Future<SearchResults> search({String? query, String? isbn}) async {
    final json = await _send('GET', '/search', query: {
      if (query != null) 'q': query,
      if (isbn != null) 'isbn': isbn,
    }) as Map<String, dynamic>;
    return SearchResults(
      local: (json['local'] as List? ?? const [])
          .map((e) => RemoteBook.fromJson(e as Map<String, dynamic>))
          .toList(),
      remote: (json['remote'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((e) => e['remote_id'] != null)
          .map(RemoteSearchResult.fromJson)
          .toList(),
    );
  }

  @override
  Future<RemoteBook> resolve(String remoteId) async => RemoteBook.fromJson(
      await _send('POST', '/books/resolve', body: {'remote_id': remoteId}));

  @override
  Future<RemoteBook> setStatus(int id, String shelf,
          {String? startDate, String? finishDate, String? stoppedDate}) async =>
      RemoteBook.fromJson(await _send('PUT', '/books/$id/status', body: {
        'status': shelf,
        'post_status': false,
        ..._dates(startDate, finishDate, stoppedDate),
      }));

  @override
  Future<void> removeStatus(int id) async {
    try {
      await _send('DELETE', '/books/$id/status');
    } on BookwyrmApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  @override
  Future<RemoteBook> setRating(int id, double rating) async =>
      RemoteBook.fromJson(await _send('PUT', '/books/$id/rating',
          body: {'rating': rating, 'privacy': ratingPrivacy}));

  @override
  Future<RemoteReview> createReview(int id, String content) async =>
      RemoteReview.fromJson(await _send('POST', '/books/$id/reviews',
          body: {'content': content}));

  @override
  Future<RemoteReview> updateReview(int reviewId, String content) async =>
      RemoteReview.fromJson(await _send('PATCH', '/reviews/$reviewId',
          body: {'content': content}));

  @override
  Future<void> deleteReview(int reviewId) async {
    try {
      await _send('DELETE', '/reviews/$reviewId');
    } on BookwyrmApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  @override
  Future<RemoteReadthrough> createReadthrough(int id,
          {String? startDate, String? finishDate, String? stoppedDate}) async =>
      RemoteReadthrough.fromJson(
          await _send('POST', '/books/$id/readthroughs', body: {
        ..._dates(startDate, finishDate, stoppedDate),
        'is_active': finishDate == null && stoppedDate == null,
      }));

  @override
  Future<void> deleteReadthrough(int readthroughId) async {
    try {
      await _send('DELETE', '/readthroughs/$readthroughId');
    } on BookwyrmApiException catch (e) {
      if (!e.isNotFound) rethrow;
    }
  }

  static const _maxCoverBytes = 5 * 1024 * 1024;

  @override
  Future<Uint8List?> cover(String url) async {
    final uri = Uri.tryParse(url);
    final instanceUri = Uri.parse(instance);
    // Never follow a cover URL to another host: no requests beyond the
    // instance the user signed in to.
    if (uri == null || uri.host != instanceUri.host) return null;
    final response = await _client.get(uri).timeout(timeout);
    final type = response.headers['content-type'] ?? '';
    if (response.statusCode != 200 || !type.startsWith('image/')) return null;
    if (response.bodyBytes.isEmpty ||
        response.bodyBytes.length > _maxCoverBytes) {
      return null;
    }
    return response.bodyBytes;
  }
}
