import 'package:flutter/material.dart';

import 'package:openreads/core/themes/app_motion.dart';

class FormGroup extends StatefulWidget {
  const FormGroup({
    super.key,
    required this.title,
    required this.children,
    this.summary,
    this.initiallyOpen = false,
    this.openRequest = 0,
  });

  final String title;
  final List<Widget> children;
  final String? summary;
  final bool initiallyOpen;

  final int openRequest;

  @override
  State<FormGroup> createState() => _FormGroupState();
}

class _FormGroupState extends State<FormGroup> {
  late bool _isOpen = widget.initiallyOpen;

  void _toggle() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isOpen = !_isOpen);

    if (_isOpen) _scrollIntoView();
  }

  Future<void> _waitForKeyboardToClose() async {
    // about a second at most, in case the keyboard stays
    for (var frame = 0; frame < 60; frame++) {
      if (!mounted || View.of(context).viewInsets.bottom == 0) return;
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  void _scrollIntoView() async {
    final duration = context.motion(AppMotion.medium);
    await Future.delayed(duration);

    // scrolled on the full screen, the closing keyboard moves the form too
    await _waitForKeyboardToClose();
    if (!mounted || !_isOpen) return;

    await Scrollable.ensureVisible(
      context,
      duration: duration,
      curve: AppMotion.standard,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
    if (!mounted) return;

    await Scrollable.ensureVisible(
      context,
      duration: duration,
      curve: AppMotion.standard,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  void didUpdateWidget(FormGroup oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.openRequest != oldWidget.openRequest) _isOpen = true;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Material(
        color: colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: _buildContent(colorScheme),
      ),
    );
  }

  Widget _buildContent(ColorScheme colorScheme) {
    return Column(
      children: [
        _buildHeader(colorScheme),
        AnimatedSize(
          duration: context.motion(AppMotion.medium),
          curve: AppMotion.standard,
          alignment: Alignment.topCenter,
          child: _isOpen
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  child: Column(children: widget.children),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    return InkWell(
      onTap: _toggle,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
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
                    if (widget.summary != null) _buildSummary(colorScheme),
                  ],
                ),
              ),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0,
                duration: context.motion(AppMotion.medium),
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

  Widget _buildSummary(ColorScheme colorScheme) {
    return AnimatedOpacity(
      opacity: _isOpen ? 0 : 1,
      duration: context.motion(AppMotion.short),
      curve: AppMotion.standard,
      child: Text(
        widget.summary!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
