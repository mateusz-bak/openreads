import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/ui/statistics_screen/widgets/widgets.dart';
import 'package:collection/collection.dart';

class ReadStatsByMonth extends StatefulWidget {
  const ReadStatsByMonth({
    super.key,
    required this.listPaperbackBooks,
    required this.listHardcoverBooks,
    required this.listEbooks,
    required this.listAudiobooks,
    required this.title,
    required this.theme,
    this.onMonthTap,
  });

  final List<int> listPaperbackBooks;
  final List<int> listHardcoverBooks;
  final List<int> listEbooks;
  final List<int> listAudiobooks;
  final String title;
  final ThemeData theme;
  final Function(int month)? onMonthTap;

  @override
  State<ReadStatsByMonth> createState() => _ReadStatsByMonthState();
}

class _ReadStatsByMonthState extends State<ReadStatsByMonth> {
  int? _touchedMonth;

  final List<String> listOfMonthsShort = [
    LocaleKeys.january_short.tr(),
    LocaleKeys.february_short.tr(),
    LocaleKeys.march_short.tr(),
    LocaleKeys.april_short.tr(),
    LocaleKeys.may_short.tr(),
    LocaleKeys.june_short.tr(),
    LocaleKeys.july_short.tr(),
    LocaleKeys.august_short.tr(),
    LocaleKeys.september_short.tr(),
    LocaleKeys.october_short.tr(),
    LocaleKeys.november_short.tr(),
    LocaleKeys.december_short.tr(),
  ];

  int _getMonthTotal(int month) {
    return widget.listPaperbackBooks[month] +
        widget.listHardcoverBooks[month] +
        widget.listEbooks[month] +
        widget.listAudiobooks[month];
  }

  void _onTouch(FlTouchEvent event, BarTouchResponse? response) {
    final month = response?.spot?.touchedBarGroupIndex;
    final hasBooks = month != null && _getMonthTotal(month) > 0;

    if (event is FlTapUpEvent && hasBooks) widget.onMonthTap!(month);

    final touchedMonth =
        event.isInterestedForInteractions && hasBooks ? month : null;
    if (touchedMonth != _touchedMonth) {
      setState(() => _touchedMonth = touchedMonth);
    }
  }

  FlTitlesData get titlesData => FlTitlesData(
        show: true,
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 32,
            getTitlesWidget: getTitles,
            interval: 2,
          ),
        ),
        leftTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
      );

  Widget getTitles(double value, TitleMeta meta) {
    String text;

    switch (value.toInt()) {
      case 0:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 1:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 2:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 3:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 4:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 5:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 6:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 7:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 8:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 9:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 10:
        text = listOfMonthsShort[value.toInt()];
        break;
      case 11:
        text = listOfMonthsShort[value.toInt()];
        break;
      default:
        text = '';
        break;
    }

    return (value % meta.appliedInterval == 0)
        ? Builder(builder: (context) {
            return SideTitleWidget(
              meta: meta,
              space: 8,
              child: Text(
                text,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            );
          })
        : const SizedBox();
  }

  FlBorderData get borderData => FlBorderData(
        show: false,
      );

  List<BarChartGroupData> barGroups(BuildContext context) {
    final List<BarChartGroupData> barList = List.empty(growable: true);

    for (var i = 0; i < 12; i++) {
      barList.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: (widget.listPaperbackBooks[i] +
                      widget.listHardcoverBooks[i] +
                      widget.listEbooks[i] +
                      widget.listAudiobooks[i])
                  .toDouble(),
              width: 15,
              backDrawRodData: BackgroundBarChartRodData(
                  show: true,
                  toY: calculateMaxY(),
                  color: i == _touchedMonth
                      ? widget.theme.colorScheme.outlineVariant
                      : widget.theme.colorScheme.surfaceContainerHigh),
              color: widget.theme.colorScheme.primary,
              borderRadius: BorderRadius.circular(5),
              rodStackItems: [
                widget.listPaperbackBooks[i] != 0
                    ? BarChartRodStackItem(
                        0,
                        (widget.listPaperbackBooks[i] +
                                widget.listHardcoverBooks[i])
                            .toDouble(),
                        widget.theme.colorScheme.primaryContainer,
                      )
                    : BarChartRodStackItem(0, 0, Colors.transparent),
                widget.listEbooks[i] != 0
                    ? BarChartRodStackItem(
                        (widget.listPaperbackBooks[i] +
                                widget.listHardcoverBooks[i])
                            .toDouble(),
                        (widget.listPaperbackBooks[i] +
                                widget.listHardcoverBooks[i] +
                                widget.listEbooks[i])
                            .toDouble(),
                        widget.theme.colorScheme.secondaryContainer,
                      )
                    : BarChartRodStackItem(0, 0, Colors.transparent),
                widget.listAudiobooks[i] != 0
                    ? BarChartRodStackItem(
                        (widget.listPaperbackBooks[i] +
                                widget.listHardcoverBooks[i] +
                                widget.listEbooks[i])
                            .toDouble(),
                        (widget.listPaperbackBooks[i] +
                                widget.listHardcoverBooks[i] +
                                widget.listEbooks[i] +
                                widget.listAudiobooks[i])
                            .toDouble(),
                        widget.theme.colorScheme.tertiaryContainer,
                      )
                    : BarChartRodStackItem(0, 0, Colors.transparent),
              ],
            )
          ],
          showingTooltipIndicators: ((widget.listPaperbackBooks[i] +
                      widget.listHardcoverBooks[i] +
                      widget.listEbooks[i] +
                      widget.listAudiobooks[i]) >
                  0)
              ? [0]
              : [1],
        ),
      );
    }

    return barList;
  }

  double calculateMaxY() {
    int maxBooksInMonth = 0;

    for (var i = 0; i < 12; i++) {
      if ((widget.listPaperbackBooks[i] +
              widget.listHardcoverBooks[i] +
              widget.listEbooks[i] +
              widget.listAudiobooks[i]) >
          maxBooksInMonth) {
        maxBooksInMonth = (widget.listPaperbackBooks[i] +
            widget.listHardcoverBooks[i] +
            widget.listEbooks[i] +
            widget.listAudiobooks[i]);
      }
    }

    return maxBooksInMonth * 1.2;
  }

  @override
  Widget build(BuildContext context) {
    return Card.filled(
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            AspectRatio(
              aspectRatio: 2.2,
              child: BarChart(
                BarChartData(
                  barTouchData: BarTouchData(
                    enabled: widget.onMonthTap != null,
                    handleBuiltInTouches: false,
                    allowTouchBarBackDraw: true,
                    touchExtraThreshold: const EdgeInsets.symmetric(
                      horizontal: 7,
                    ),
                    touchCallback: _onTouch,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Colors.transparent,
                      tooltipPadding: EdgeInsets.zero,
                      tooltipMargin: 8,
                      fitInsideHorizontally: true,
                      fitInsideVertically: true,
                      getTooltipItem: (
                        BarChartGroupData group,
                        int groupIndex,
                        BarChartRodData rod,
                        int rodIndex,
                      ) {
                        return BarTooltipItem(
                          rod.toY.round().toString(),
                          const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: titlesData,
                  borderData: borderData,
                  barGroups: barGroups(context),
                  gridData: const FlGridData(show: false),
                  alignment: BarChartAlignment.spaceAround,
                  maxY: calculateMaxY(),
                ),
                swapAnimationDuration: context.motion(AppMotion.short),
                swapAnimationCurve: AppMotion.standard,
              ),
            ),
            Container(
              margin: const EdgeInsets.only(bottom: 5),
              height: 1,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 5),
                ChartLegendElement(
                  color: widget.theme.colorScheme.tertiaryContainer,
                  text: LocaleKeys.book_format_audiobook_plural.tr(),
                  number: widget.listAudiobooks.sum,
                ),
                const SizedBox(height: 5),
                ChartLegendElement(
                  color: widget.theme.colorScheme.secondaryContainer,
                  text: LocaleKeys.book_format_ebook_plural.tr(),
                  number: widget.listEbooks.sum,
                ),
                const SizedBox(height: 5),
                ChartLegendElement(
                  color: widget.theme.colorScheme.primaryContainer,
                  text: LocaleKeys.book_format_paper_plural.tr(),
                  number: widget.listPaperbackBooks.sum +
                      widget.listHardcoverBooks.sum,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
