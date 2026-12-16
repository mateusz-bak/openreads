import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/book.dart';

class MissingCover {
  const MissingCover({
    required this.book,
    required this.reason,
    this.coverUrl,
    this.isLoading = false,
  });

  final Book book;
  final MissingCoverReason reason;
  final String? coverUrl;
  final bool isLoading;

  MissingCover copyWith({
    Book? book,
    bool? isLoading,
  }) {
    return MissingCover(
      book: book ?? this.book,
      reason: reason,
      coverUrl: coverUrl,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
