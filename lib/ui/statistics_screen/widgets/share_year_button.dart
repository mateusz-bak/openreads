import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/themes/app_motion.dart';
import 'package:openreads/generated/locale_keys.g.dart';

class ShareYearButton extends StatefulWidget {
  const ShareYearButton({
    super.key,
    required this.onPressed,
  });

  final Function() onPressed;

  @override
  State<ShareYearButton> createState() => _ShareYearButtonState();
}

class _ShareYearButtonState extends State<ShareYearButton>
    with SingleTickerProviderStateMixin {
  // the hint plays once per app session
  static bool _hintShown = false;

  late final AnimationController _hintController = AnimationController(
    vsync: this,
    duration: AppMotion.long,
  );

  // small wiggle, values in turns
  late final Animation<double> _wiggle = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: -0.04), weight: 1),
    TweenSequenceItem(tween: Tween(begin: -0.04, end: 0.04), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 0.04, end: -0.03), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -0.03, end: 0), weight: 1),
  ]).animate(
    CurvedAnimation(parent: _hintController, curve: AppMotion.standard),
  );

  Future<void> _playHint() async {
    _hintShown = true;

    // wait until the screen has settled, so the wiggle is noticed
    await Future.delayed(AppMotion.long);
    if (!mounted) return;

    _hintController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_hintShown && !context.reduceMotion) {
      _playHint();
    }
  }

  @override
  void dispose() {
    _hintController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _wiggle,
      child: IconButton.filled(
        onPressed: widget.onPressed,
        visualDensity: VisualDensity.compact,
        // primary is too close to primaryContainer in dark mode
        style: IconButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          foregroundColor: Theme.of(context).colorScheme.primaryContainer,
        ),
        tooltip: LocaleKeys.share_year_in_books.tr(),
        icon: const Icon(
          Icons.share_rounded,
          size: 18,
        ),
      ),
    );
  }
}
