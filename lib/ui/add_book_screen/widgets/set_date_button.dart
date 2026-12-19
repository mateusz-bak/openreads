import 'package:flutter/material.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';

class SetDateButton extends StatefulWidget {
  const SetDateButton({
    super.key,
    required this.defaultHeight,
    required this.text,
    required this.date,
    required this.onPressed,
    required this.onClearPressed,
    required this.showClearButton,
    this.hasError = false,
  });

  final double defaultHeight;
  final String text;
  final DateTime? date;
  final Function() onPressed;
  final Function() onClearPressed;
  final bool showClearButton;
  final bool hasError;

  @override
  State<SetDateButton> createState() => _SetDateButtonState();
}

class _SetDateButtonState extends State<SetDateButton> {
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final date = widget.date;

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: widget.defaultHeight),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: widget.onPressed,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cornerRadius),
            color: widget.hasError
                ? colorScheme.error.withAlpha(20)
                : colorScheme.surfaceContainer,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: date != null ? 12 : 14,
                          color: widget.hasError
                              ? colorScheme.error
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (date != null)
                        Text(
                          formatDateOrToday(date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14),
                        ),
                    ],
                  ),
                ),
                if (widget.showClearButton)
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onClearPressed,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
