import 'dart:typed_data';

import 'package:openreads/core/helpers/bookwyrm/bookwyrm_api.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_link_store.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_mapping.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_models.dart';
import 'package:openreads/model/book.dart';

/// The local library as the sync engine sees it.
abstract class LocalLibrary {
  /// Every book, including the ones in the trash.
  Future<List<Book>> allBooks();
  Future<int> insert(Book book);
  Future<void> update(Book book);

  /// Stores [bytes] as the cover of [book] (which has an id).
  Future<void> setCover(Book book, Uint8List bytes);
}

class SyncResult {
  int pulled = 0;
  int pushed = 0;
  int created = 0;
  int linked = 0;
  int unmatched = 0;
  int failed = 0;
  int covers = 0;
  bool fullSync = false;
  final List<String> errors = [];

  /// Value for the next run's `lastSync`; null when something failed, so the
  /// next run looks at the same changes again.
  DateTime? completedAt;

  @override
  String toString() => 'SyncResult(pulled: $pulled, pushed: $pushed, '
      'created: $created, linked: $linked, unmatched: $unmatched, '
      'failed: $failed, full: $fullSync)';
}

/// Two-way sync of shelves, readings, ratings (and optionally reviews)
/// between Openreads and a BookWyrm account. See doc/bookwyrm-sync.md.
class BookwyrmSyncEngine {
  final BookwyrmApi api;
  final LocalLibrary library;
  final BookLinkStore links;
  final bool syncReviews;

  /// Download the BookWyrm cover for local books that have none.
  final bool downloadCovers;
  final DateTime Function() clock;

  /// `updated_since` is sent this much before the last sync, so a clock
  /// difference between phone and server cannot hide a change. Changes seen
  /// twice are harmless: the merge base makes them no-ops.
  static const clockSkew = Duration(minutes: 10);

  BookwyrmSyncEngine({
    required this.api,
    required this.library,
    required this.links,
    this.syncReviews = false,
    this.downloadCovers = true,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  late Map<int, BookLink> _linkByLocal;
  late Map<int, int> _localByEdition;

  SyncState _local(Book? book) =>
      SyncState.fromLocal(book, includeReview: syncReviews);
  SyncState _remote(RemoteBook? book) =>
      SyncState.fromRemote(book, includeReview: syncReviews);

  static String matchKeyOf(Book book) =>
      '${isbn13Of(book.isbn) ?? ''}#${titleAuthorKey(book.title, book.author)}';

  Future<SyncResult> run({
    DateTime? lastSync,
    void Function(int done, int total)? onProgress,
  }) async {
    final result = SyncResult()..fullSync = lastSync == null;
    final startedAt = clock();

    final books = await library.allBooks();
    final bookById = {for (final b in books) b.id!: b};
    _linkByLocal = {for (final l in await links.all()) l.localId: l};
    _localByEdition = {
      for (final l in _linkByLocal.values)
        if (l.editionId != null) l.editionId!: l.localId
    };

    final List<RemoteBook> remoteBooks;
    Map<int, String?>? shelfById;
    if (lastSync == null) {
      remoteBooks = await api.allBooks();
    } else {
      remoteBooks =
          await api.allBooks(updatedSince: lastSync.subtract(clockSkew));
      shelfById = {for (final e in await api.bookIds()) e.id: e.shelf};
    }
    final remoteById = {for (final r in remoteBooks) r.id: r};

    final linked =
        _linkByLocal.values.where((l) => l.editionId != null).toList();
    final total = linked.length + remoteBooks.length + books.length;
    var done = 0;
    void tick() => onProgress?.call(++done, total);

    // 1. Books linked at an earlier sync.
    for (final link in linked) {
      tick();
      final editionId = link.editionId!;
      try {
        var remoteBook = remoteById[editionId];
        SyncState remoteState;
        if (remoteBook != null) {
          remoteState = _remote(remoteBook);
        } else if (shelfById == null || !shelfById.containsKey(editionId)) {
          // Not in the full list, or not on any shelf any more.
          remoteState = SyncState.empty;
        } else if (shelfById[editionId] == link.base.shelf) {
          remoteState = link.base; // unchanged since the last sync
        } else {
          remoteBook = await api.book(editionId);
          remoteState = _remote(remoteBook);
        }

        if (link.detached) {
          if (remoteState.shelf == null) continue;
          remoteBook ??= await api.book(editionId);
        }

        // Fill in a missing cover once, even if nothing else changed.
        final local = bookById[link.localId];
        if (remoteBook == null &&
            downloadCovers &&
            !link.coverChecked &&
            remoteState.shelf != null &&
            local != null &&
            !local.deleted &&
            !local.hasCover) {
          remoteBook = await api.book(editionId);
          remoteState = _remote(remoteBook);
        }

        await _reconcile(
          localId: link.localId,
          editionId: editionId,
          base: link.detached ? SyncState.empty : link.base,
          firstLink: link.detached,
          local: local,
          remoteBook: remoteBook,
          remoteState: remoteState,
          result: result,
          coverChecked: link.coverChecked,
        );
      } catch (e) {
        _fail(result, 'book ${link.localId}', e);
      }
    }

    // 2. Shelved remote books with no local link: match or create.
    final claimed = <int>{};
    for (final remote in remoteBooks) {
      tick();
      if (remote.shelf == null || _localByEdition.containsKey(remote.id)) {
        continue;
      }
      try {
        final candidate = books.where((b) {
          if (b.deleted || claimed.contains(b.id)) return false;
          final link = _linkByLocal[b.id];
          if (link != null && link.editionId != null) return false;
          return looksLikeSameBook(b, remote);
        });

        if (candidate.isNotEmpty) {
          final local = candidate.first;
          claimed.add(local.id!);
          result.linked++;
          await _reconcile(
            localId: local.id!,
            editionId: remote.id,
            base: SyncState.empty,
            firstLink: true,
            local: local,
            remoteBook: remote,
            remoteState: _remote(remote),
            result: result,
          );
        } else {
          final state = _remote(remote);
          final book = bookFromRemote(remote, state);
          final id = await library.insert(book);
          claimed.add(id);
          await _saveLink(BookLink(
              localId: id,
              editionId: remote.id,
              base: state,
              coverChecked: true));
          result.created++;
          await _fetchCover(book.copyWith(id: id), remote, result);
        }
      } catch (e) {
        _fail(result, 'remote book ${remote.id}', e);
      }
    }

    // 3. Local books not on the server yet: look them up and shelve them.
    for (final book in books) {
      tick();
      if (book.deleted || claimed.contains(book.id)) continue;
      final link = _linkByLocal[book.id];
      final key = matchKeyOf(book);
      if (link != null && (link.editionId != null || link.matchKey == key)) {
        continue;
      }
      try {
        final found = await _findRemote(book);
        if (found == null || _localByEdition.containsKey(found.id)) {
          await _saveLink(
              BookLink(localId: book.id!, editionId: null, matchKey: key));
          result.unmatched++;
          continue;
        }
        // Search answers catalogue data only; fetch the user's state.
        final remoteBook = await api.book(found.id);
        result.linked++;
        await _reconcile(
          localId: book.id!,
          editionId: remoteBook.id,
          base: SyncState.empty,
          firstLink: true,
          local: book,
          remoteBook: remoteBook,
          remoteState: _remote(remoteBook),
          result: result,
        );
      } catch (e) {
        _fail(result, 'book ${book.id}', e);
      }
    }

    if (result.failed == 0) result.completedAt = startedAt;
    return result;
  }

  void _fail(SyncResult result, String what, Object error) {
    if (error is BookwyrmSignedOutException) throw error;
    result.failed++;
    result.errors.add('$what: $error');
  }

  Future<void> _saveLink(BookLink link) async {
    _linkByLocal[link.localId] = link;
    if (link.editionId != null) {
      _localByEdition[link.editionId!] = link.localId;
    }
    await links.save(link);
  }

  Future<void> _reconcile({
    required int localId,
    required int editionId,
    required SyncState base,
    required bool firstLink,
    required Book? local,
    required RemoteBook? remoteBook,
    required SyncState remoteState,
    required SyncResult result,
    bool coverChecked = false,
  }) async {
    final localState = _local(local);

    // Deleted for good on this device: take it off the shelf there too.
    if (local == null) {
      if (remoteState.shelf != null) {
        await api.removeStatus(editionId);
        result.pushed++;
      }
      _linkByLocal.remove(localId);
      _localByEdition.remove(editionId);
      await links.delete(localId);
      return;
    }

    final merged = mergeStates(
      base: base,
      local: localState,
      remote: remoteState,
      localTime: local.dateModified,
      remoteTime: remoteBook?.updated,
      firstLink: firstLink,
    );

    // Unshelved on the server: keep the local book, stop syncing it.
    if (merged.shelf == null &&
        remoteState.shelf == null &&
        localState.shelf != null) {
      await _saveLink(BookLink(
          localId: localId,
          editionId: editionId,
          base: SyncState.empty,
          detached: true));
      return;
    }

    if (merged != remoteState) {
      await _push(editionId, merged, remoteState, remoteBook);
      result.pushed++;
    }

    var current = local;
    if (merged != localState && merged.shelf != null) {
      current = applyStateToBook(local, merged, includeReview: syncReviews);
      if (current.deleted) current = current.copyWith(deleted: false);
      await library.update(current);
      result.pulled++;
    }

    await _saveLink(BookLink(
      localId: localId,
      editionId: editionId,
      base: merged,
      coverChecked: coverChecked || remoteBook != null,
    ));

    if (!current.deleted) await _fetchCover(current, remoteBook, result);
  }

  /// Best effort: a missing cover never fails the sync.
  Future<void> _fetchCover(
      Book book, RemoteBook? remote, SyncResult result) async {
    final url = remote?.cover;
    if (!downloadCovers || book.hasCover || url == null || url.isEmpty) {
      return;
    }
    try {
      final bytes = await api.cover(url);
      if (bytes == null) return;
      await library.setCover(book, bytes);
      result.covers++;
    } catch (_) {
      // ignore
    }
  }

  /// The most recent reading: open ones first, then by finish/start day.
  static ReadingSpan? latestSpan(List<ReadingSpan> spans) {
    if (spans.isEmpty) return null;
    final sorted = [...spans]..sort((a, b) {
        if (a.finish == null && b.finish != null) return -1;
        if (a.finish != null && b.finish == null) return 1;
        final byFinish = (b.finish ?? '').compareTo(a.finish ?? '');
        if (byFinish != 0) return byFinish;
        return (b.start ?? '').compareTo(a.start ?? '');
      });
    return sorted.first;
  }

  Future<void> _push(int id, SyncState merged, SyncState remoteState,
      RemoteBook? remoteBook) async {
    if (merged.shelf == null) {
      await api.removeStatus(id);
      return;
    }

    RemoteBook? current = remoteBook;
    final latest = latestSpan(merged.readings);
    final stopped = merged.shelf == BookwyrmShelf.stoppedReading;

    if (merged.shelf != remoteState.shelf) {
      current = await api.setStatus(
        id,
        merged.shelf!,
        startDate: merged.shelf == BookwyrmShelf.toRead ? null : latest?.start,
        finishDate: merged.shelf == BookwyrmShelf.read ? latest?.finish : null,
        stoppedDate: stopped ? latest?.finish : null,
      );
    }

    final needsReadthroughs = !_sameSpans(
        current != null
            ? spansFromReadthroughs(current.readthroughs)
            : remoteState.readings,
        merged.readings);
    final needsReview = syncReviews && merged.review != remoteState.review;
    if ((needsReadthroughs || needsReview) && current == null) {
      current = await api.book(id);
    }

    if (needsReadthroughs) {
      final wanted = merged.readings.toSet();
      final kept = <ReadingSpan>{};
      for (final rt in current!.readthroughs) {
        final span = ReadingSpan(
            dayOf(rt.startDate), dayOf(rt.finishDate ?? rt.stoppedDate));
        if (!span.isEmpty && wanted.contains(span) && kept.add(span)) {
          continue;
        }
        await api.deleteReadthrough(rt.id);
      }
      for (final span in wanted.difference(kept)) {
        final asStopped = stopped && span == latest && span.finish != null;
        await api.createReadthrough(
          id,
          startDate: span.start,
          finishDate: asStopped ? null : span.finish,
          stoppedDate: asStopped ? span.finish : null,
        );
      }
    }

    if (merged.rating != null && merged.rating != remoteState.rating) {
      await api.setRating(id, remoteRatingFromLocal(merged.rating)!);
    }

    if (needsReview) {
      final reviewId = current!.review?.id;
      if (merged.review == null) {
        if (reviewId != null) await api.deleteReview(reviewId);
      } else if (reviewId != null) {
        await api.updateReview(reviewId, merged.review!);
      } else {
        await api.createReview(id, merged.review!);
      }
    }
  }

  static bool _sameSpans(List<ReadingSpan> a, List<ReadingSpan> b) =>
      a.map((s) => s.key).join(';') == b.map((s) => s.key).join(';');

  Future<RemoteBook?> _findRemote(Book book) async {
    final isbn = normalizeIsbn(book.isbn);
    final isbns = {isbn13Of(isbn), isbn}..remove(null);
    for (final value in isbns) {
      final results = await api.search(isbn: value);
      if (results.local.isNotEmpty) return results.local.first;
      if (results.remote.isNotEmpty) {
        return api.resolve(results.remote.first.remoteId);
      }
    }

    final key = titleAuthorKey(book.title, book.author);
    final firstAuthor = book.author.split(',').first.trim();
    final results =
        await api.search(query: '${book.title} $firstAuthor'.trim());
    for (final candidate in results.local) {
      if (titleAuthorKey(candidate.title, candidate.authors.join(', ')) ==
          key) {
        return candidate;
      }
    }
    for (final candidate in results.remote) {
      if (titleAuthorKey(candidate.title, candidate.author) == key) {
        return api.resolve(candidate.remoteId);
      }
    }
    return null;
  }
}
