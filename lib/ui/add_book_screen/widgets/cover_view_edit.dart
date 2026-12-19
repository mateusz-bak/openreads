// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/resources/open_library_service.dart';

import 'package:openreads/core/constants/constants.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/main.dart';
import 'package:openreads/ui/add_book_screen/widgets/edit_cover_options.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';
import 'package:openreads/ui/search_covers_screen/search_covers_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CoverViewEdit extends StatefulWidget {
  const CoverViewEdit({super.key});

  static const double width = 130;
  static const double height = 195;

  static showInfoSnackbar(String message) {
    final snackBar = SnackBar(content: Text(message));
    snackbarKey.currentState?.showSnackBar(snackBar);
  }

  @override
  State<CoverViewEdit> createState() => _CoverViewEditState();
}

class _CoverViewEditState extends State<CoverViewEdit> {
  bool _isCoverLoading = false;

  void _setCoverLoading(bool value) {
    setState(() {
      _isCoverLoading = value;
    });
  }

  void _loadCoverFromStorage(BuildContext context) async {
    _setCoverLoading(true);
    Navigator.of(context).pop();

    final photoXFile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
    );

    if (photoXFile == null) {
      _setCoverLoading(false);
      return;
    }

    final croppedPhoto = await cropImage(
      context,
      await photoXFile.readAsBytes(),
    );

    if (croppedPhoto == null) {
      _setCoverLoading(false);
      return;
    }

    final croppedPhotoBytes = await croppedPhoto.readAsBytes();

    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }

    await generateBlurHash(croppedPhotoBytes, context);
    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }

    context.read<EditBookCoverCubit>().setCover(croppedPhotoBytes);
    context.read<EditBookCubit>().setHasCover(true);

    _setCoverLoading(false);
  }

  void _editCurrentCover(BuildContext context) async {
    _setCoverLoading(true);
    Navigator.of(context).pop();

    final cover = context.read<EditBookCoverCubit>().state;

    if (cover == null) {
      _setCoverLoading(false);
      return;
    }

    final croppedPhoto = await cropImage(context, cover);

    if (croppedPhoto == null) {
      _setCoverLoading(false);
      return;
    }

    final croppedPhotoBytes = await croppedPhoto.readAsBytes();

    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }

    await generateBlurHash(croppedPhotoBytes, context);

    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }

    context.read<EditBookCoverCubit>().setCover(croppedPhotoBytes);
    context.read<EditBookCubit>().setHasCover(true);

    _setCoverLoading(false);
  }

  _deleteCover(BuildContext context) async {
    _setCoverLoading(true);

    context.read<EditBookCubit>().setHasCover(false);
    context.read<EditBookCubit>().setBlurHash(null);
    context.read<EditBookCoverCubit>().setCover(null);

    _setCoverLoading(false);
  }

  void _removeCover(BuildContext context) {
    Navigator.of(context).pop();
    _deleteCover(context);
  }

  _loadCoverFromOpenLibrary(BuildContext context) async {
    Navigator.of(context).pop();

    final isbn = context.read<EditBookCubit>().state.isbn;

    if (isbn == null) {
      CoverViewEdit.showInfoSnackbar(LocaleKeys.isbn_cannot_be_empty.tr());
      return;
    }

    _setCoverLoading(true);

    final cover = await OpenLibraryService().getCover(isbn);

    if (cover == null) {
      CoverViewEdit.showInfoSnackbar(LocaleKeys.cover_not_found_in_ol.tr());
      _setCoverLoading(false);
      return;
    }

    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }
    await generateBlurHash(cover, context);

    if (!context.mounted) {
      _setCoverLoading(false);
      return;
    }
    context.read<EditBookCoverCubit>().setCover(cover);
    context.read<EditBookCubit>().setHasCover(true);

    _setCoverLoading(false);
  }

  _showDuckDuckGoWarning(BuildContext context) {
    showDialog(
        context: context,
        builder: (BuildContext _) {
          return DuckDuckGoAlert(
            openDuckDuckGoSearchScreen: _openDuckDuckGoSearchScreen,
          );
        });
  }

  _searchForCoverOnline(BuildContext context) async {
    Navigator.of(context).pop();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool? showDuckDuckGoWarning =
        prefs.getBool(SharedPreferencesKeys.duckDuckGoWarning);

    if (showDuckDuckGoWarning == false) {
      _openDuckDuckGoSearchScreen(context);
    } else {
      _showDuckDuckGoWarning(context);
    }
  }

  _openDuckDuckGoSearchScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SearchCoversScreen(
          book: context.read<EditBookCubit>().state,
        ),
      ),
    );
  }

  showCoverLoadBottomSheet(BuildContext context) {
    FocusManager.instance.primaryFocus?.unfocus();

    if (Platform.isIOS) {
      showCupertinoModalBottomSheet(
        context: context,
        expand: false,
        builder: (_) {
          return EditCoverOptions(
            loadCoverFromStorage: () => _loadCoverFromStorage(context),
            searchForCoverOnline: () => _searchForCoverOnline(context),
            loadCoverFromOpenLibrary: () => _loadCoverFromOpenLibrary(context),
            editCurrentCover: () => _editCurrentCover(context),
            removeCover: () => _removeCover(context),
          );
        },
      );
    } else {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        elevation: 0,
        backgroundColor: Theme.of(context).colorScheme.surface,
        builder: (modalContext) {
          return EditCoverOptions(
            loadCoverFromStorage: () => _loadCoverFromStorage(context),
            searchForCoverOnline: () => _searchForCoverOnline(context),
            loadCoverFromOpenLibrary: () => _loadCoverFromOpenLibrary(context),
            editCurrentCover: () => _editCurrentCover(context),
            removeCover: () => _removeCover(context),
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<EditBookCoverCubit, Uint8List?>(
      buildWhen: (p, c) => p != c,
      builder: (context, cover) {
        final box = SizedBox(
          width: CoverViewEdit.width,
          height: CoverViewEdit.height,
          child: Material(
            color: cover != null
                ? Colors.transparent
                : colorScheme.primary.withAlpha(26),
            borderRadius: BorderRadius.circular(cornerRadius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showCoverLoadBottomSheet(context),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  cover != null
                      ? _buildCoverImage(cover)
                      : _buildNoCover(colorScheme),
                  if (cover != null || _isCoverLoading)
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: _buildBadge(colorScheme),
                    ),
                ],
              ),
            ),
          ),
        );

        if (cover == null) return _buildDottedBorder(colorScheme, box);

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cornerRadius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(51),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: box,
        );
      },
    );
  }

  Widget _buildDottedBorder(ColorScheme colorScheme, Widget child) {
    return DottedBorder(
      options: RoundedRectDottedBorderOptions(
        radius: Radius.circular(cornerRadius),
        dashPattern: const [8, 6],
        color: colorScheme.onSurface.withAlpha(77),
        strokeWidth: 2,
        padding: EdgeInsets.zero,
      ),
      child: child,
    );
  }

  Widget _buildCoverImage(Uint8List cover) {
    return Image.memory(
      cover,
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;

        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: context.motion(AppMotion.medium),
          curve: AppMotion.enter,
          child: child,
        );
      },
    );
  }

  Widget _buildNoCover(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.image, size: 28, color: colorScheme.primary),
          const SizedBox(height: 6),
          Text(
            LocaleKeys.click_to_add_cover.tr(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(ColorScheme colorScheme) {
    return Container(
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(51),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: _isCoverLoading
          ? CircularProgressIndicator(
              strokeWidth: 2,
              color: colorScheme.onSecondaryContainer,
            )
          : Icon(
              Icons.edit,
              size: 18,
              color: colorScheme.onSecondaryContainer,
            ),
    );
  }
}
