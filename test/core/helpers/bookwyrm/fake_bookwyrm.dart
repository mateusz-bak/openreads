import 'dart:typed_data';

import 'package:openreads/core/helpers/bookwyrm/bookwyrm_api.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_sync.dart';
import 'package:openreads/model/book.dart';

class FakeEdition {
  final int id;
  String title;
  List<String> authors;
  String? isbn13;
  String? cover;
  String? shelf;
  DateTime? shelvedDate;
  double? rating;
  RemoteReview? review;
  List<RemoteReadthrough> readthroughs = [];
  DateTime changed;

  FakeEdition(this.id, this.title,
      {this.authors = const [], this.isbn13, DateTime? changed})
      : changed = changed ?? DateTime.utc(2020);

  RemoteBook toBook() => RemoteBook(
        id: id,
        title: title,
        authors: authors,
        isbn13: isbn13,
        cover: cover,
        shelf: shelf,
        shelvedDate: shelvedDate,
        rating: rating,
        review: review,
        readthroughs: List.of(readthroughs),
      );
}

/// An in-memory BookWyrm that behaves like the client API.
class FakeBookwyrmApi implements BookwyrmApi {
  final Map<int, FakeEdition> editions = {};
  final Map<String, FakeEdition> remoteCatalogue = {};
  final List<String> calls = [];
  DateTime now = DateTime.utc(2026, 6, 1);
  int _nextId = 1000;

  FakeEdition add(int id, String title,
      {List<String> authors = const [], String? isbn13}) {
    return editions[id] =
        FakeEdition(id, title, authors: authors, isbn13: isbn13);
  }

  FakeEdition shelve(FakeEdition e, String shelf,
      {double? rating, List<RemoteReadthrough> readthroughs = const []}) {
    e
      ..shelf = shelf
      ..shelvedDate = now
      ..rating = rating
      ..readthroughs = List.of(readthroughs)
      ..changed = now;
    return e;
  }

  void _touch(FakeEdition e) {
    now = now.add(const Duration(seconds: 1));
    e.changed = now;
  }

  final Map<String, Uint8List> coverFiles = {};

  @override
  Future<Uint8List?> cover(String url) async {
    calls.add('cover $url');
    return coverFiles[url];
  }

  @override
  Future<BookwyrmAccount> me() async =>
      const BookwyrmAccount(id: 1, username: 'reader', handle: 'reader@x');

  @override
  Future<List<RemoteBook>> allBooks({DateTime? updatedSince}) async {
    calls.add('allBooks${updatedSince != null ? '(since)' : ''}');
    return editions.values
        .where((e) => updatedSince == null
            ? e.shelf != null
            : e.changed.isAfter(updatedSince))
        .map((e) => e.toBook())
        .toList();
  }

  @override
  Future<List<BookIdShelf>> bookIds() async => editions.values
      .where((e) => e.shelf != null)
      .map((e) => BookIdShelf(e.id, e.shelf))
      .toList();

  @override
  Future<RemoteBook> book(int id) async {
    calls.add('book $id');
    final e = editions[id];
    if (e == null) throw BookwyrmApiException(404, 'not_found');
    return e.toBook();
  }

  @override
  Future<SearchResults> search({String? query, String? isbn}) async {
    calls.add('search ${isbn ?? query}');
    final local = editions.values.where((e) {
      if (isbn != null) return e.isbn13 == isbn;
      return query!.toLowerCase().contains(e.title.toLowerCase());
    }).map((e) => e.toBook());
    if (local.isNotEmpty) return SearchResults(local: local.toList());
    final remote = remoteCatalogue.entries
        .where((entry) => isbn != null
            ? entry.value.isbn13 == isbn
            : query!.toLowerCase().contains(entry.value.title.toLowerCase()))
        .map((entry) => RemoteSearchResult(
            title: entry.value.title,
            author: entry.value.authors.join(', '),
            remoteId: entry.key));
    return SearchResults(remote: remote.toList());
  }

  @override
  Future<RemoteBook> resolve(String remoteId) async {
    calls.add('resolve $remoteId');
    final e = remoteCatalogue.remove(remoteId)!;
    final id = _nextId++;
    final edition =
        FakeEdition(id, e.title, authors: e.authors, isbn13: e.isbn13);
    editions[id] = edition;
    return edition.toBook();
  }

  @override
  Future<RemoteBook> setStatus(int id, String shelf,
      {String? startDate, String? finishDate, String? stoppedDate}) async {
    calls.add('status $id $shelf');
    final e = editions[id]!;
    if (e.shelf == shelf) return e.toBook();
    final active = e.readthroughs.where((r) => r.isActive).toList();
    if (shelf == 'reading') {
      e.readthroughs.insert(
          0,
          RemoteReadthrough(
              id: _nextId++,
              startDate: DateTime.parse(startDate ?? '2026-06-01'),
              isActive: true,
              updated: now));
    } else if ((shelf == 'read' || shelf == 'stopped-reading')) {
      final date = DateTime.parse(
          (shelf == 'read' ? finishDate : stoppedDate) ?? '2026-06-01');
      if (active.isNotEmpty) {
        final old = active.first;
        e.readthroughs[e.readthroughs.indexOf(old)] = RemoteReadthrough(
            id: old.id,
            startDate: old.startDate,
            finishDate: shelf == 'read' ? date : null,
            stoppedDate: shelf == 'read' ? null : date,
            updated: now);
      } else {
        e.readthroughs.insert(
            0,
            RemoteReadthrough(
                id: _nextId++,
                startDate: startDate != null ? DateTime.parse(startDate) : null,
                finishDate: shelf == 'read' ? date : null,
                stoppedDate: shelf == 'read' ? null : date,
                updated: now));
      }
    }
    e
      ..shelf = shelf
      ..shelvedDate = now;
    _touch(e);
    return e.toBook();
  }

  @override
  Future<void> removeStatus(int id) async {
    calls.add('unshelve $id');
    final e = editions[id]!;
    e.shelf = null;
    _touch(e);
  }

  @override
  Future<RemoteBook> setRating(int id, double rating) async {
    calls.add('rating $id $rating');
    final e = editions[id]!..rating = rating;
    _touch(e);
    return e.toBook();
  }

  @override
  Future<RemoteReview> createReview(int id, String content) async {
    calls.add('review $id');
    final e = editions[id]!;
    e.review = RemoteReview(id: _nextId++, content: content, updated: now);
    _touch(e);
    return e.review!;
  }

  @override
  Future<RemoteReview> updateReview(int reviewId, String content) async {
    calls.add('edit review $reviewId');
    final e = editions.values.firstWhere((e) => e.review?.id == reviewId);
    e.review = RemoteReview(id: reviewId, content: content, updated: now);
    _touch(e);
    return e.review!;
  }

  @override
  Future<void> deleteReview(int reviewId) async {
    calls.add('delete review $reviewId');
    final e = editions.values.firstWhere((e) => e.review?.id == reviewId);
    e.review = null;
    _touch(e);
  }

  @override
  Future<RemoteReadthrough> createReadthrough(int id,
      {String? startDate, String? finishDate, String? stoppedDate}) async {
    calls.add('readthrough $id $startDate $finishDate $stoppedDate');
    final e = editions[id]!;
    final rt = RemoteReadthrough(
      id: _nextId++,
      startDate: startDate != null ? DateTime.parse(startDate) : null,
      finishDate: finishDate != null ? DateTime.parse(finishDate) : null,
      stoppedDate: stoppedDate != null ? DateTime.parse(stoppedDate) : null,
      isActive: finishDate == null && stoppedDate == null,
      updated: now,
    );
    e.readthroughs.insert(0, rt);
    _touch(e);
    return rt;
  }

  @override
  Future<void> deleteReadthrough(int readthroughId) async {
    calls.add('delete readthrough $readthroughId');
    final e = editions.values
        .firstWhere((e) => e.readthroughs.any((r) => r.id == readthroughId));
    e.readthroughs.removeWhere((r) => r.id == readthroughId);
    _touch(e);
  }
}

class FakeLibrary implements LocalLibrary {
  final Map<int, Book> books = {};
  final Map<int, Uint8List> covers = {};

  @override
  Future<void> setCover(Book book, Uint8List bytes) async {
    covers[book.id!] = bytes;
    books[book.id!] = books[book.id!]!.copyWith(hasCover: true);
  }

  int _nextId = 1;

  Book add(Book book) {
    final id = _nextId++;
    return books[id] = book.copyWith(id: id);
  }

  @override
  Future<List<Book>> allBooks() async => books.values.toList();

  @override
  Future<int> insert(Book book) async => add(book).id!;

  @override
  Future<void> update(Book book) async => books[book.id!] = book;
}
