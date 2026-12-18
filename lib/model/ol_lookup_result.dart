import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/book.dart';

class OLLookupResult {
  const OLLookupResult({
    required this.book,
    required this.reason,
    this.coverUrl,
    this.isLoading = false,
  });

  final Book book;
  final OLLookupProblem reason;
  final String? coverUrl;
  final bool isLoading;

  OLLookupResult copyWith({
    Book? book,
    bool? isLoading,
  }) {
    return OLLookupResult(
      book: book ?? this.book,
      reason: reason,
      coverUrl: coverUrl,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
