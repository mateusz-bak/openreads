import 'dart:convert';
import 'package:openreads/core/constants/enums/enums.dart';

OLEditionResult openLibraryEditionResultFromJson(String str) =>
    OLEditionResult.fromJson(json.decode(str));

List<OLEditionResult> openLibraryEditionResultsFromJson(String str) =>
    List<OLEditionResult>.from(
      json.decode(str)["entries"].map((x) => OLEditionResult.fromJson(x)),
    );

class OLEditionResult {
  OLEditionResult({
    this.publishers,
    this.numberOfPages,
    this.isbn10,
    this.covers,
    this.key,
    this.authors,
    this.ocaid,
    this.contributions,
    this.languages,
    this.classifications,
    this.sourceRecords,
    this.title,
    this.subtitle,
    this.identifiers,
    this.isbn13,
    this.localId,
    this.publishDate,
    this.works,
    this.type,
    this.latestRevision,
    this.revision,
    this.created,
    this.lastModified,
    this.physicalFormat,
    this.description,
  });

  final List<String>? publishers;
  final int? numberOfPages;
  final List<String>? isbn10;
  final List<int?>? covers;
  final String? key;
  final List<Author>? authors;
  final String? ocaid;
  final List<String>? contributions;
  final List<Type>? languages;
  final Classifications? classifications;
  final List<String>? sourceRecords;
  final String? title;
  final String? subtitle;
  final Identifiers? identifiers;
  final List<String>? isbn13;
  final List<String>? localId;
  final String? publishDate;
  final List<Type>? works;
  final Type? type;
  final int? latestRevision;
  final int? revision;
  final Created? created;
  final Created? lastModified;
  final BookFormat? physicalFormat;
  final String? description;

  // Open Library uses -1 for a missing cover
  int? get cover => covers?.nonNulls.where((id) => id > 0).firstOrNull;

  String? get languageCode =>
      languages?.firstOrNull?.key?.replaceAll('/languages/', '');

  // dates come in many formats, like "January 1, 2000" or "2000-01"
  String? get year {
    final date = publishDate;
    if (date == null) return null;

    return RegExp(r'\d{4}').firstMatch(date)?.group(0) ?? date;
  }

  factory OLEditionResult.fromJson(Map<String, dynamic> json) {
    return OLEditionResult(
      publishers: json["publishers"] == null
          ? null
          : List<String>.from(json["publishers"].map((x) => x)),
      numberOfPages: json["number_of_pages"],
      isbn10: json["isbn_10"] == null
          ? null
          : List<String>.from(json["isbn_10"].map((x) => x)),
      covers: json["covers"] == null
          ? null
          : List<int?>.from(json["covers"].map((x) => x)),
      key: json["key"],
      authors: json["authors"] == null
          ? null
          : List<Author>.from(json["authors"].map((x) => Author.fromJson(x))),
      ocaid: json["ocaid"],
      contributions: json["contributions"] == null
          ? null
          : List<String>.from(json["contributions"].map((x) => x)),
      languages: json["languages"] == null
          ? null
          : List<Type>.from(json["languages"].map((x) => Type.fromJson(x))),
      classifications: json["classifications"] == null
          ? null
          : Classifications.fromJson(json["classifications"]),
      sourceRecords: json["source_records"] == null
          ? null
          : List<String>.from(json["source_records"].map((x) => x)),
      title: json["title"],
      subtitle: json["subtitle"],
      identifiers: json["identifiers"] == null
          ? null
          : Identifiers.fromJson(json["identifiers"]),
      isbn13: json["isbn_13"] == null
          ? null
          : List<String>.from(json["isbn_13"].map((x) => x)),
      localId: json["local_id"] == null
          ? null
          : List<String>.from(json["local_id"].map((x) => x)),
      publishDate: json["publish_date"],
      works: json["works"] == null
          ? null
          : List<Type>.from(json["works"].map((x) => Type.fromJson(x))),
      type: json["type"] == null ? null : Type.fromJson(json["type"]),
      latestRevision: json["latest_revision"],
      revision: json["revision"],
      created:
          json["created"] == null ? null : Created.fromJson(json["created"]),
      lastModified: json["last_modified"] == null
          ? null
          : Created.fromJson(json["last_modified"]),
      physicalFormat: _parseFormat(json['physical_format']),
      description: json["description"] is Map
          ? json["description"]["value"]
          : json["description"],
    );
  }

  // free text, like "paperback", "Mass Market Paperback" or "Audio CD"
  static BookFormat? _parseFormat(dynamic value) {
    if (value is! String) return null;
    final format = value.toLowerCase();

    if (format.contains('paperback')) return BookFormat.paperback;
    if (format.contains('hardcover')) return BookFormat.hardcover;
    if (['ebook', 'e-book', 'epub'].any(format.contains)) {
      return BookFormat.ebook;
    }
    if (['audio', 'cd', 'cassette', 'mp3'].any(format.contains)) {
      return BookFormat.audiobook;
    }

    return null;
  }

  factory OLEditionResult.fromSearchJson(Map<String, dynamic> json) {
    final isbns = List<String>.from(json["isbn"] ?? []);

    return OLEditionResult(
      key: json["key"],
      title: json["title"],
      subtitle: json["subtitle"],
      covers: json["cover_i"] == null ? null : [json["cover_i"]],
      languages: json["language"] == null
          ? null
          : List<Type>.from(
              json["language"].map((x) => Type(key: '/languages/$x')),
            ),
      publishers: json["publisher"] == null
          ? null
          : List<String>.from(json["publisher"].map((x) => x)),
      publishDate: (json["publish_date"] as List?)?.firstOrNull,
      isbn13: isbns.where((isbn) => isbn.length == 13).toList(),
      isbn10: isbns.where((isbn) => isbn.length == 10).toList(),
    );
  }
}

class Type {
  Type({
    this.key,
  });

  final String? key;

  factory Type.fromJson(Map<String, dynamic> json) => Type(
        key: json["key"],
      );
}

class Classifications {
  Classifications();

  factory Classifications.fromJson(Map<String, dynamic> json) =>
      Classifications();
}

class Author {
  Author({
    this.key,
    this.name,
  });

  final String? key;
  final String? name;

  factory Author.fromJson(Map<String, dynamic> json) => Author(
        key: json["key"],
      );
}

class Created {
  Created({
    this.type,
    this.value,
  });

  final String? type;
  final String? value;

  factory Created.fromJson(Map<String, dynamic> json) => Created(
        type: json["type"],
        value: json["value"],
      );
}

class Identifiers {
  Identifiers({
    this.goodreads,
    this.librarything,
  });

  final List<String>? goodreads;
  final List<String>? librarything;

  factory Identifiers.fromJson(Map<String, dynamic> json) => Identifiers(
        goodreads: json["goodreads"] == null
            ? null
            : List<String>.from(json["goodreads"].map((x) => x)),
        librarything: json["librarything"] == null
            ? null
            : List<String>.from(json["librarything"].map((x) => x)),
      );
}
