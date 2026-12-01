import 'dart:convert';

import 'package:diacritic/diacritic.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';

/// Shelf identifiers used by the BookWyrm client API.
class BookwyrmShelf {
  static const toRead = 'to-read';
  static const reading = 'reading';
  static const read = 'read';
  static const stoppedReading = 'stopped-reading';
}

String shelfFromStatus(BookStatus status) {
  switch (status) {
    case BookStatus.read:
      return BookwyrmShelf.read;
    case BookStatus.inProgress:
      return BookwyrmShelf.reading;
    case BookStatus.forLater:
      return BookwyrmShelf.toRead;
    case BookStatus.unfinished:
      return BookwyrmShelf.stoppedReading;
  }
}

BookStatus? statusFromShelf(String? shelf) {
  switch (shelf) {
    case BookwyrmShelf.read:
      return BookStatus.read;
    case BookwyrmShelf.reading:
      return BookStatus.inProgress;
    case BookwyrmShelf.toRead:
      return BookStatus.forLater;
    case BookwyrmShelf.stoppedReading:
      return BookStatus.unfinished;
    default:
      return null;
  }
}

/// Openreads stores ratings ×10 (0–50, half stars). Returns null for "no
/// rating" and rounds to the nearest half star (a multiple of 5).
int? normalizeLocalRating(int? rating) {
  if (rating == null || rating <= 0) return null;
  final rounded = ((rating / 5).round() * 5).clamp(5, 50);
  return rounded;
}

/// API rating (0.5–5) to Openreads (5–50).
int? localRatingFromRemote(double? rating) {
  if (rating == null || rating <= 0) return null;
  return normalizeLocalRating((rating * 10).round());
}

/// Openreads rating (5–50) to API (0.5–5).
double? remoteRatingFromLocal(int? rating) {
  final normalized = normalizeLocalRating(rating);
  if (normalized == null) return null;
  return normalized / 10;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Calendar day of a date, as `YYYY-MM-DD`, in the device's time zone.
String? dayOf(DateTime? date) {
  if (date == null) return null;
  final local = date.isUtc ? date.toLocal() : date;
  return '${local.year}-${_two(local.month)}-${_two(local.day)}';
}

DateTime? dateFromDay(String? day) {
  if (day == null || day.isEmpty) return null;
  final parts = day.split('-');
  if (parts.length != 3) return null;
  return DateTime(
      int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

/// One reading, compared by calendar days only.
class ReadingSpan implements Comparable<ReadingSpan> {
  final String? start;
  final String? finish;

  const ReadingSpan(this.start, this.finish);

  factory ReadingSpan.fromKey(String key) {
    final parts = key.split('|');
    return ReadingSpan(
      parts.isNotEmpty && parts[0].isNotEmpty ? parts[0] : null,
      parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null,
    );
  }

  String get key => '${start ?? ''}|${finish ?? ''}';

  bool get isEmpty => start == null && finish == null;

  @override
  int compareTo(ReadingSpan other) => key.compareTo(other.key);

  @override
  bool operator ==(Object other) => other is ReadingSpan && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => key;
}

List<ReadingSpan> _canonical(Iterable<ReadingSpan> spans) {
  final set = spans.where((s) => !s.isEmpty).toSet().toList()..sort();
  return set;
}

List<ReadingSpan> spansFromReadings(List<Reading> readings) => _canonical(
    readings.map((r) => ReadingSpan(dayOf(r.startDate), dayOf(r.finishDate))));

List<ReadingSpan> spansFromReadthroughs(List<RemoteReadthrough> readthroughs) =>
    _canonical(readthroughs.map((r) =>
        ReadingSpan(dayOf(r.startDate), dayOf(r.finishDate ?? r.stoppedDate))));

/// The part of a book that is synced, in a form both sides can be compared
/// in. A null [shelf] means "not on a shelf" (unshelved remotely, or in the
/// trash / deleted locally).
class SyncState {
  final String? shelf;
  final int? rating;
  final List<ReadingSpan> readings;
  final String? review;

  SyncState({
    this.shelf,
    int? rating,
    Iterable<ReadingSpan> readings = const [],
    String? review,
  })  : rating = normalizeLocalRating(rating),
        readings = _canonical(readings),
        review =
            (review == null || review.trim().isEmpty) ? null : review.trim();

  static final empty = SyncState();

  factory SyncState.fromLocal(Book? book, {bool includeReview = true}) {
    if (book == null || book.deleted) return SyncState();
    return SyncState(
      shelf: shelfFromStatus(book.status),
      rating: book.rating,
      readings: spansFromReadings(book.readings),
      review: includeReview ? book.myReview : null,
    );
  }

  factory SyncState.fromRemote(RemoteBook? book, {bool includeReview = true}) {
    if (book == null || book.shelf == null) return SyncState();
    return SyncState(
      shelf: book.shelf,
      rating: localRatingFromRemote(book.rating),
      readings: spansFromReadthroughs(book.readthroughs),
      review: includeReview ? book.review?.content : null,
    );
  }

  factory SyncState.fromJson(Map<String, dynamic> json) {
    return SyncState(
      shelf: json['shelf'] as String?,
      rating: json['rating'] as int?,
      readings: (json['readings'] as List? ?? const [])
          .map((e) => ReadingSpan.fromKey(e as String)),
      review: json['review'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'shelf': shelf,
        'rating': rating,
        'readings': readings.map((r) => r.key).toList(),
        'review': review,
      };

  String encode() => jsonEncode(toJson());

  static SyncState decode(String? value) {
    if (value == null || value.isEmpty) return SyncState();
    return SyncState.fromJson(jsonDecode(value) as Map<String, dynamic>);
  }

  SyncState copyWith({
    String? Function()? shelf,
    int? Function()? rating,
    List<ReadingSpan>? readings,
    String? Function()? review,
  }) {
    return SyncState(
      shelf: shelf != null ? shelf() : this.shelf,
      rating: rating != null ? rating() : this.rating,
      readings: readings ?? this.readings,
      review: review != null ? review() : this.review,
    );
  }

  bool sameReadings(SyncState other) =>
      readings.map((r) => r.key).join(';') ==
      other.readings.map((r) => r.key).join(';');

  @override
  bool operator ==(Object other) =>
      other is SyncState &&
      other.shelf == shelf &&
      other.rating == rating &&
      other.review == review &&
      sameReadings(other);

  @override
  int get hashCode => Object.hash(shelf, rating, review, readings.join(';'));

  @override
  String toString() => encode();
}

/// Three-way merge of one book's state, field by field.
///
/// A field changed on one side only takes that side's value. A field changed
/// on both sides to different values takes the side with the newer change
/// time ([localTime] vs [remoteTime]; the remote side wins a tie or when a
/// time is unknown, because the server is the shared copy).
///
/// When [firstLink] is true the base is unknown (the book was just matched),
/// so readings are joined instead of picked.
SyncState mergeStates({
  required SyncState base,
  required SyncState local,
  required SyncState remote,
  DateTime? localTime,
  DateTime? remoteTime,
  bool firstLink = false,
}) {
  final localWins = localTime != null &&
      (remoteTime == null || localTime.isAfter(remoteTime));

  T pick<T>(T baseValue, T localValue, T remoteValue, bool Function(T, T) eq) {
    final localChanged = !eq(localValue, baseValue);
    final remoteChanged = !eq(remoteValue, baseValue);
    if (localChanged && !remoteChanged) return localValue;
    if (remoteChanged && !localChanged) return remoteValue;
    if (!localChanged && !remoteChanged) return baseValue;
    if (eq(localValue, remoteValue)) return localValue;
    return localWins ? localValue : remoteValue;
  }

  bool same<T>(T a, T b) => a == b;
  bool sameSpans(List<ReadingSpan> a, List<ReadingSpan> b) =>
      a.map((r) => r.key).join(';') == b.map((r) => r.key).join(';');

  final shelf = pick<String?>(base.shelf, local.shelf, remote.shelf, same);

  // Ratings cannot be removed through the API, so clearing one locally while
  // the server still has it falls back to the server's value.
  var rating = pick<int?>(base.rating, local.rating, remote.rating, same);
  if (rating == null && remote.rating != null) rating = remote.rating;

  final readings = firstLink
      ? <ReadingSpan>{...local.readings, ...remote.readings}.toList()
      : pick<List<ReadingSpan>>(
          base.readings, local.readings, remote.readings, sameSpans);

  final review = pick<String?>(base.review, local.review, remote.review, same);

  return SyncState(
    shelf: shelf,
    rating: rating,
    readings: readings,
    review: review,
  );
}

/// Lower-case, accent-free, punctuation-free text for matching titles and
/// authors.
String normalizeForMatch(String? value) {
  if (value == null) return '';
  return removeDiacritics(value.replaceAll('İ', 'i').toLowerCase())
      .replaceAll(RegExp(r'[^a-z0-9ı ]'), ' ')
      .replaceAll('ı', 'i')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Digits (and a trailing X) of an ISBN; null when it is not 10 or 13 long.
String? normalizeIsbn(String? isbn) {
  if (isbn == null) return null;
  final cleaned = isbn.toUpperCase().replaceAll(RegExp(r'[^0-9X]'), '');
  if (cleaned.length != 10 && cleaned.length != 13) return null;
  return cleaned;
}

/// ISBN-10 to ISBN-13, so both forms match each other.
String? isbn13Of(String? isbn) {
  final cleaned = normalizeIsbn(isbn);
  if (cleaned == null) return null;
  if (cleaned.length == 13) return cleaned;
  final core = '978${cleaned.substring(0, 9)}';
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(core[i]) * (i.isEven ? 1 : 3);
  }
  final check = (10 - sum % 10) % 10;
  return '$core$check';
}

String? normalizeOlid(String? olid) {
  if (olid == null || olid.trim().isEmpty) return null;
  final last = olid.trim().split('/').last.toUpperCase();
  return last.isEmpty ? null : last;
}

/// First author's surname-ish token, enough to tell same-titled books apart.
String _authorKey(String? author) {
  final normalized = normalizeForMatch(author?.split(',').first);
  final parts = normalized.split(' ').where((p) => p.isNotEmpty).toList();
  return parts.isEmpty ? '' : parts.last;
}

String titleAuthorKey(String title, String? author) =>
    '${normalizeForMatch(title)}#${_authorKey(author)}';

bool looksLikeSameBook(Book local, RemoteBook remote) {
  final localIsbn = isbn13Of(local.isbn);
  if (localIsbn != null) {
    final remoteIsbns = {isbn13Of(remote.isbn13), isbn13Of(remote.isbn10)}
      ..remove(null);
    if (remoteIsbns.contains(localIsbn)) return true;
  }
  final localOlid = normalizeOlid(local.olid);
  if (localOlid != null && localOlid == normalizeOlid(remote.openlibraryKey)) {
    return true;
  }
  return titleAuthorKey(local.title, local.author) ==
      titleAuthorKey(remote.title, remote.authors.join(', '));
}

/// Readings as Openreads stores them, keeping custom reading times of
/// readings that are still there.
List<Reading> readingsFromSpans(
    List<ReadingSpan> spans, List<Reading> existing) {
  return spans.map((span) {
    final kept = existing.where((r) =>
        dayOf(r.startDate) == span.start && dayOf(r.finishDate) == span.finish);
    if (kept.isNotEmpty) return kept.first;
    return Reading(
      startDate: dateFromDay(span.start),
      finishDate: dateFromDay(span.finish),
    );
  }).toList();
}

String _stripHtml(String? html) {
  if (html == null) return '';
  return html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</p>\s*', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .trim();
}

/// A new local book for a shelved remote book that has no local copy.
Book bookFromRemote(RemoteBook remote, SyncState state, {DateTime? now}) {
  final date = now ?? DateTime.now();
  final description = _stripHtml(remote.description);
  return Book(
    title: remote.title,
    subtitle: remote.subtitle,
    author: remote.authors.join(', '),
    description: description.isEmpty ? null : description,
    status: statusFromShelf(state.shelf) ?? BookStatus.forLater,
    rating: state.rating,
    pages: remote.pages,
    publisher: remote.publishers.isNotEmpty ? remote.publishers.first : null,
    publicationYear: remote.publishedDate?.year,
    isbn: remote.isbn13 ?? remote.isbn10,
    olid: normalizeOlid(remote.openlibraryKey),
    myReview: state.review,
    readings: readingsFromSpans(state.readings, const []),
    dateAdded: remote.shelvedDate?.toLocal() ?? date,
    dateModified: date,
  );
}

/// [book] with the synced fields replaced by [state].
Book applyStateToBook(Book book, SyncState state,
    {bool includeReview = true, DateTime? now}) {
  final status = statusFromShelf(state.shelf) ?? book.status;
  return Book(
    id: book.id,
    title: book.title,
    subtitle: book.subtitle,
    author: book.author,
    description: book.description,
    status: status,
    favourite: book.favourite,
    deleted: book.deleted,
    rating: state.rating,
    pages: book.pages,
    publisher: book.publisher,
    publicationYear: book.publicationYear,
    isbn: book.isbn,
    olid: book.olid,
    tags: book.tags,
    myReview: includeReview ? state.review : book.myReview,
    notes: book.notes,
    cover: book.cover,
    blurHash: book.blurHash,
    bookFormat: book.bookFormat,
    hasCover: book.hasCover,
    readings: readingsFromSpans(state.readings, book.readings),
    dateAdded: book.dateAdded,
    dateModified: now ?? DateTime.now(),
  );
}
