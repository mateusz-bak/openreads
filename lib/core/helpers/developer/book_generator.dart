import 'dart:math';

import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/reading_time.dart';

class BookGenerator {
  static const generatedTag = 'dev-generated';

  static final _random = Random();

  static const _adjectives = [
    'Silent',
    'Hidden',
    'Last',
    'Broken',
    'Golden',
    'Distant',
    'Crimson',
    'Forgotten',
    'Endless',
    'Quiet',
    'Northern',
    'Burning',
  ];
  static const _nouns = [
    'River',
    'Garden',
    'Empire',
    'Letter',
    'Mountain',
    'Library',
    'Winter',
    'Machine',
    'Island',
    'Promise',
    'Orchard',
    'Signal',
  ];
  static const _firstNames = [
    'Anna',
    'Marek',
    'Olivia',
    'Jonas',
    'Maya',
    'Tomasz',
    'Elena',
    'Hugo',
    'Ines',
    'Kenji',
    'Zofia',
    'Liam',
  ];
  static const _lastNames = [
    'Kowalski',
    'Moreau',
    'Lindqvist',
    'Okafor',
    'Tanaka',
    'Novak',
    'Fischer',
    'Silva',
    'Byrne',
    'Rossi',
    'Nowak',
    'Haddad',
  ];
  static const _tags = [
    'fantasy',
    'sci-fi',
    'history',
    'classics',
    'poetry',
    'biography',
    'book club',
    'favourites',
  ];
  static const _publishers = [
    'North Press',
    'Paper Lantern',
    'Blue Harbor Books',
    'Quill & Co.',
  ];

  static List<Book> generate({
    required int count,
    required int fromYear,
    required int toYear,
    BookStatus? status,
    required int maxReadings,
    required bool randomDetails,
  }) {
    return List<Book>.generate(count, (_) {
      final bookStatus = status ?? _randomStatus();

      return _book(
        title: _randomTitle(),
        author: _randomAuthor(),
        status: bookStatus,
        readings: _randomReadings(bookStatus, fromYear, toYear, maxReadings),
        rating: randomDetails ? _randomRating() : null,
        pages: randomDetails ? 50 + _random.nextInt(850) : 300,
        bookFormat: randomDetails ? _randomFormat() : BookFormat.paperback,
        tags: randomDetails ? _randomTags() : const [],
        favourite: randomDetails && _random.nextInt(10) == 0,
        publisher: randomDetails ? _pick(_publishers) : null,
        publicationYear: randomDetails ? 1900 + _random.nextInt(125) : null,
      );
    });
  }

  static List<Book> generatePreset(DeveloperPreset preset) {
    switch (preset) {
      case DeveloperPreset.yearBoundary:
        return _yearBoundary();
      case DeveloperPreset.partialDates:
        return _partialDates();
      case DeveloperPreset.busyYear:
        return _busyYear();
      case DeveloperPreset.everyMonth:
        return _everyMonth();
      case DeveloperPreset.crossMonth:
        return _crossMonth();
      case DeveloperPreset.reReads:
        return _reReads();
      case DeveloperPreset.statuses:
        return _statuses();
      case DeveloperPreset.oddMetadata:
        return _oddMetadata();
      case DeveloperPreset.tags:
        return _tagsPreset();
      case DeveloperPreset.sort:
        return _sort();
      case DeveloperPreset.year:
        return _year();
    }
  }

  static int get _currentYear => DateTime.now().year;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static List<Book> _yearBoundary() {
    final books = List<Book>.empty(growable: true);

    for (var year = _currentYear - 3; year < _currentYear; year++) {
      books.add(_readBook(
        title: 'Year boundary $year/${year + 1}',
        readings: [
          Reading(
            startDate: DateTime(year, 12, 20),
            finishDate: DateTime(year + 1, 1, 10),
          ),
        ],
      ));
    }

    books.add(_readBook(
      title: 'Re-read in three years',
      readings: [
        for (var year = _currentYear - 3; year < _currentYear; year++)
          Reading(
            startDate: DateTime(year, 3, 1),
            finishDate: DateTime(year, 3, 20),
          ),
      ],
    ));

    books.add(_readBook(
      title: 'Started on New Year\'s Eve',
      readings: [
        Reading(
          startDate: DateTime(_currentYear - 1, 12, 31),
          finishDate: DateTime(_currentYear - 1, 12, 31),
        ),
      ],
    ));

    return books;
  }

  static List<Book> _partialDates() {
    final year = _currentYear - 1;

    return [
      _readBook(
        title: 'Finish date only',
        readings: [Reading(finishDate: DateTime(year, 5, 10))],
      ),
      _readBook(
        title: 'Start date only',
        readings: [Reading(startDate: DateTime(year, 6, 1))],
      ),
      _readBook(
        title: 'No readings',
        readings: [],
      ),
      _readBook(
        title: 'Custom reading time',
        readings: [
          Reading(
            startDate: DateTime(year, 7, 1),
            finishDate: DateTime(year, 7, 20),
            customReadingTime: ReadingTime.toMilliSeconds(3, 4, 30),
          ),
        ],
      ),
      _readBook(
        title: 'Custom reading time without dates',
        readings: [
          Reading(customReadingTime: ReadingTime.toMilliSeconds(0, 12, 0)),
        ],
      ),
    ];
  }

  static List<Book> _busyYear() {
    final year = _currentYear - 1;

    return List<Book>.generate(120, (index) {
      final finishDate = _randomDateInYear(year);

      return _readBook(
        title: 'Busy year ${index + 1}',
        pages: 100 + _random.nextInt(500),
        readings: [
          Reading(
            startDate: _daysBefore(finishDate, _random.nextInt(14)),
            finishDate: finishDate,
          ),
        ],
      );
    });
  }

  static List<Book> _everyMonth() {
    final books = List<Book>.empty(growable: true);

    for (var year = _currentYear - 3; year < _currentYear; year++) {
      for (var month = 1; month <= 12; month++) {
        for (var i = 0; i < 2; i++) {
          final finishDate = DateTime(year, month, 1 + _random.nextInt(28));

          books.add(_readBook(
            title: 'Every month $year-$month #${i + 1}',
            pages: 100 + _random.nextInt(400),
            rating: _randomRating(),
            readings: [
              Reading(
                startDate: _daysBefore(finishDate, _random.nextInt(20)),
                finishDate: finishDate,
              ),
            ],
          ));
        }
      }
    }

    return books;
  }

  static List<Book> _crossMonth() {
    final year = _currentYear - 1;

    return [
      _readBook(
        title: 'Three months, 1000 pages',
        pages: 1000,
        readings: [
          Reading(
            startDate: DateTime(year, 2, 10),
            finishDate: DateTime(year, 4, 25),
          ),
        ],
      ),
      _readBook(
        title: 'Two months, 600 pages',
        pages: 600,
        readings: [
          Reading(
            startDate: DateTime(year, 5, 28),
            finishDate: DateTime(year, 6, 3),
          ),
        ],
      ),
      _readBook(
        title: 'Half a year, 1500 pages',
        pages: 1500,
        readings: [
          Reading(
            startDate: DateTime(year, 7, 1),
            finishDate: DateTime(year, 12, 15),
          ),
        ],
      ),
      _readBook(
        title: 'Across the year, 1200 pages',
        pages: 1200,
        readings: [
          Reading(
            startDate: DateTime(year - 1, 11, 1),
            finishDate: DateTime(year, 2, 1),
          ),
        ],
      ),
    ];
  }

  static List<Book> _reReads() {
    final year = _currentYear - 1;
    final finished = Reading(
      startDate: DateTime(year - 1, 4, 1),
      finishDate: DateTime(year - 1, 4, 20),
    );

    return [
      _book(
        title: 'Re-read in progress',
        author: _randomAuthor(),
        status: BookStatus.inProgress,
        pages: 320,
        readings: [
          finished,
          Reading(startDate: _daysBefore(_today, 5)),
        ],
      ),
      _book(
        title: 'Re-read dropped',
        author: _randomAuthor(),
        status: BookStatus.unfinished,
        pages: 280,
        readings: [
          finished,
          Reading(startDate: DateTime(year, 9, 1)),
        ],
      ),
      _readBook(
        title: 'Read three times in one year',
        pages: 200,
        readings: [
          for (var month = 2; month <= 10; month += 4)
            Reading(
              startDate: DateTime(year, month, 1),
              finishDate: DateTime(year, month, 15),
            ),
        ],
      ),
      _readBook(
        title: 'Read twice, different years',
        pages: 450,
        readings: [
          finished,
          Reading(
            startDate: DateTime(year, 8, 1),
            finishDate: DateTime(year, 8, 30),
          ),
        ],
      ),
    ];
  }

  static List<Book> _statuses() {
    final books = List<Book>.empty(growable: true);

    for (final status in BookStatus.values) {
      for (var i = 0; i < 3; i++) {
        books.add(_book(
          title: 'Status ${status.name} ${i + 1}',
          author: _randomAuthor(),
          status: status,
          pages: 100 + _random.nextInt(400),
          readings: _randomReadings(status, _currentYear - 2, _currentYear, 1),
        ));
      }
    }

    for (var i = 0; i < 3; i++) {
      books.add(_readBook(
        title: 'In trash ${i + 1}',
        deleted: true,
        readings: _randomReadings(
          BookStatus.read,
          _currentYear - 2,
          _currentYear,
          1,
        ),
      ));
    }

    return books;
  }

  static List<Book> _oddMetadata() {
    final readings = [
      Reading(
        startDate: DateTime(_currentYear - 1, 3, 1),
        finishDate: DateTime(_currentYear - 1, 3, 10),
      ),
    ];

    return [
      _readBook(
        title: 'Ancient text',
        publicationYear: -500,
        readings: readings,
      ),
      _readBook(
        title: 'Year zero',
        publicationYear: 0,
        readings: readings,
      ),
      _readBook(
        title: 'Early print',
        publicationYear: 1455,
        readings: readings,
      ),
      _readBook(
        title: 'Published in the future',
        publicationYear: _currentYear + 2,
        readings: readings,
      ),
      _readBook(
        title: List<String>.generate(30, (_) => _pick(_nouns)).join(' '),
        author: List<String>.generate(8, (_) => _randomAuthor()).join(', '),
        readings: readings,
      ),
      _readBook(
        title: 'Zażółć gęślą jaźń 📚 本の虫',
        author: 'Łukasz Żółkiewski',
        readings: readings,
      ),
      _readBook(
        title: 'كتاب الرمال',
        author: 'سارة الحداد',
        readings: readings,
      ),
      _readBook(
        title: 'ספר הדקדוק',
        author: 'נועה לוי',
        readings: readings,
      ),
      _readBook(
        title: 'Zero pages',
        pages: 0,
        readings: readings,
      ),
      _readBook(
        title: 'One page',
        pages: 1,
        readings: readings,
      ),
      _readBook(
        title: 'Huge book',
        pages: 25000,
        readings: readings,
      ),
      _readBook(
        title: 'Rated zero stars',
        rating: 0,
        readings: readings,
      ),
      _readBook(
        title: 'Rated half a star',
        rating: 5,
        readings: readings,
      ),
      _readBook(
        title: 'Not rated',
        readings: readings,
      ),
      _book(
        title: 'Audiobook without pages',
        author: _randomAuthor(),
        status: BookStatus.read,
        bookFormat: BookFormat.audiobook,
        readings: readings,
      ),
    ];
  }

  static List<Book> _tagsPreset() {
    final readings = [
      Reading(
        startDate: DateTime(_currentYear - 1, 4, 1),
        finishDate: DateTime(_currentYear - 1, 4, 12),
      ),
    ];

    return [
      _readBook(
        title: 'Many tags',
        tags: List<String>.generate(15, (index) => 'tag ${index + 1}'),
        readings: readings,
      ),
      _readBook(
        title: 'Tags with spaces',
        tags: const ['science fiction', 'read with friends'],
        readings: readings,
      ),
      _readBook(
        title: 'Unicode tags',
        tags: const ['ficción', 'фантастика', 'ファンタジー', 'książki'],
        readings: readings,
      ),
      _readBook(
        title: 'Very long tag',
        tags: const [
          'The Very Long Series Name That Goes On, Book 12 of 20 (Special)',
        ],
        readings: readings,
      ),
      _readBook(
        title: 'Near-duplicate tags A',
        tags: const ['Fantasy', 'fantasy'],
        readings: readings,
      ),
      _readBook(
        title: 'Near-duplicate tags B',
        tags: const ['fantasy ', 'Fantasy!'],
        readings: readings,
      ),
    ];
  }

  static List<Book> _sort() {
    const titles = [
      'The Apple Tree',
      'A Brief Garden',
      'An Old River',
      '#Hashtag Story',
      '12 Small Rules',
      '2 Cities',
      'zebra in lowercase',
      'Ångström Notes',
      'Éclair Days',
      'apple tree, lowercase',
    ];
    const pages = [9, 10, 100, 1000, 99, 101, 5, 50, 500, 2];
    const authors = [
      'John Smith',
      'Smith John',
      'de la Cruz, Maria',
      'O\'Brien Liam',
      'van der Berg Anna',
    ];

    final books = List<Book>.empty(growable: true);

    for (var i = 0; i < titles.length; i++) {
      final finishDate = DateTime(_currentYear - 1, 1 + i, 10);

      books.add(_readBook(
        title: titles[i],
        author: authors[i % authors.length],
        pages: pages[i],
        rating: i.isEven ? _randomRating() : null,
        publicationYear: 1950 + i * 7,
        dateAdded: DateTime(_currentYear - 1 - i, 6, 1),
        // every third book has no finish date
        readings: i % 3 == 0
            ? [Reading(startDate: finishDate)]
            : [
                Reading(
                  startDate: _daysBefore(finishDate, 9),
                  finishDate: finishDate,
                ),
              ],
      ));
    }

    for (var i = 0; i < 3; i++) {
      books.add(_book(
        title: titles[i],
        author: _randomAuthor(),
        status: BookStatus.forLater,
        dateAdded: DateTime(_currentYear - 1, 1, 1 + i * 40),
        readings: [],
      ));
    }

    return books;
  }

  static List<Book> _year() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return [
      _readBook(
        title: 'Finished today',
        readings: [Reading(startDate: today, finishDate: today)],
      ),
      _readBook(
        title: 'One day reading',
        readings: [
          Reading(
            startDate: DateTime(now.year - 1, 1, 15),
            finishDate: DateTime(now.year - 1, 1, 15),
          ),
        ],
      ),
      _readBook(
        title: 'Whole year',
        readings: [
          Reading(
            startDate: DateTime(now.year - 1, 1, 1),
            finishDate: DateTime(now.year - 1, 12, 31),
          ),
        ],
      ),
      _readBook(
        title: 'Finished next year',
        readings: [
          Reading(
            startDate: DateTime(now.year + 1, 1, 2),
            finishDate: DateTime(now.year + 1, 1, 20),
          ),
        ],
      ),
      _readBook(
        title: 'Finished before start',
        readings: [
          Reading(
            startDate: DateTime(now.year - 1, 3, 20),
            finishDate: DateTime(now.year - 1, 3, 1),
          ),
        ],
      ),
    ];
  }

  static Book _readBook({
    required String title,
    String? author,
    required List<Reading> readings,
    int? pages = 300,
    int? rating,
    int? publicationYear,
    List<String> tags = const [],
    bool deleted = false,
    DateTime? dateAdded,
  }) {
    return _book(
      title: title,
      author: author ?? _randomAuthor(),
      status: BookStatus.read,
      readings: readings,
      pages: pages,
      rating: rating,
      publicationYear: publicationYear,
      tags: tags,
      deleted: deleted,
      dateAdded: dateAdded,
    );
  }

  static Book _book({
    required String title,
    required String author,
    required BookStatus status,
    required List<Reading> readings,
    int? rating,
    int? pages,
    BookFormat bookFormat = BookFormat.paperback,
    List<String> tags = const [],
    bool favourite = false,
    bool deleted = false,
    String? publisher,
    int? publicationYear,
    DateTime? dateAdded,
  }) {
    return Book(
      title: title,
      author: author,
      status: status,
      readings: readings,
      rating: rating,
      pages: pages,
      bookFormat: bookFormat,
      tags: [generatedTag, ...tags].join('|||||'),
      favourite: favourite,
      deleted: deleted,
      publisher: publisher,
      publicationYear: publicationYear,
      dateAdded: dateAdded ?? _dateAddedBefore(readings),
      dateModified: DateTime.now(),
    );
  }

  static DateTime _dateAddedBefore(List<Reading> readings) {
    final dates = [
      for (final reading in readings) ...[
        if (reading.startDate != null) reading.startDate!,
        if (reading.finishDate != null) reading.finishDate!,
      ],
    ]..sort();

    final base = dates.isNotEmpty ? dates.first : DateTime.now();
    return _notAfterToday(_daysBefore(base, _random.nextInt(60)));
  }

  static List<Reading> _randomReadings(
    BookStatus status,
    int fromYear,
    int toYear,
    int maxReadings,
  ) {
    if (maxReadings == 0 || status == BookStatus.forLater) return [];

    final count = 1 + _random.nextInt(maxReadings);
    final readings = List<Reading>.generate(count, (_) {
      final finishDate = _randomDateInYear(_randomYear(fromYear, toYear));

      return Reading(
        startDate: _daysBefore(finishDate, 1 + _random.nextInt(60)),
        finishDate: finishDate,
      );
    })
      ..sort((a, b) => a.finishDate!.compareTo(b.finishDate!));

    if (status == BookStatus.read) return readings;

    // in progress and unfinished books end with a reading without a finish
    // date, started after the last finished one
    final finishedReadings = readings.sublist(0, readings.length - 1);
    final startDate = finishedReadings.isEmpty
        ? readings.last.startDate!
        : _notAfterToday(
            _daysAfter(
              finishedReadings.last.finishDate!,
              1 + _random.nextInt(60),
            ),
          );

    return [...finishedReadings, Reading(startDate: startDate)];
  }

  static DateTime _randomDateInYear(int year) {
    final now = DateTime.now();

    if (year < now.year) {
      return DateTime(year, 1 + _random.nextInt(12), 1 + _random.nextInt(28));
    }

    // only days that already passed this year, utc avoids DST shifts
    final pastDays = DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(now.year, 1, 1))
        .inDays;

    return DateTime(now.year, 1, 1 + _random.nextInt(pastDays + 1));
  }

  static DateTime _notAfterToday(DateTime date) {
    return date.isAfter(_today) ? _today : date;
  }

  // calendar days, Duration(days: n) shifts by an hour across DST changes
  static DateTime _daysBefore(DateTime date, int days) {
    return DateTime(date.year, date.month, date.day - days);
  }

  static DateTime _daysAfter(DateTime date, int days) {
    return DateTime(date.year, date.month, date.day + days);
  }

  static int _randomYear(int fromYear, int toYear) {
    return fromYear + _random.nextInt(toYear - fromYear + 1);
  }

  static BookStatus _randomStatus() {
    final value = _random.nextInt(10);

    if (value < 6) return BookStatus.read;
    if (value < 7) return BookStatus.inProgress;
    if (value < 9) return BookStatus.forLater;
    return BookStatus.unfinished;
  }

  static BookFormat _randomFormat() => _pick(BookFormat.values);

  static int? _randomRating() {
    if (_random.nextInt(5) == 0) return null;

    // stored as tenths of a star, half stars allowed
    return 5 * (1 + _random.nextInt(10));
  }

  static List<String> _randomTags() {
    final tags = List<String>.of(_tags)..shuffle(_random);
    return tags.take(_random.nextInt(4)).toList();
  }

  static String _randomTitle() {
    final title = '${_pick(_adjectives)} ${_pick(_nouns)}';

    switch (_random.nextInt(3)) {
      case 0:
        return 'The $title';
      case 1:
        return '$title of the ${_pick(_nouns)}';
      default:
        return title;
    }
  }

  static String _randomAuthor() {
    return '${_pick(_firstNames)} ${_pick(_lastNames)}';
  }

  static T _pick<T>(List<T> items) => items[_random.nextInt(items.length)];
}
