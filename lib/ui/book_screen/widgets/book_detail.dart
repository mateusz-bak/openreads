import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_theme.dart';

class BookDetail extends StatelessWidget {
  const BookDetail({
    super.key,
    required this.title,
    required this.text,
    this.onTap,
  });

  final String title;
  final String text;
  final Function()? onTap;

  static const _titleStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.bold,
  );
  static const _textStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.normal,
  );
  static const _gap = 10.0;

  bool _fitsInOneLine(BuildContext context, double maxWidth) {
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final defaultStyle = DefaultTextStyle.of(context).style;

    double measure(String value, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: defaultStyle.merge(style)),
        textDirection: textDirection,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return measure(title, _titleStyle) + _gap + measure(text, _textStyle) <=
        maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: LayoutBuilder(builder: (context, constraints) {
        final titleText = Text(title, style: _titleStyle);

        if (!_fitsInOneLine(context, constraints.maxWidth)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleText,
              _buildValue(context),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            titleText,
            const SizedBox(width: _gap),
            Expanded(child: _buildValue(context)),
          ],
        );
      }),
    );
  }

  Widget _buildValue(BuildContext context) {
    return onTap != null
        ? Align(
            alignment: AlignmentDirectional.centerEnd,
            child: InkWell(
              borderRadius: BorderRadius.circular(cornerRadius),
              onTap: onTap,
              child: _buildText(
                Theme.of(context).colorScheme.primary,
              ),
            ),
          )
        : _buildText(null);
  }

  Text _buildText(Color? color) {
    return Text(
      text,
      textAlign: TextAlign.end,
      style: _textStyle.copyWith(color: color),
    );
  }
}
