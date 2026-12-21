import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:diacritic/diacritic.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blurhash_dart/blurhash_dart.dart' as blurhash_dart;
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/generated/locale_keys.g.dart';

import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/reading_time.dart';
import 'package:openreads/core/constants/edition_languages.dart';
import 'package:openreads/model/ol_edition_result.dart';

Future generateBlurHash(Uint8List bytes, BuildContext context) async {
  final blurHashStringTmp = await createBlurHash(bytes);

  if (!context.mounted) return;

  context.read<EditBookCubit>().setBlurHash(blurHashStringTmp);
}

Future<String?> createBlurHash(Uint8List? bytes) async {
  if (bytes == null) return null;

  ui.Codec? codec;
  ui.Image? decoded;

  try {
    // a 2x2 hash only keeps the low frequencies, so the image is decoded
    // natively at a small size and only that copy is encoded in Dart
    codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: 100,
      allowUpscaling: false,
    );
    decoded = (await codec.getNextFrame()).image;

    final pixels = await decoded.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final width = decoded.width;
    final height = decoded.height;

    if (pixels == null) return null;

    final image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: pixels.buffer,
      bytesOffset: pixels.offsetInBytes,
      numChannels: 4,
    );

    return blurhash_dart.BlurHash.encode(
      image,
      numCompX: Constants.blurHashX,
      numCompY: Constants.blurHashY,
    ).hash;
  } catch (error) {
    return null;
  } finally {
    decoded?.dispose();
    codec?.dispose();
  }
}

void errorSnackBar(String message) async {
  final snackBar = SnackBar(content: Text(message));
  snackbarKey.currentState?.showSnackBar(snackBar);
}

DateTime? getLatestFinishDate(Book book) {
  if (book.readings.isEmpty) return null;

  final readingsWithFinishDate =
      book.readings.where((e) => e.finishDate != null);

  if (readingsWithFinishDate.isEmpty) return null;

  return readingsWithFinishDate
      .map((e) => e.finishDate)
      .reduce((value, element) => value!.isAfter(element!) ? value : element);
}

DateTime? getLatestStartDate(Book book) {
  if (book.readings.isEmpty) return null;

  final readingsWithStartDate = book.readings.where((e) => e.startDate != null);

  if (readingsWithStartDate.isEmpty) return null;

  return readingsWithStartDate
      .map((e) => e.startDate)
      .reduce((value, element) => value!.isAfter(element!) ? value : element);
}

String formatDateOrToday(DateTime date) {
  if (DateUtils.isSameDay(date, DateTime.now())) {
    return LocaleKeys.today.tr();
  }

  return dateFormat.format(date);
}

ReadingTime? getReadingTime(Reading reading) {
  if (reading.customReadingTime != null) return reading.customReadingTime;

  final startDate = reading.startDate;
  final finishDate = reading.finishDate;
  if (startDate == null || finishDate == null) return null;
  if (isFinishBeforeStart(reading)) return null;

  final days = finishDate.difference(startDate).inDays + 1;

  return ReadingTime.toMilliSeconds(days, 0, 0);
}

bool isFinishBeforeStart(Reading reading) {
  final startDate = reading.startDate;
  final finishDate = reading.finishDate;
  if (startDate == null || finishDate == null) return false;

  return finishDate.isBefore(startDate);
}

Future<CroppedFile?> cropImage(BuildContext context, Uint8List cover) async {
  final colorScheme = Theme.of(context).colorScheme;

  //write temporary file as ImageCropper requires a file
  final tmpCoverTimestamp = DateTime.now().millisecondsSinceEpoch;
  final tmpCoverFile = File(
    '${appTempDirectory.path}/$tmpCoverTimestamp.jpg',
  );
  await tmpCoverFile.writeAsBytes(cover);

  return await ImageCropper().cropImage(
    maxWidth: 1024,
    maxHeight: 1024,
    sourcePath: tmpCoverFile.path,
    compressQuality: 90,
    uiSettings: [
      AndroidUiSettings(
        toolbarTitle: LocaleKeys.edit_cover.tr(),
        toolbarColor: Colors.black,
        statusBarLight: false,
        toolbarWidgetColor: Colors.white,
        backgroundColor: colorScheme.surface,
        cropGridColor: Colors.black87,
        activeControlsWidgetColor: colorScheme.primary,
        cropFrameColor: Colors.black87,
        lockAspectRatio: false,
        hideBottomControls: false,
      ),
      IOSUiSettings(
        title: LocaleKeys.edit_cover.tr(),
        cancelButtonTitle: LocaleKeys.cancel.tr(),
        doneButtonTitle: LocaleKeys.save.tr(),
        rotateButtonsHidden: false,
        rotateClockwiseButtonHidden: true,
        aspectRatioPickerButtonHidden: false,
        aspectRatioLockDimensionSwapEnabled: false,
      ),
    ],
  );
}

// the cover keeps its own shape during the flight and only near the list
// its frame changes to the list's crop, so it lands without a jump
Widget buildCoverHeroFlight(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final isPush = flightDirection == HeroFlightDirection.push;
  final bigHeroContext = isPush ? toHeroContext : fromHeroContext;
  final smallHeroContext = isPush ? fromHeroContext : toHeroContext;
  final bigChild = (bigHeroContext.widget as Hero).child;
  final smallChild = (smallHeroContext.widget as Hero).child;
  final bigSize = (bigHeroContext.findRenderObject() as RenderBox?)?.size;

  if (bigSize == null) return bigChild;

  final bigRadius = _getCoverRadius(bigChild);
  final smallRadius = _getCoverRadius(smallChild);

  return AnimatedBuilder(
    animation: animation,
    builder: (context, child) {
      final t = animation.value;
      // the cover is lifted mid-flight, so it looks picked up
      final lift = math.sin(math.pi * t);
      final shape = const Interval(0, 0.35).transform(t);

      return LayoutBuilder(
        builder: (context, constraints) {
          final box = constraints.biggest;
          final contained = applyBoxFit(BoxFit.contain, bigSize, box);
          final coverSize = Size.lerp(box, contained.destination, shape)!;
          final radius = BorderRadiusGeometry.lerp(smallRadius, bigRadius, t)!;

          return Center(
            child: SizedBox.fromSize(
              size: coverSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha((70 * lift).round()),
                      blurRadius: 24 * lift,
                      offset: Offset(0, 10 * lift),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox.fromSize(size: bigSize, child: child),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
    child: bigChild is ClipRRect ? bigChild.child : bigChild,
  );
}

BorderRadiusGeometry _getCoverRadius(Widget heroChild) {
  if (heroChild is ClipRRect) return heroChild.borderRadius;

  return BorderRadius.circular(8);
}

// lowercase, no accents, punctuation as spaces
String normalizeForSearch(String text) {
  return removeDiacritics(text.toLowerCase())
      .replaceAll(RegExp(r'[\p{P}\p{S}\s]+', unicode: true), ' ')
      .trim();
}

const _leadingArticles = [
  'the',
  'a',
  'an',
  'der',
  'die',
  'das',
  'le',
  'la',
  'les',
  'el',
  'los',
  'las',
  'il',
  'lo',
  'gli',
];

String getTitleSortKey(String title, bool ignoreArticles) {
  final key = removeDiacritics(title.toLowerCase()).trim();
  if (!ignoreArticles) return key;

  // French and Italian l' is joined with the next word (L'Étranger)
  final elision = RegExp(r"^l['’]\s*");
  if (elision.hasMatch(key)) return key.replaceFirst(elision, '');

  final firstSpace = key.indexOf(' ');
  if (firstSpace > 0 &&
      _leadingArticles.contains(key.substring(0, firstSpace))) {
    return key.substring(firstSpace + 1).trimLeft();
  }

  return key;
}

// editions without a language or with a rare one
const otherEditionLanguage = '';

String getEditionLanguage(OLEditionResult edition) {
  final code = edition.languageCode;

  return editionLanguages.containsKey(code) ? code! : otherEditionLanguage;
}

bool isAppEditionLanguage(String language, Locale appLocale) =>
    editionLanguages[language]?.locale.languageCode == appLocale.languageCode;

String getEditionLanguageName(String language) =>
    editionLanguages[language]?.fullName ?? LocaleKeys.other_editions.tr();

String getEditionLine(OLEditionResult? edition, int? firstPublishYear) {
  return [
    editionLanguages[edition?.languageCode]?.fullName,
    edition?.publishers?.firstOrNull,
    edition?.year ?? firstPublishYear?.toString(),
  ].nonNulls.join(' · ');
}

// app language first, then the most common ones
List<String> sortEditionLanguages(
  Iterable<OLEditionResult> editions,
  Locale appLocale,
) {
  final counts = <String, int>{};
  for (final edition in editions) {
    final language = getEditionLanguage(edition);
    counts[language] = (counts[language] ?? 0) + 1;
  }

  final languages = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

  return [
    ...languages.where((language) => isAppEditionLanguage(language, appLocale)),
    ...languages.where(
      (language) =>
          !isAppEditionLanguage(language, appLocale) &&
          language != otherEditionLanguage,
    ),
    if (languages.contains(otherEditionLanguage)) otherEditionLanguage,
  ];
}

List<OLEditionResult> sortEditionsByCover(List<OLEditionResult> editions) {
  return [
    ...editions.where((edition) => edition.cover != null),
    ...editions.where((edition) => edition.cover == null),
  ];
}
