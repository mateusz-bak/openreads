import 'package:flutter_test/flutter_test.dart';

import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_api.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_auth.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_mapping.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_token_store.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';

Book _book({
  BookStatus status = BookStatus.read,
  int? rating,
  List<Reading> readings = const [],
  String? review,
  bool deleted = false,
  String title = 'Book',
  String author = 'Author',
  String? isbn,
}) =>
    Book(
      title: title,
      author: author,
      status: status,
      rating: rating,
      readings: List.of(readings),
      myReview: review,
      deleted: deleted,
      isbn: isbn,
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  group('status and shelf', () {
    test('every status maps to a shelf and back', () {
      for (final status in BookStatus.values) {
        expect(statusFromShelf(shelfFromStatus(status)), status);
      }
      expect(shelfFromStatus(BookStatus.read), 'read');
      expect(shelfFromStatus(BookStatus.inProgress), 'reading');
      expect(shelfFromStatus(BookStatus.forLater), 'to-read');
      expect(shelfFromStatus(BookStatus.unfinished), 'stopped-reading');
      expect(statusFromShelf(null), isNull);
      expect(statusFromShelf('custom-shelf'), isNull);
    });
  });

  group('rating', () {
    test('converts between ×10 and stars', () {
      expect(localRatingFromRemote(4.5), 45);
      expect(localRatingFromRemote(0.5), 5);
      expect(remoteRatingFromLocal(45), 4.5);
      expect(remoteRatingFromLocal(50), 5.0);
    });

    test('rounds to half stars and treats 0 as no rating', () {
      expect(normalizeLocalRating(43), 45);
      expect(normalizeLocalRating(42), 40);
      expect(normalizeLocalRating(1), 5);
      expect(normalizeLocalRating(0), isNull);
      expect(normalizeLocalRating(null), isNull);
      expect(localRatingFromRemote(0), isNull);
      expect(remoteRatingFromLocal(0), isNull);
    });
  });

  group('readings', () {
    test('compare by day and ignore order, duplicates and empty ones', () {
      final a = spansFromReadings([
        Reading(startDate: DateTime(2026, 1, 5, 22, 30)),
        Reading(
            startDate: DateTime(2025, 3, 1), finishDate: DateTime(2025, 3, 9)),
        Reading(),
        Reading(startDate: DateTime(2026, 1, 5)),
      ]);
      expect(a.map((s) => s.key), ['2025-03-01|2025-03-09', '2026-01-05|']);
    });

    test('readthroughs use the stopped date when there is no finish', () {
      final spans = spansFromReadthroughs([
        RemoteReadthrough(
            id: 1,
            startDate: DateTime(2026, 2, 1),
            stoppedDate: DateTime(2026, 2, 10)),
        RemoteReadthrough(id: 2),
      ]);
      expect(spans.map((s) => s.key), ['2026-02-01|2026-02-10']);
    });

    test('days are sent as noon so they survive a time zone change', () {
      expect(apiDateOf('2026-06-02'), '2026-06-02T12:00:00');
      // Stored as noon in UTC+3, read back on a UTC-5 device: same day.
      final stored = DateTime.utc(2026, 6, 2, 9);
      expect(stored.subtract(const Duration(hours: 5)).day, 2);
    });

    test('rebuilding readings keeps custom reading times', () {
      final existing = Reading(
        startDate: DateTime(2025, 3, 1),
        finishDate: DateTime(2025, 3, 9),
      );
      final readings = readingsFromSpans([
        const ReadingSpan('2025-03-01', '2025-03-09'),
        const ReadingSpan('2026-01-05', null),
      ], [
        existing
      ]);
      expect(identical(readings.first, existing), isTrue);
      expect(readings.last.startDate, DateTime(2026, 1, 5));
      expect(readings.last.finishDate, isNull);
    });
  });

  group('SyncState', () {
    test('a trashed book is not on a shelf', () {
      expect(SyncState.fromLocal(_book(deleted: true)).shelf, isNull);
      expect(SyncState.fromLocal(null), SyncState.empty);
    });

    test('local and remote of the same book are equal', () {
      final local = SyncState.fromLocal(_book(
        rating: 40,
        readings: [
          Reading(
              startDate: DateTime(2026, 1, 1),
              finishDate: DateTime(2026, 1, 20))
        ],
        review: ' Great ',
      ));
      final remote = SyncState.fromRemote(RemoteBook(
        id: 1,
        title: 'Book',
        shelf: 'read',
        rating: 4,
        review: const RemoteReview(id: 2, content: 'Great'),
        readthroughs: [
          RemoteReadthrough(
              id: 3,
              startDate: DateTime(2026, 1, 1),
              finishDate: DateTime(2026, 1, 20)),
        ],
      ));
      expect(local, remote);
    });

    test('reviews are left out unless enabled', () {
      final state =
          SyncState.fromLocal(_book(review: 'x'), includeReview: false);
      expect(state.review, isNull);
    });

    test('survives encoding', () {
      final state = SyncState(
        shelf: 'reading',
        rating: 35,
        readings: [const ReadingSpan('2026-01-01', null)],
        review: 'ok',
      );
      expect(SyncState.decode(state.encode()), state);
    });
  });

  group('mergeStates', () {
    final base = SyncState(shelf: 'reading', rating: 30);
    final t1 = DateTime(2026, 1, 1);
    final t2 = DateTime(2026, 1, 2);

    test('takes the side that changed', () {
      final merged = mergeStates(
        base: base,
        local: base.copyWith(shelf: () => 'read'),
        remote: base.copyWith(rating: () => 45),
      );
      expect(merged.shelf, 'read');
      expect(merged.rating, 45);
    });

    test('newest change wins a conflict', () {
      final local = base.copyWith(shelf: () => 'read');
      final remote = base.copyWith(shelf: () => 'stopped-reading');
      expect(
          mergeStates(
                  base: base,
                  local: local,
                  remote: remote,
                  localTime: t2,
                  remoteTime: t1)
              .shelf,
          'read');
      expect(
          mergeStates(
                  base: base,
                  local: local,
                  remote: remote,
                  localTime: t1,
                  remoteTime: t2)
              .shelf,
          'stopped-reading');
    });

    test('the server wins a tie', () {
      final merged = mergeStates(
        base: base,
        local: base.copyWith(rating: () => 10),
        remote: base.copyWith(rating: () => 20),
        localTime: t1,
        remoteTime: t1,
      );
      expect(merged.rating, 20);
    });

    test('a rating cleared locally falls back to the server', () {
      final merged = mergeStates(
        base: base,
        local: base.copyWith(rating: () => null),
        remote: base,
      );
      expect(merged.rating, 30);
    });

    test('first link joins readings', () {
      final merged = mergeStates(
        base: SyncState.empty,
        local: SyncState(
            shelf: 'read', readings: [const ReadingSpan('2020-01-01', null)]),
        remote: SyncState(
            shelf: 'read', readings: [const ReadingSpan('2021-01-01', null)]),
        firstLink: true,
      );
      expect(merged.readings.length, 2);
    });
  });

  group('matching', () {
    test('ISBN-10 and ISBN-13 match each other', () {
      expect(isbn13Of('0-306-40615-2'), '9780306406157');
      expect(normalizeIsbn('978-0-306-40615-7'), '9780306406157');
      expect(normalizeIsbn('123'), isNull);
    });

    test('matches by ISBN, Open Library id, or title and author', () {
      final remote = RemoteBook(
        id: 1,
        title: 'Kürk Mantolu Madonna',
        authors: const ['Sabahattin Ali'],
        isbn13: '9780306406157',
        openlibraryKey: 'OL1M',
      );
      expect(looksLikeSameBook(_book(isbn: '0306406152'), remote), isTrue);
      expect(
          looksLikeSameBook(
              _book(title: 'kurk mantolu madonna', author: 'S. Ali'), remote),
          isTrue);
      expect(looksLikeSameBook(_book(title: 'Other'), remote), isFalse);
    });

    test('Turkish letters fold for matching', () {
      expect(normalizeForMatch('İçimizdeki Şeytan'), 'icimizdeki seytan');
      expect(normalizeForMatch('Işık'), 'isik');
    });
  });

  group('bookFromRemote', () {
    test('builds a local book from a shelved remote one', () {
      final remote = RemoteBook(
        id: 7,
        title: 'Title',
        authors: const ['A', 'B'],
        description: '<p>One &amp; two</p>',
        isbn13: '9780306406157',
        openlibraryKey: 'OL5M',
        publishers: const ['P'],
        publishedDate: DateTime(2019, 1, 1),
        shelf: 'reading',
        rating: 3.5,
      );
      final book = bookFromRemote(remote, SyncState.fromRemote(remote));
      expect(book.author, 'A, B');
      expect(book.status, BookStatus.inProgress);
      expect(book.rating, 35);
      expect(book.description, 'One & two');
      expect(book.publicationYear, 2019);
      expect(book.olid, 'OL5M');
    });
  });

  group('auth helpers', () {
    test('PKCE S256 challenge is base64url(sha256) without padding', () {
      expect(
        PkcePair.challengeFor('dBjftJeZ4CVP-mJ92K9jlx6Xb1wgP3rrvZu7r4Nc4iE'),
        // python: urlsafe_b64encode(sha256(v).digest()).rstrip('=')
        'YRsBFzZKBEjQJSEWa5liXXaOevq0wmjBEGxPHjFpHWs',
      );
      final pair = PkcePair.generate();
      expect(pair.verifier.length, 64);
    });

    test('instance URLs are normalised', () {
      expect(normalizeInstanceUrl('bookwyrm.tr'), 'https://bookwyrm.tr');
      expect(normalizeInstanceUrl(' https://bookwyrm.tr/ '),
          'https://bookwyrm.tr');
      expect(normalizeInstanceUrl('http://bookwyrm.tr'), isNull);
      expect(normalizeInstanceUrl('http://localhost:8000'),
          'http://localhost:8000');
      expect(normalizeInstanceUrl(''), isNull);
    });

    test('redirect is checked for state and errors', () {
      final oauth = BookwyrmOAuth(instance: 'https://bookwyrm.tr');
      expect(oauth.codeFromRedirect('openreads://oauth?code=abc&state=s', 's'),
          'abc');
      expect(
          () =>
              oauth.codeFromRedirect('openreads://oauth?code=abc&state=x', 's'),
          throwsA(isA<BookwyrmAuthException>()));
      expect(
          () => oauth.codeFromRedirect(
              'openreads://oauth?error=access_denied&state=s', 's'),
          throwsA(isA<BookwyrmAuthException>()));
      final url =
          oauth.authorizeUrl(pkce: const PkcePair('v', 'c'), state: 's');
      expect(url.queryParameters['code_challenge_method'], 'S256');
      expect(url.queryParameters['redirect_uri'], 'openreads://oauth');
    });

    test('tokens never show up in toString', () {
      final tokens = BookwyrmTokens(
          accessToken: 'secret-access',
          refreshToken: 'secret-refresh',
          expiresAt: DateTime(2030));
      expect(tokens.toString(), isNot(contains('secret')));
      expect(
          BookwyrmTokens.decode(tokens.encode())!.accessToken, 'secret-access');
    });
  });
}
