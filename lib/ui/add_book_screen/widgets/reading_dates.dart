import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/edit_book_cubit.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/ui/add_book_screen/widgets/cupertino_date_picker_bottom_sheet.dart';
import 'package:openreads/ui/add_book_screen/widgets/set_date_button.dart';

class ReadingDates extends StatefulWidget {
  const ReadingDates({
    super.key,
    required this.reading,
    required this.index,
    this.showFinishDate = true,
  });

  final Reading? reading;
  final int index;
  final bool showFinishDate;

  @override
  State<ReadingDates> createState() => _ReadingDatesState();
}

class _ReadingDatesState extends State<ReadingDates> {
  void _setStartDate(DateTime? date) {
    final cubit = context.read<EditBookCubit>();

    if (cubit.state.readings.isEmpty) {
      if (date != null) cubit.addNewReading(Reading(startDate: date));
      return;
    }

    cubit.setReadingStartDate(date, widget.index);
  }

  void _setFinishDate(DateTime? date) {
    final cubit = context.read<EditBookCubit>();

    if (cubit.state.readings.isEmpty) {
      if (date != null) cubit.addNewReading(Reading(finishDate: date));
      return;
    }

    cubit.setReadingFinishDate(date, widget.index);
  }

  void _showStartDatePicker() async {
    FocusManager.instance.primaryFocus?.unfocus();

    if (Platform.isIOS) {
      showCupertinoModalPopup(
          context: context,
          builder: (_) {
            return CupertinoDatePickerBottomSheet(
              text: LocaleKeys.select_start_date.tr(),
              initialDate: widget.reading?.startDate ?? DateTime.now(),
              onDateTimeChanged: _setStartDate,
            );
          });
    } else {
      final startDate = await showDatePicker(
        context: context,
        initialDate: widget.reading?.startDate ?? DateTime.now(),
        firstDate: DateTime(1970),
        lastDate: DateTime.now(),
        helpText: LocaleKeys.select_start_date.tr(),
      );

      if (mounted && startDate != null) _setStartDate(startDate);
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
              initialDate: widget.reading?.finishDate ?? DateTime.now(),
              onDateTimeChanged: _setFinishDate,
            );
          });
    } else {
      final finishDate = await showDatePicker(
        context: context,
        initialDate: widget.reading?.finishDate ?? DateTime.now(),
        firstDate: DateTime(1970),
        lastDate: DateTime.now(),
        helpText: LocaleKeys.select_finish_date.tr(),
      );

      if (mounted && finishDate != null) _setFinishDate(finishDate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reading = widget.reading;
    final hasError = reading != null && isFinishBeforeStart(reading);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SetDateButton(
                defaultHeight: 52,
                date: reading?.startDate,
                text: LocaleKeys.start_date.tr(),
                onPressed: _showStartDatePicker,
                onClearPressed: () => _setStartDate(null),
                showClearButton: reading?.startDate != null,
              ),
            ),
            if (widget.showFinishDate) ...[
              const SizedBox(width: 8),
              Expanded(
                child: SetDateButton(
                  defaultHeight: 52,
                  date: reading?.finishDate,
                  text: LocaleKeys.finish_date.tr(),
                  onPressed: _showFinishDatePicker,
                  onClearPressed: () => _setFinishDate(null),
                  showClearButton: reading?.finishDate != null,
                  hasError: hasError,
                ),
              ),
            ],
          ],
        ),
        if (hasError) _buildError(),
      ],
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
