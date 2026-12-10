import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:settings_ui/settings_ui.dart';
import 'package:openreads/core/constants/developer_strings.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/backup/backup.dart';
import 'package:openreads/core/helpers/cross_platform/alert_dialog.dart';
import 'package:openreads/core/helpers/developer/book_generator.dart';
import 'package:openreads/core/helpers/developer/demo_books.dart';
import 'package:openreads/core/helpers/developer/developer_books.dart';
import 'package:openreads/core/helpers/developer/developer_diagnostics.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/bloc/challenge_bloc/challenge_bloc.dart';
import 'package:openreads/logic/bloc/theme_bloc/theme_bloc.dart';
import 'package:openreads/logic/cubit/developer_mode_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/common/data_loss_warning_dialog.dart';
import 'package:openreads/ui/developer_screen/widgets/widgets.dart';
import 'package:openreads/ui/settings_screen/widgets/widgets.dart';

class DeveloperScreen extends StatefulWidget {
  const DeveloperScreen({super.key});

  @override
  State<DeveloperScreen> createState() => _DeveloperScreenState();
}

class _DeveloperScreenState extends State<DeveloperScreen> {
  static const _countOptions = [10, 50, 100, 250, 500];
  static const _yearsBackOptions = [0, 2, 5, 10, 20, 35];
  static const _maxReadingsOptions = [0, 1, 2, 3];
  static const _coverPercentOptions = [0, 25, 50, 75, 100];
  static const _stressCounts = [1000, 5000];

  final int _currentYear = DateTime.now().year;

  bool _isBusy = false;
  int _generatedBooks = 0;
  int _allBooks = 0;

  int _count = 50;
  int _yearsBack = 5;
  BookStatus? _status;
  int _maxReadings = 1;
  bool _randomDetails = true;
  int _coverPercent = 50;

  Future<void> _refreshCounts() async {
    try {
      final generatedBooks = await DeveloperBooks.getGeneratedBooks();
      final allBooks = await DeveloperBooks.countAllBooks();

      if (!mounted) return;
      setState(() {
        _generatedBooks = generatedBooks.length;
        _allBooks = allBooks;
      });
    } catch (error) {
      BackupGeneral.showInfoSnackbar('${DeveloperStrings.failed}$error');
    }
  }

  // one operation at a time, taps are ignored until it ends
  Future<T?> _runWhileBusy<T>(Future<T> Function() task) async {
    if (_isBusy) return null;
    setState(() => _isBusy = true);

    // lets the progress bar show before synchronous work blocks the frame
    await WidgetsBinding.instance.endOfFrame;

    try {
      return await task();
    } catch (error) {
      BackupGeneral.showInfoSnackbar('${DeveloperStrings.failed}$error');
      return null;
    } finally {
      await _refreshCounts();
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _addBooks(List<Book> Function() createBooks) async {
    final stopwatch = Stopwatch()..start();
    final count = await _runWhileBusy(
      () => DeveloperBooks.addBooks(createBooks(), _coverPercent),
    );
    if (count == null) return;

    BackupGeneral.showInfoSnackbar(
      '${DeveloperStrings.added} $count ${DeveloperStrings.booksIn} '
      '${_formatDuration(stopwatch.elapsed)}',
    );
  }

  Future<void> _addDemoBooks() async {
    final stopwatch = Stopwatch()..start();
    var books = List<Book>.empty();
    final count = await _runWhileBusy(() async {
      books = await DemoBooks.generate();
      return DeveloperBooks.addDemoBooks(books);
    });
    if (count == null) return;
    if (!mounted) return;

    context.read<ChallengeBloc>().add(ChangeChallengeEvent(
          year: _currentYear,
          books: DemoBooks.challengeBooks,
          pages: DemoBooks.challengePages,
        ));

    final withoutCover = books.where((book) => !book.hasCover).length;

    BackupGeneral.showInfoSnackbar(
      '${DeveloperStrings.added} $count ${DeveloperStrings.booksIn} '
      '${_formatDuration(stopwatch.elapsed)}, '
      '${DeveloperStrings.withoutCover} $withoutCover',
    );
  }

  Future<void> _removeBooks(Future<int> Function() removeBooks) async {
    final stopwatch = Stopwatch()..start();
    final count = await _runWhileBusy(removeBooks);
    if (count == null) return;

    BackupGeneral.showInfoSnackbar(
      '${DeveloperStrings.removed} $count ${DeveloperStrings.booksIn} '
      '${_formatDuration(stopwatch.elapsed)}',
    );
  }

  Future<void> _removeGeneratedBooks() async {
    final generatedBooks = await _runWhileBusy(
      DeveloperBooks.getGeneratedBooks,
    );

    if (generatedBooks == null) return;
    if (!mounted) return;

    if (generatedBooks.isEmpty) {
      BackupGeneral.showInfoSnackbar(DeveloperStrings.noGeneratedBooks);
      return;
    }

    final confirmed = await _showRemoveGeneratedConfirmation(
      generatedBooks.length,
    );

    if (confirmed != true) return;
    if (!mounted) return;

    await _removeBooks(DeveloperBooks.removeGeneratedBooks);
  }

  Future<bool?> _showRemoveGeneratedConfirmation(int count) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return buildPlatformSpecificAlertDialog(
          title: const Text(DeveloperStrings.removeGeneratedBooksTitle),
          content: Text(
            '${DeveloperStrings.removeGeneratedBooksWarning}$count',
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: Platform.isIOS
              ? [
                  CupertinoDialogAction(
                    isDefaultAction: true,
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(DeveloperStrings.cancel),
                  ),
                  CupertinoDialogAction(
                    isDestructiveAction: true,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text(DeveloperStrings.remove),
                  ),
                ]
              : [
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(cornerRadius),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(DeveloperStrings.cancel),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(cornerRadius),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text(DeveloperStrings.remove),
                  ),
                ],
        );
      },
    );
  }

  Future<void> _removeAllBooks() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const DataLossWarningDialog(
        title: DeveloperStrings.removeAllBooksTitle,
        message: DeveloperStrings.removeAllBooksWarning,
      ),
    );

    if (confirmed != true) return;
    if (!mounted) return;

    await _removeBooks(DeveloperBooks.removeAllBooks);
  }

  Future<void> _showReport(
    String title,
    Future<String?> Function() createReport,
  ) async {
    final report = await _runWhileBusy(createReport);

    // also null when a file picker was cancelled
    if (report == null) return;
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => DeveloperReportDialog(
        title: title,
        report: report,
      ),
    );
  }

  void _showOptionsDialog<T>({
    required String title,
    required List<T> options,
    required String Function(T) getLabel,
    required void Function(T) onSelected,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cornerRadius),
          ),
          backgroundColor: Theme.of(context).colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                for (final option in options) ...[
                  SettingsDialogButton(
                    text: getLabel(option),
                    onPressed: () {
                      setState(() => onSelected(option));
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(height: 5),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _disableDeveloperMode() {
    context.read<DeveloperModeCubit>().setDeveloperMode(false);
    BackupGeneral.showInfoSnackbar(DeveloperStrings.developerModeDisabled);
    Navigator.of(context).pop();
  }

  List<Book> _generateBooks() {
    return BookGenerator.generate(
      count: _count,
      fromYear: _currentYear - _yearsBack,
      toYear: _currentYear,
      status: _status,
      maxReadings: _maxReadings,
      randomDetails: _randomDetails,
    );
  }

  List<Book> _generateStressBooks(int count) {
    return BookGenerator.generate(
      count: count,
      fromYear: _currentYear - 10,
      toYear: _currentYear,
      maxReadings: 2,
      randomDetails: true,
    );
  }

  String _formatDuration(Duration duration) {
    return '${(duration.inMilliseconds / 1000).toStringAsFixed(1)} s';
  }

  String _getYearsLabel(int yearsBack) {
    return '${_currentYear - yearsBack} - $_currentYear';
  }

  String _getStatusLabel(BookStatus? status) {
    switch (status) {
      case BookStatus.read:
        return DeveloperStrings.statusRead;
      case BookStatus.inProgress:
        return DeveloperStrings.statusInProgress;
      case BookStatus.forLater:
        return DeveloperStrings.statusForLater;
      case BookStatus.unfinished:
        return DeveloperStrings.statusUnfinished;
      default:
        return DeveloperStrings.randomStatus;
    }
  }

  String _getPresetLabel(DeveloperPreset preset) {
    switch (preset) {
      case DeveloperPreset.yearBoundary:
        return DeveloperStrings.presetYearBoundary;
      case DeveloperPreset.partialDates:
        return DeveloperStrings.presetPartialDates;
      case DeveloperPreset.busyYear:
        return DeveloperStrings.presetBusyYear;
      case DeveloperPreset.everyMonth:
        return DeveloperStrings.presetEveryMonth;
      case DeveloperPreset.crossMonth:
        return DeveloperStrings.presetCrossMonth;
      case DeveloperPreset.reReads:
        return DeveloperStrings.presetReReads;
      case DeveloperPreset.statuses:
        return DeveloperStrings.presetStatuses;
      case DeveloperPreset.oddMetadata:
        return DeveloperStrings.presetOddMetadata;
      case DeveloperPreset.tags:
        return DeveloperStrings.presetTags;
      case DeveloperPreset.sort:
        return DeveloperStrings.presetSort;
      case DeveloperPreset.year:
        return DeveloperStrings.presetYear;
    }
  }

  String _getPresetDescription(DeveloperPreset preset) {
    switch (preset) {
      case DeveloperPreset.yearBoundary:
        return DeveloperStrings.presetYearBoundaryDescription;
      case DeveloperPreset.partialDates:
        return DeveloperStrings.presetPartialDatesDescription;
      case DeveloperPreset.busyYear:
        return DeveloperStrings.presetBusyYearDescription;
      case DeveloperPreset.everyMonth:
        return DeveloperStrings.presetEveryMonthDescription;
      case DeveloperPreset.crossMonth:
        return DeveloperStrings.presetCrossMonthDescription;
      case DeveloperPreset.reReads:
        return DeveloperStrings.presetReReadsDescription;
      case DeveloperPreset.statuses:
        return DeveloperStrings.presetStatusesDescription;
      case DeveloperPreset.oddMetadata:
        return DeveloperStrings.presetOddMetadataDescription;
      case DeveloperPreset.tags:
        return DeveloperStrings.presetTagsDescription;
      case DeveloperPreset.sort:
        return DeveloperStrings.presetSortDescription;
      case DeveloperPreset.year:
        return DeveloperStrings.presetYearDescription;
    }
  }

  @override
  void initState() {
    super.initState();
    _refreshCounts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          DeveloperStrings.developerTools,
          style: TextStyle(fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          _isBusy ? _buildProgress() : const SizedBox(),
          Expanded(
            child: AbsorbPointer(
              absorbing: _isBusy,
              child: BlocBuilder<ThemeBloc, ThemeState>(
                builder: (context, state) {
                  late final bool amoledDark;

                  if (state is SetThemeState) {
                    amoledDark = state.amoledDark;
                  } else {
                    amoledDark = false;
                  }

                  return SettingsList(
                    contentPadding: const EdgeInsets.only(top: 10),
                    darkTheme: SettingsThemeData(
                      settingsListBackground: amoledDark
                          ? Colors.black
                          : Theme.of(context)
                              .colorScheme
                              .surfaceContainerLowest,
                    ),
                    lightTheme: SettingsThemeData(
                      settingsListBackground:
                          Theme.of(context).colorScheme.surfaceContainerLowest,
                    ),
                    sections: [
                      _buildSection(
                        title: DeveloperStrings.library,
                        tiles: [_buildLibraryCounts()],
                      ),
                      _buildSection(
                        title: DeveloperStrings.generator,
                        tiles: _buildGeneratorTiles(),
                      ),
                      _buildSection(
                        title: DeveloperStrings.presets,
                        tiles: _buildPresetTiles(),
                      ),
                      _buildSection(
                        title: DeveloperStrings.cleanup,
                        tiles: [
                          _buildRemoveGeneratedBooks(),
                          _buildRemoveAllBooks(),
                        ],
                      ),
                      _buildSection(
                        title: DeveloperStrings.debugging,
                        tiles: _buildDebuggingTiles(),
                      ),
                      _buildSection(
                        title: DeveloperStrings.developerMode,
                        tiles: [_buildDisableDeveloperMode()],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Text(
            DeveloperStrings.working,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  SettingsSection _buildSection({
    required String title,
    required List<SettingsTile> tiles,
  }) {
    return SettingsSection(
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      tiles: tiles,
    );
  }

  SettingsTile _buildTile({
    required String title,
    String? description,
    required IconData iconData,
    Color? color,
    Function()? onPressed,
  }) {
    return SettingsTile(
      title: Text(
        title,
        style: TextStyle(fontSize: 16, color: color),
      ),
      leading: Icon(iconData, color: color),
      description: (description != null)
          ? Text(description, style: TextStyle(color: color))
          : null,
      onPressed: (onPressed != null) ? (_) => onPressed() : null,
    );
  }

  SettingsTile _buildLibraryCounts() {
    return _buildTile(
      title: DeveloperStrings.generatedBooks,
      description: '$_generatedBooks ${DeveloperStrings.ofAllBooks} '
          '$_allBooks',
      iconData: Icons.library_books_rounded,
    );
  }

  List<SettingsTile> _buildGeneratorTiles() {
    return [
      _buildTile(
        title: DeveloperStrings.numberOfBooks,
        description: '$_count',
        iconData: Icons.numbers_rounded,
        onPressed: () => _showOptionsDialog<int>(
          title: DeveloperStrings.numberOfBooks,
          options: _countOptions,
          getLabel: (count) => '$count',
          onSelected: (count) => _count = count,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.years,
        description: _getYearsLabel(_yearsBack),
        iconData: Icons.date_range_rounded,
        onPressed: () => _showOptionsDialog<int>(
          title: DeveloperStrings.years,
          options: _yearsBackOptions,
          getLabel: _getYearsLabel,
          onSelected: (yearsBack) => _yearsBack = yearsBack,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.status,
        description: _getStatusLabel(_status),
        iconData: Icons.bookmark_rounded,
        onPressed: () => _showOptionsDialog<BookStatus?>(
          title: DeveloperStrings.status,
          options: [null, ...BookStatus.values],
          getLabel: _getStatusLabel,
          onSelected: (status) => _status = status,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.maxReadings,
        description: '$_maxReadings',
        iconData: Icons.repeat_rounded,
        onPressed: () => _showOptionsDialog<int>(
          title: DeveloperStrings.maxReadings,
          options: _maxReadingsOptions,
          getLabel: (maxReadings) => '$maxReadings',
          onSelected: (maxReadings) => _maxReadings = maxReadings,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.randomDetails,
        description:
            '${_randomDetails ? DeveloperStrings.on : DeveloperStrings.off}'
            ': ${DeveloperStrings.randomDetailsDescription}',
        iconData: Icons.shuffle_rounded,
        onPressed: () => _showOptionsDialog<bool>(
          title: DeveloperStrings.randomDetails,
          options: const [true, false],
          getLabel: (randomDetails) =>
              randomDetails ? DeveloperStrings.on : DeveloperStrings.off,
          onSelected: (randomDetails) => _randomDetails = randomDetails,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.covers,
        description: '$_coverPercent%, ${DeveloperStrings.coversDescription}',
        iconData: Icons.image_rounded,
        onPressed: () => _showOptionsDialog<int>(
          title: DeveloperStrings.covers,
          options: _coverPercentOptions,
          getLabel: (coverPercent) => '$coverPercent%',
          onSelected: (coverPercent) => _coverPercent = coverPercent,
        ),
      ),
      _buildTile(
        title: '${DeveloperStrings.generate} $_count ${DeveloperStrings.books}',
        iconData: Icons.auto_awesome_rounded,
        color: Theme.of(context).colorScheme.primary,
        onPressed: () => _addBooks(_generateBooks),
      ),
    ];
  }

  List<SettingsTile> _buildPresetTiles() {
    return [
      _buildTile(
        title: DeveloperStrings.storeScreenshots,
        description: DeveloperStrings.storeScreenshotsDescription,
        iconData: Icons.photo_camera_rounded,
        onPressed: _addDemoBooks,
      ),
      for (final preset in DeveloperPreset.values)
        _buildTile(
          title: _getPresetLabel(preset),
          description: _getPresetDescription(preset),
          iconData: Icons.playlist_add_rounded,
          onPressed: () => _addBooks(
            () => BookGenerator.generatePreset(preset),
          ),
        ),
      for (final count in _stressCounts)
        _buildTile(
          title: '${DeveloperStrings.stress} $count',
          description: DeveloperStrings.stressDescription,
          iconData: Icons.speed_rounded,
          onPressed: () => _addBooks(() => _generateStressBooks(count)),
        ),
    ];
  }

  SettingsTile _buildRemoveGeneratedBooks() {
    return _buildTile(
      title: DeveloperStrings.removeGeneratedBooks,
      iconData: Icons.cleaning_services_rounded,
      onPressed: _removeGeneratedBooks,
    );
  }

  SettingsTile _buildRemoveAllBooks() {
    return _buildTile(
      title: DeveloperStrings.removeAllBooks,
      iconData: Icons.delete_forever_rounded,
      color: Theme.of(context).colorScheme.error,
      onPressed: _removeAllBooks,
    );
  }

  List<SettingsTile> _buildDebuggingTiles() {
    return [
      _buildTile(
        title: DeveloperStrings.debugInfo,
        description: DeveloperStrings.debugInfoDescription,
        iconData: Icons.info_outline_rounded,
        onPressed: () => _showReport(
          DeveloperStrings.debugInfo,
          () => DeveloperDiagnostics.getDebugInfo(
            appLocale: context.locale.toString(),
          ),
        ),
      ),
      _buildTile(
        title: DeveloperStrings.integrityCheck,
        description: DeveloperStrings.integrityCheckDescription,
        iconData: Icons.fact_check_rounded,
        onPressed: () => _showReport(
          DeveloperStrings.integrityCheck,
          DeveloperDiagnostics.checkIntegrity,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.openLibraryCheck,
        description: DeveloperStrings.openLibraryCheckDescription,
        iconData: Icons.wifi_rounded,
        onPressed: () => _showReport(
          DeveloperStrings.openLibraryCheck,
          DeveloperDiagnostics.checkOpenLibrary,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.backupDryRun,
        description: DeveloperStrings.backupDryRunDescription,
        iconData: Icons.settings_backup_restore_rounded,
        onPressed: () => _showReport(
          DeveloperStrings.backupDryRun,
          DeveloperDiagnostics.checkBackupFile,
        ),
      ),
      _buildTile(
        title: DeveloperStrings.clearImageCache,
        description: DeveloperStrings.clearImageCacheDescription,
        iconData: Icons.image_not_supported_rounded,
        onPressed: () => _showReport(
          DeveloperStrings.clearImageCache,
          DeveloperDiagnostics.clearImageCache,
        ),
      ),
    ];
  }

  SettingsTile _buildDisableDeveloperMode() {
    return _buildTile(
      title: DeveloperStrings.disableDeveloperMode,
      description: DeveloperStrings.disableDeveloperModeDescription,
      iconData: Icons.developer_mode_rounded,
      onPressed: _disableDeveloperMode,
    );
  }
}
