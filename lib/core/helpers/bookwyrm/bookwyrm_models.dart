// Data objects returned by the BookWyrm client API (/api/v1).
// See doc/bookwyrm-sync.md for the contract this follows.

DateTime? _parseDate(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

class BookwyrmAccount {
  final int id;
  final String username;
  final String handle;
  final String? displayName;
  final String? avatar;

  const BookwyrmAccount({
    required this.id,
    required this.username,
    required this.handle,
    this.displayName,
    this.avatar,
  });

  factory BookwyrmAccount.fromJson(Map<String, dynamic> json) {
    return BookwyrmAccount(
      id: json['id'] as int,
      username: (json['username'] ?? '') as String,
      handle: (json['handle'] ?? json['username'] ?? '') as String,
      displayName: json['display_name'] as String?,
      avatar: json['avatar'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'handle': handle,
        'display_name': displayName,
        'avatar': avatar,
      };
}

class RemoteReadthrough {
  final int id;
  final DateTime? startDate;
  final DateTime? finishDate;
  final DateTime? stoppedDate;
  final bool isActive;
  final DateTime? updated;

  const RemoteReadthrough({
    required this.id,
    this.startDate,
    this.finishDate,
    this.stoppedDate,
    this.isActive = false,
    this.updated,
  });

  factory RemoteReadthrough.fromJson(Map<String, dynamic> json) {
    return RemoteReadthrough(
      id: json['id'] as int,
      startDate: _parseDate(json['start_date']),
      finishDate: _parseDate(json['finish_date']),
      stoppedDate: _parseDate(json['stopped_date']),
      isActive: json['is_active'] == true,
      updated: _parseDate(json['updated']),
    );
  }
}

class RemoteReview {
  final int id;
  final String? name;
  final String? content;
  final DateTime? updated;

  const RemoteReview({
    required this.id,
    this.name,
    this.content,
    this.updated,
  });

  factory RemoteReview.fromJson(Map<String, dynamic> json) {
    return RemoteReview(
      id: json['id'] as int,
      name: json['name'] as String?,
      content: json['content'] as String?,
      updated: _parseDate(json['updated']),
    );
  }
}

class RemoteBook {
  final int id;
  final String title;
  final String? subtitle;
  final List<String> authors;
  final String? description;
  final String? isbn13;
  final String? isbn10;
  final String? openlibraryKey;
  final int? pages;
  final List<String> publishers;
  final DateTime? publishedDate;
  final String? cover;

  /// Token user's state. Null for plain catalogue results (search).
  final String? shelf;
  final DateTime? shelvedDate;
  final double? rating;
  final RemoteReview? review;
  final List<RemoteReadthrough> readthroughs;

  const RemoteBook({
    required this.id,
    required this.title,
    this.subtitle,
    this.authors = const [],
    this.description,
    this.isbn13,
    this.isbn10,
    this.openlibraryKey,
    this.pages,
    this.publishers = const [],
    this.publishedDate,
    this.cover,
    this.shelf,
    this.shelvedDate,
    this.rating,
    this.review,
    this.readthroughs = const [],
  });

  factory RemoteBook.fromJson(Map<String, dynamic> json) {
    final authors = (json['authors'] as List? ?? const [])
        .map((a) => a is Map ? (a['name'] ?? '').toString() : a.toString())
        .where((name) => name.isNotEmpty)
        .toList();

    return RemoteBook(
      id: json['id'] as int,
      title: (json['title'] ?? '') as String,
      subtitle: json['subtitle'] as String?,
      authors: authors,
      description: json['description'] as String?,
      isbn13: json['isbn_13'] as String?,
      isbn10: json['isbn_10'] as String?,
      openlibraryKey: json['openlibrary_key'] as String?,
      pages: json['pages'] as int?,
      publishers: (json['publishers'] as List? ?? const [])
          .map((p) => p.toString())
          .toList(),
      publishedDate: _parseDate(json['published_date']),
      cover: json['cover'] as String?,
      shelf: json['shelf'] as String?,
      shelvedDate: _parseDate(json['shelved_date']),
      rating: (json['rating'] as num?)?.toDouble(),
      review: json['review'] is Map<String, dynamic>
          ? RemoteReview.fromJson(json['review'] as Map<String, dynamic>)
          : null,
      readthroughs: (json['readthroughs'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RemoteReadthrough.fromJson)
          .toList(),
    );
  }

  /// Latest change time BookWyrm reports for the user's state on this book.
  DateTime? get updated {
    final times = <DateTime>[
      if (shelvedDate != null) shelvedDate!,
      if (review?.updated != null) review!.updated!,
      for (final r in readthroughs)
        if (r.updated != null) r.updated!,
    ];
    if (times.isEmpty) return null;
    return times.reduce((a, b) => a.isAfter(b) ? a : b);
  }
}

/// A search hit that is not in the instance's catalogue yet.
class RemoteSearchResult {
  final String title;
  final String? author;
  final String remoteId;

  const RemoteSearchResult({
    required this.title,
    required this.remoteId,
    this.author,
  });

  factory RemoteSearchResult.fromJson(Map<String, dynamic> json) {
    return RemoteSearchResult(
      title: (json['title'] ?? '') as String,
      author: json['author'] as String?,
      remoteId: json['remote_id'] as String,
    );
  }
}

class SearchResults {
  final List<RemoteBook> local;
  final List<RemoteSearchResult> remote;

  const SearchResults({this.local = const [], this.remote = const []});
}

class BookIdShelf {
  final int id;
  final String? shelf;

  const BookIdShelf(this.id, this.shelf);
}
