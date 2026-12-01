import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'package:openreads/core/helpers/bookwyrm/bookwyrm_mapping.dart';

/// How one local book relates to a BookWyrm edition.
class BookLink {
  final int localId;

  /// Null when the book was looked up on the server and not found;
  /// [matchKey] then says what was searched, so it is retried only after the
  /// title, author or ISBN changes.
  final int? editionId;

  /// The state both sides agreed on at the last sync (the merge base).
  final SyncState base;

  final String? matchKey;

  /// The book was taken off its shelf on the server; the local copy is kept
  /// but no longer synced until it is shelved on the server again.
  final bool detached;

  /// The BookWyrm cover was already looked at for this book, so books
  /// without a cover on either side are not fetched again on every sync.
  final bool coverChecked;

  BookLink({
    required this.localId,
    required this.editionId,
    SyncState? base,
    this.matchKey,
    this.detached = false,
    this.coverChecked = false,
  }) : base = base ?? SyncState.empty;

  BookLink copyWith({
    int? Function()? editionId,
    SyncState? base,
    String? Function()? matchKey,
    bool? detached,
    bool? coverChecked,
  }) {
    return BookLink(
      localId: localId,
      editionId: editionId != null ? editionId() : this.editionId,
      base: base ?? this.base,
      matchKey: matchKey != null ? matchKey() : this.matchKey,
      detached: detached ?? this.detached,
      coverChecked: coverChecked ?? this.coverChecked,
    );
  }
}

abstract class BookLinkStore {
  Future<List<BookLink>> all();
  Future<void> save(BookLink link);
  Future<void> delete(int localId);
  Future<void> clear();
}

class MemoryBookLinkStore implements BookLinkStore {
  final Map<int, BookLink> links = {};

  @override
  Future<List<BookLink>> all() async => links.values.toList();

  @override
  Future<void> save(BookLink link) async => links[link.localId] = link;

  @override
  Future<void> delete(int localId) async => links.remove(localId);

  @override
  Future<void> clear() async => links.clear();
}

/// Kept in its own database file (not Books.db), so the sync can be removed
/// or reset without touching the library and backups stay unchanged.
class SqliteBookLinkStore implements BookLinkStore {
  static const _table = 'bookwyrm_links';

  final String directory;
  late final Future<Database> _db = _open();

  SqliteBookLinkStore(this.directory);

  Future<Database> _open() => openDatabase(
        join(directory, 'bookwyrm_sync.db'),
        version: 2,
        onCreate: (db, version) => db.execute('CREATE TABLE $_table ('
            'local_id INTEGER PRIMARY KEY, '
            'edition_id INTEGER, '
            'base TEXT, '
            'match_key TEXT, '
            'detached INTEGER DEFAULT 0, '
            'cover_checked INTEGER DEFAULT 0'
            ')'),
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
                'ALTER TABLE $_table ADD cover_checked INTEGER DEFAULT 0');
          }
        },
      );

  @override
  Future<List<BookLink>> all() async {
    final rows = await (await _db).query(_table);
    return rows
        .map((row) => BookLink(
              localId: row['local_id'] as int,
              editionId: row['edition_id'] as int?,
              base: SyncState.decode(row['base'] as String?),
              matchKey: row['match_key'] as String?,
              detached: row['detached'] == 1,
              coverChecked: row['cover_checked'] == 1,
            ))
        .toList();
  }

  @override
  Future<void> save(BookLink link) async {
    await (await _db).insert(
      _table,
      {
        'local_id': link.localId,
        'edition_id': link.editionId,
        'base': link.base.encode(),
        'match_key': link.matchKey,
        'detached': link.detached ? 1 : 0,
        'cover_checked': link.coverChecked ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> delete(int localId) async =>
      (await _db).delete(_table, where: 'local_id = ?', whereArgs: [localId]);

  @override
  Future<void> clear() async => (await _db).delete(_table);
}
