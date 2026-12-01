import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_link_store.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_sync.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';

import 'fake_bookwyrm.dart';

Book _book(String title,
        {String author = 'Author',
        BookStatus status = BookStatus.forLater,
        int? rating,
        String? isbn,
        List<Reading> readings = const [],
        String? review,
        DateTime? modified}) =>
    Book(
      title: title,
      author: author,
      status: status,
      rating: rating,
      isbn: isbn,
      readings: List.of(readings),
      myReview: review,
      dateAdded: DateTime(2026),
      dateModified: modified ?? DateTime(2026),
    );

void main() {
  late FakeBookwyrmApi api;
  late FakeLibrary library;
  late MemoryBookLinkStore links;
  late DateTime clock;

  BookwyrmSyncEngine engine({bool reviews = false}) => BookwyrmSyncEngine(
        api: api,
        library: library,
        links: links,
        syncReviews: reviews,
        clock: () => clock,
      );

  setUp(() {
    api = FakeBookwyrmApi();
    library = FakeLibrary();
    links = MemoryBookLinkStore();
    clock = DateTime.utc(2026, 6, 1, 12);
  });

  test('first sync pulls remote shelves into new local books', () async {
    api.shelve(
      api.add(1, 'Remote Read', authors: ['R. Author']),
      'read',
      rating: 4.5,
      readthroughs: [
        RemoteReadthrough(
            id: 10,
            startDate: DateTime(2026, 1, 1),
            finishDate: DateTime(2026, 1, 15)),
      ],
    );
    api.add(2, 'Not shelved');

    final result = await engine().run();

    expect(result.created, 1);
    expect(result.completedAt, clock);
    final book = library.books.values.single;
    expect(book.title, 'Remote Read');
    expect(book.status, BookStatus.read);
    expect(book.rating, 45);
    expect(book.readings.single.finishDate, DateTime(2026, 1, 15));
    expect(links.links.values.single.editionId, 1);
  });

  test('covers are downloaded for books without one', () async {
    final e = api.shelve(api.add(1, 'With Cover'), 'to-read');
    e.cover = 'https://bookwyrm.test/images/covers/1.jpg';
    api.coverFiles[e.cover!] = Uint8List.fromList([1, 2, 3]);
    final linked =
        api.shelve(api.add(2, 'Local Copy', authors: ['Author']), 'read');
    linked.cover = 'https://bookwyrm.test/images/covers/2.jpg';
    api.coverFiles[linked.cover!] = Uint8List.fromList([4]);
    library.add(_book('Local Copy', status: BookStatus.read));

    final result = await engine().run();

    expect(result.covers, 2);
    expect(library.covers.length, 2);
    expect(library.books.values.every((b) => b.hasCover), isTrue);

    // A book synced before covers existed gets its cover on a later run.
    api.now = DateTime.utc(2026, 6, 2);
    final third = api.shelve(api.add(3, 'Later', authors: ['Z']), 'to-read');
    final last = (await engine().run(lastSync: result.completedAt)).completedAt;
    final link = links.links.values.firstWhere((l) => l.editionId == 3);
    links.links[link.localId] = link.copyWith(coverChecked: false);
    library.books[link.localId] =
        library.books[link.localId]!.copyWith(hasCover: false);
    third.cover = 'https://bookwyrm.test/images/covers/3.jpg';
    api.coverFiles[third.cover!] = Uint8List.fromList([5]);
    await engine().run(lastSync: last);
    expect(library.books[link.localId]!.hasCover, isTrue);

    // Not fetched again once a book has a cover.
    api.calls.clear();
    await engine().run(lastSync: result.completedAt);
    expect(api.calls.where((c) => c.startsWith('cover')), isEmpty);
  });

  test('first sync pushes local books found by ISBN', () async {
    api.add(5, 'Local Book', isbn13: '9780306406157');
    library.add(_book('Local Book',
        isbn: '0-306-40615-2',
        status: BookStatus.read,
        rating: 40,
        readings: [
          Reading(
              startDate: DateTime(2026, 2, 1), finishDate: DateTime(2026, 2, 3))
        ]));

    final result = await engine().run();

    expect(result.linked, 1);
    expect(result.pushed, 1);
    final edition = api.editions[5]!;
    expect(edition.shelf, 'read');
    expect(edition.rating, 4.0);
    expect(edition.readthroughs.length, 1);
    expect(edition.readthroughs.single.startDate, DateTime(2026, 2, 1));
    expect(edition.readthroughs.single.finishDate, DateTime(2026, 2, 3));
  });

  test('a book only on a remote connector is resolved first', () async {
    api.remoteCatalogue['https://openlibrary.org/books/OL1M'] =
        FakeEdition(0, 'Far Book', authors: ['Far Author']);
    library.add(_book('Far Book', author: 'Far Author'));

    await engine().run();

    expect(api.calls, contains('resolve https://openlibrary.org/books/OL1M'));
    final edition = api.editions.values.single;
    expect(edition.shelf, 'to-read');
  });

  test('books that are not found are not searched again', () async {
    library.add(_book('Nowhere'));

    final first = await engine().run();
    expect(first.unmatched, 1);
    final searches = api.calls.where((c) => c.startsWith('search')).length;

    await engine().run(lastSync: first.completedAt);
    expect(api.calls.where((c) => c.startsWith('search')).length, searches);
  });

  test('a local book matching a shelved remote one is linked, not duplicated',
      () async {
    api.shelve(api.add(3, 'Same Book', authors: ['A. Writer']), 'to-read');
    library.add(_book('Same Book',
        author: 'A. Writer',
        status: BookStatus.inProgress,
        readings: [Reading(startDate: DateTime(2026, 5, 1))],
        modified: DateTime.utc(2026, 7)));

    await engine().run();

    expect(library.books.length, 1);
    expect(api.editions[3]!.shelf, 'reading');
    expect(
        api.editions[3]!.readthroughs.single.startDate, DateTime(2026, 5, 1));
  });

  group('after the first sync', () {
    late DateTime last;

    setUp(() async {
      api.shelve(api.add(1, 'One', authors: ['X']), 'reading', readthroughs: [
        RemoteReadthrough(
            id: 10, startDate: DateTime(2026, 5, 1), isActive: true)
      ]);
      library.add(_book('Two', author: 'Y', status: BookStatus.forLater));
      api.add(2, 'Two', authors: ['Y']);
      last = (await engine().run()).completedAt!;
      api.calls.clear();
    });

    test('a second run without changes writes nothing', () async {
      clock = clock.add(const Duration(hours: 1));
      final result = await engine().run(lastSync: last);
      expect(result.pushed, 0);
      expect(result.pulled, 0);
      expect(api.calls.where((c) => !c.startsWith('allBooks')), isEmpty);
    });

    test('a local status change is pushed', () async {
      final id = links.links.values.firstWhere((l) => l.editionId == 1).localId;
      final book = library.books[id]!;
      library.books[id] = book.copyWith(
        status: BookStatus.read,
        readings: [
          Reading(
              startDate: DateTime(2026, 5, 1), finishDate: DateTime(2026, 6, 2))
        ],
        dateModified: DateTime.utc(2026, 6, 2),
      );

      await engine().run(lastSync: last);

      final edition = api.editions[1]!;
      expect(edition.shelf, 'read');
      expect(edition.readthroughs.single.finishDate, DateTime(2026, 6, 2));
    });

    test('a remote change is pulled', () async {
      api.now = DateTime.utc(2026, 6, 3);
      await api.setRating(2, 3.0);
      await api.setStatus(2, 'reading', startDate: '2026-06-03');

      final result = await engine().run(lastSync: last);

      expect(result.pulled, 1);
      final id = links.links.values.firstWhere((l) => l.editionId == 2).localId;
      expect(library.books[id]!.status, BookStatus.inProgress);
      expect(library.books[id]!.rating, 30);
      expect(
          library.books[id]!.readings.single.startDate, DateTime(2026, 6, 3));
    });

    test('moving a book to the trash unshelves it', () async {
      final id = links.links.values.firstWhere((l) => l.editionId == 2).localId;
      library.books[id] = library.books[id]!.copyWith(deleted: true);

      await engine().run(lastSync: last);

      expect(api.editions[2]!.shelf, isNull);
    });

    test('unshelving on the server keeps the local book and detaches it',
        () async {
      await api.removeStatus(1);

      await engine().run(lastSync: last);

      final link = links.links.values.firstWhere((l) => l.editionId == 1);
      expect(link.detached, isTrue);
      expect(library.books[link.localId]!.deleted, isFalse);

      // And it is not pushed back on the next run.
      await engine().run(lastSync: clock);
      expect(api.editions[1]!.shelf, isNull);
    });

    test('a conflict goes to the newer side', () async {
      final id = links.links.values.firstWhere((l) => l.editionId == 2).localId;
      library.books[id] = library.books[id]!.copyWith(
        status: BookStatus.unfinished,
        dateModified: DateTime.utc(2026, 6, 10),
      );
      api.now = DateTime.utc(2026, 6, 5);
      await api.setStatus(2, 'read', finishDate: '2026-06-05');

      await engine().run(lastSync: last);

      expect(api.editions[2]!.shelf, 'stopped-reading');
      expect(library.books[id]!.status, BookStatus.unfinished);
    });

    test('reviews sync only when turned on', () async {
      final id = links.links.values.firstWhere((l) => l.editionId == 2).localId;
      library.books[id] = library.books[id]!.copyWith(myReview: 'Loved it');

      await engine().run(lastSync: last);
      expect(api.editions[2]!.review, isNull);

      await engine(reviews: true).run(lastSync: last);
      expect(api.editions[2]!.review!.content, 'Loved it');
    });

    test('a failure keeps the last sync time', () async {
      final id = links.links.values.firstWhere((l) => l.editionId == 2).localId;
      library.books[id] = library.books[id]!.copyWith(status: BookStatus.read);
      api.editions.remove(2);

      final result = await engine().run(lastSync: last);

      expect(result.failed, 1);
      expect(result.completedAt, isNull);
    });
  });
}
