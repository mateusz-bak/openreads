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

  Future<OLSearchResult> getResults({
    required String query,
    required int offset,
    required int limit,
    required OLSearchType searchType,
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
    const fieldsParam =
        '&fields=key,title,subtitle,author_key,author_name,editions,number_of_pages_median,first_publish_year,isbn,edition_key,cover_edition_key,cover_i';
    final offsetParam = '&offset=$offset';
    final limitParam = '&limit=$limit';

    final uri = Uri.parse(
      '$baseUrl/search.json?$searchTypeParam=$query$limitParam$offsetParam$modeParam$fieldsParam',
    );

    final response = await get(uri);
    return openLibrarySearchResultFromJson(response.body);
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
          isbn: url,
    };
  }

  Future<Uint8List?> getCover(String isbn) =>
      getCoverByUrl('$coversBaseUrl/b/isbn/$isbn-L.jpg');

  Future<Uint8List?> getCoverByUrl(String url) async {
    try {
      final response = await get(Uri.parse(url)).timeout(_timeout);

      // If the response is less than 500 bytes,
      // probably the cover is not available
      if (response.bodyBytes.length < 500) return null;

      return response.bodyBytes;
    } catch (e) {
      return null;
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
