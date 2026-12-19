import 'package:flutter/material.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/themes/app_theme.dart';

class AnimatedStatusButton extends StatelessWidget {
  const AnimatedStatusButton({
    super.key,
    required Duration duration,
    required this.height,
    required this.onPressed,
    required this.icon,
    required this.text,
    required this.isSelected,
    required this.currentStatus,
  }) : _duration = duration;

  final Duration _duration;

  final double height;
  final Function() onPressed;
  final IconData icon;
  final String text;
  final bool isSelected;
  final BookStatus? currentStatus;

  @override
  Widget build(BuildContext context) {
    double width = MediaQuery.of(context).size.width - 70;
    final selectedWidth = (2 / 5) * width;
    final unselectedWidth = (1 / 5) * width;
    final defaultWidth = (1 / 4) * width;

    return AnimatedContainer(
      duration: _duration,
      height: height,
      width: currentStatus == null
          ? defaultWidth
          : isSelected
              ? selectedWidth
              : unselectedWidth,
      alignment: Alignment.center,
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cornerRadius),
        ),
        onTap: onPressed,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cornerRadius),
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.surface,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    color: isSelected
                        ? Theme.of(context).colorScheme.onPrimary
                        : null,
                  ),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: isSelected
                          ? Theme.of(context).colorScheme.onPrimary
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
