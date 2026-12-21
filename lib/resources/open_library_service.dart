import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/ol_author_result.dart';
import 'package:openreads/model/ol_edition_result.dart';
import 'package:openreads/model/ol_search_result.dart';
import 'package:openreads/model/ol_work_result.dart';

class OpenLibraryService {
  static const baseUrl = 'https://openlibrary.org';
  static const coversBaseUrl = 'https://covers.openlibrary.org';
  static const _timeout = Duration(seconds: 30);
  static const _coverTimeout = Duration(seconds: 8);

  Future<OLSearchResult> getResults({
    required String query,
    required int offset,
    required int limit,
    required OLSearchType searchType,
    required String language,
  }) async {
    final searchTypeParam = searchType == OLSearchType.general
        ? 'q'
        : searchType == OLSearchType.author
            ? 'author'
            : searchType == OLSearchType.title
                ? 'title'
                : searchType == OLSearchType.isbn
                    ? 'isbn'
                    : 'q';
    const modeParam = '&mode=everything';
    // no isbn and edition_key, they list every edition and make results 5x bigger
    const fieldsParam =
        '&fields=key,title,subtitle,author_key,author_name,number_of_pages_median,first_publish_year,cover_i,edition_count,series_name,series_position,editions,editions.key,editions.title,editions.subtitle,editions.cover_i,editions.language,editions.publisher,editions.publish_date,editions.isbn';
    final offsetParam = '&offset=$offset';
    final limitParam = '&limit=$limit';
    // editions in this language are preferred
    final languageParam = '&lang=$language';

    final uri = Uri.parse(
      '$baseUrl/search.json?$searchTypeParam=$query$limitParam$offsetParam$modeParam$fieldsParam$languageParam',
    );

    final response = await get(uri);
    return openLibrarySearchResultFromJson(response.body);
  }

  // the work with its first publish year and the matched edition,
  // for queries like edition_key:OL7353617M or isbn:9780140328721
  Future<OLSearchResultDoc?> getWorkByQuery(String query) async {
    const fieldsParam =
        '&fields=key,first_publish_year,editions,editions.key,editions.publish_date,editions.language';

    final uri = Uri.parse('$baseUrl/search.json?q=$query$fieldsParam');

    final response = await get(uri);
    return openLibrarySearchResultFromJson(response.body).docs.firstOrNull;
  }

  Future<List<OLEditionResult>> getEditions({
    required String work,
    required int offset,
    required int limit,
  }) async {
    final uri = Uri.parse(
      '$baseUrl$work/editions.json?limit=$limit&offset=$offset',
    );
    final response = await get(uri);
    // up to 1000 editions, parsing them would freeze the skeletons
    return compute(openLibraryEditionResultsFromJson, response.body);
  }

  Future<OLWorkResult> getWork(String work) async {
    final uri = Uri.parse('$baseUrl/$work.json');
    final response = await get(uri);
    return openLibraryWorkResultFromJson(response.body);
  }

  // covers by ISBN are limited to 100 in 5 minutes, covers from these URLs
  // are not
  Future<Map<String, String>> getCoverUrls(List<String> isbns) async {
    // the response has clean ISBNs, without spaces and with an uppercase X
    final bibkeys = {
      for (final isbn in isbns)
        isbn: 'ISBN:${isbn.toUpperCase().replaceAll(RegExp('[^0-9X]'), '')}',
    };

    final uri = Uri.parse('$baseUrl/api/books').replace(
      queryParameters: {
        'bibkeys': bibkeys.values.join(','),
        'jscmd': 'data',
        'format': 'json',
      },
    );

    final response = await get(uri).timeout(_timeout);

    if (response.statusCode != 200) {
      throw ClientException('Status code ${response.statusCode}', uri);
    }

    final Map<String, dynamic> books = json.decode(response.body);

    return {
      for (final isbn in isbns)
        if (books[bibkeys[isbn]]?['cover']?['large'] case final String url)
          // editions without a cover have id -1
          if (!url.contains('/b/id/-1-')) isbn: url,
    };
  }

  Future<Uint8List?> getCover(String isbn) async {
    try {
      return await getCoverByUrl('$coversBaseUrl/b/isbn/$isbn-L.jpg');
    } catch (e) {
      return null;
    }
  }

  // null when there is no cover, throws when it could not be downloaded
  Future<Uint8List?> getCoverByUrl(String url) async {
    final cover = await _getCoverBytes(url, _coverTimeout).onError(
      // some covers hang, asking again usually helps
      (error, _) => _getCoverBytes(url, _timeout),
      test: (error) => error is TimeoutException,
    );

    // The cover is probably not available
    if (cover.length < 500) return null;

    return cover;
  }

  // the timeout is for a break in the data, not for the whole download,
  // so slow connections are fine
  Future<Uint8List> _getCoverBytes(String url, Duration timeout) async {
    final client = Client();

    try {
      final response =
          await client.send(Request('GET', Uri.parse(url))).timeout(timeout);

      if (response.statusCode == 404) return Uint8List(0);

      if (response.statusCode != 200) {
        throw ClientException('Status code ${response.statusCode}');
      }

      return await ByteStream(response.stream.timeout(timeout)).toBytes();
    } finally {
      client.close();
    }
  }

  Future<OLEditionResult?> getEditionByISBN({
    required String isbn,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/isbn/$isbn.json',
    );

    final response = await get(uri);

    if (response.statusCode == 200) {
      return openLibraryEditionResultFromJson(response.body);
    } else {
      return null;
    }
  }

  Future<OLEditionResult?> getEdition({
    required String key,
  }) async {
    final uri = Uri.parse(
      '$baseUrl$key.json',
    );

    final response = await get(uri);

    if (response.statusCode == 200) {
      return openLibraryEditionResultFromJson(response.body);
    } else {
      return null;
    }
  }

  Future<OLAuthorResult?> getAuthor({
    required String key,
  }) async {
    final uri = Uri.parse(
      '$baseUrl$key.json',
    );

    final response = await get(uri);

    if (response.statusCode == 200) {
      return openLibraryAuthorResultFromJson(response.body);
    } else {
      return null;
    }
  }
}
