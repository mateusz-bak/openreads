import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/reading_time.dart';
import 'package:openreads/ui/add_book_screen/widgets/reading_time_field.dart';
import 'package:openreads/ui/add_book_screen/widgets/widgets.dart';

class ReadingRow extends StatefulWidget {
  const ReadingRow({
    super.key,
    required this.index,
    required this.count,
    required this.reading,
    required this.growIn,
    this.showErrorRequest = 0,
  });

  final int index;
  final int count;
  final Reading reading;
  final bool growIn;

  final int showErrorRequest;

  @override
  State<ReadingRow> createState() => _ReadingRowState();
}

class _ReadingRowState extends State<ReadingRow>
    with SingleTickerProviderStateMixin {
  static const double _gap = 12;
  static const double _headerHeight = 56;
  static const double _dotCenter = _gap + _headerHeight / 2;

  static const Duration _moveDuration = Durations.long4;

  late final AnimationController _growController = AnimationController(
    vsync: this,
    value: widget.growIn ? 0 : 1,
  );
  late final Animation<double> _grow = CurvedAnimation(
    parent: _growController,
    curve: AppMotion.standard,
  );

  bool _isOpen = false;

  bool get _isDimmed => widget.count > 1 && widget.index > 0;

  void _delete() async {
    if (_growController.status == AnimationStatus.reverse) return;
    FocusManager.instance.primaryFocus?.unfocus();

    await _growController.reverse();
    if (!mounted) return;

    context.read<EditBookCubit>().removeReading(widget.index);
  }

  void _showError() async {
    setState(() => _isOpen = true);

    await Future.delayed(context.motion(_moveDuration));
    if (!mounted) return;

    await Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: context.motion(AppMotion.medium),
      curve: AppMotion.standard,
    );
  }

  void _toggle() {
    FocusManager.instance.primaryFocus?.unfocus();

    setState(() => _isOpen = !_isOpen);
  }

  String _getName() {
    if (widget.index == 0 && widget.reading.finishDate == null) {
      return LocaleKeys.reading_now.tr();
    }

    if (widget.index == widget.count - 1) return LocaleKeys.first_read.tr();

    return LocaleKeys.re_read.tr();
  }

  String _getDates() {
    final startDate = widget.reading.startDate;
    final finishDate = widget.reading.finishDate;

    final start = startDate != null
        ? formatDateOrToday(startDate)
        : LocaleKeys.start_date.tr();
    final finish = finishDate != null
        ? formatDateOrToday(finishDate)
        : LocaleKeys.finish_date.tr();

    return '$start - $finish';
  }

  void _showStartDatePicker() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (Platform.isIOS) {
      showCupertinoModalPopup(
          context: context,
          builder: (_) {
            return CupertinoDatePickerBottomSheet(
              text: LocaleKeys.select_start_date.tr(),
              initialDate: widget.reading.startDate ?? DateTime.now(),
              onDateTimeChanged: (value) {
                context.read<EditBookCubit>().setReadingStartDate(
                      value,
                      widget.index,
                    );
              },
            );
          });
    } else {
      final startDate = await showDatePicker(
        context: context,
        initialDate: widget.reading.startDate ?? DateTime.now(),
        firstDate: DateTime(1970),
        lastDate: DateTime.now(),
        helpText: LocaleKeys.select_start_date.tr(),
      );

      if (mounted && startDate != null) {
        context.read<EditBookCubit>().setReadingStartDate(
              startDate,
              widget.index,
            );
      }
    }
  }

  void _showFinishDatePicker() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (Platform.isIOS) {
      showCupertinoModalPopup(
          context: context,
          builder: (_) {
            return CupertinoDatePickerBottomSheet(
              text: LocaleKeys.select_finish_date.tr(),
              initialDate: widget.reading.finishDate ?? DateTime.now(),
              onDateTimeChanged: (value) {
                context.read<EditBookCubit>().setReadingFinishDate(
                      value,
                      widget.index,
                    );
              },
            );
          });
    } else {
      final finishDate = await showDatePicker(
        context: context,
        initialDate: widget.reading.finishDate ?? DateTime.now(),
        firstDate: DateTime(1970),
        lastDate: DateTime.now(),
        helpText: LocaleKeys.select_finish_date.tr(),
      );

      if (mounted && finishDate != null) {
        context.read<EditBookCubit>().setReadingFinishDate(
              finishDate,
              widget.index,
            );
      }
    }
  }

  void _clearStartDate() {
    context.read<EditBookCubit>().setReadingStartDate(null, widget.index);
  }

  void _clearFinishDate() {
    context.read<EditBookCubit>().setReadingFinishDate(null, widget.index);
  }

  void _changeReadingTime(
    String daysString,
    String hoursString,
    String minutesString,
  ) {
    int days = int.tryParse(daysString) ?? 0;
    int hours = int.tryParse(hoursString) ?? 0;
    int mins = int.tryParse(minutesString) ?? 0;

    if (days != 0 || hours != 0 || mins != 0) {
      context.read<EditBookCubit>().setCustomReadingTime(
            ReadingTime.toMilliSeconds(days, hours, mins),
            widget.index,
          );
    }

    Navigator.pop(context, 'OK');
  }

  void _resetTime() {
    context.read<EditBookCubit>().setCustomReadingTime(null, widget.index);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _growController.duration = context.motion(_moveDuration);
    if (widget.growIn && _growController.value == 0) _growController.forward();
  }

  @override
  void didUpdateWidget(ReadingRow oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.showErrorRequest != 0 &&
        widget.showErrorRequest != oldWidget.showErrorRequest &&
        isFinishBeforeStart(widget.reading)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showError());
    }
  }

  @override
  void dispose() {
    _growController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isTimeline = widget.count > 1;

    return FadeTransition(
      opacity: _grow,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizeTransition(
            sizeFactor: _grow,
            alignment: Alignment.topCenter,
            child: AnimatedPadding(
              padding: EdgeInsets.fromLTRB(isTimeline ? 38 : 10, _gap, 10, 0),
              duration: context.motion(_moveDuration),
              curve: AppMotion.standard,
              child: _buildBox(),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: isTimeline ? 1 : 0,
                duration: context.motion(_moveDuration),
                curve: AppMotion.standard,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: _buildTimeline(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildTimeline() {
    final colorScheme = Theme.of(context).colorScheme;
    final isNewest = widget.index == 0;
    final isOldest = widget.index == widget.count - 1;

    final dotColor = isNewest
        ? colorScheme.primary
        : isOldest
            ? colorScheme.outlineVariant
            : colorScheme.primary.withAlpha(140);

    return [
      if (!isOldest)
        PositionedDirectional(
          start: 18,
          top: _dotCenter,
          bottom: -_dotCenter,
          width: 2,
          child: ColoredBox(color: colorScheme.outlineVariant),
        ),
      PositionedDirectional(
        start: 13,
        top: _dotCenter - 6,
        width: 12,
        height: 12,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ];
  }

  Widget _buildBox() {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color:
          _isDimmed ? colorScheme.surface.withAlpha(140) : colorScheme.surface,
      borderRadius: BorderRadius.circular(cornerRadius),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _buildHeader(),
          AnimatedSize(
            duration: context.motion(_moveDuration),
            curve: AppMotion.standard,
            alignment: Alignment.topCenter,
            child: _isOpen
                ? _buildDetails()
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final colorScheme = Theme.of(context).colorScheme;
    final readingTime = getReadingTime(widget.reading);
    final hasDates =
        widget.reading.startDate != null || widget.reading.finishDate != null;

    return InkWell(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(cornerRadius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _headerHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          if (widget.count > 1)
                            TextSpan(
                              text: '${_getName()} · ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          TextSpan(text: _getDates()),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: hasDates && !_isDimmed
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (readingTime != null)
                      Text(
                        readingTime.toString(),
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0,
                duration: context.motion(_moveDuration),
                curve: AppMotion.standard,
                child: Icon(
                  Icons.expand_more,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetails() {
    final hasError = isFinishBeforeStart(widget.reading);

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: SetDateButton(
                  defaultHeight: 52,
                  date: widget.reading.startDate,
                  text: LocaleKeys.start_date.tr(),
                  onPressed: _showStartDatePicker,
                  onClearPressed: _clearStartDate,
                  showClearButton: widget.reading.startDate != null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SetDateButton(
                  defaultHeight: 52,
                  date: widget.reading.finishDate,
                  text: LocaleKeys.finish_date.tr(),
                  onPressed: _showFinishDatePicker,
                  onClearPressed: _clearFinishDate,
                  showClearButton: widget.reading.finishDate != null,
                  hasError: hasError,
                ),
              ),
            ],
          ),
          if (hasError) _buildError(),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: BookReadingTimeField(
                  defaultHeight: 44,
                  changeReadingTime: _changeReadingTime,
                  resetTime: _resetTime,
                  readingTime: widget.reading.customReadingTime,
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: _delete,
                icon: Icon(
                  Icons.delete_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          LocaleKeys.finish_date_before_start.tr(),
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    );
  }
}
