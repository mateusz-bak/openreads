import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';

class BookTextField extends StatefulWidget {
  const BookTextField({
    super.key,
    required this.controller,
    this.hint,
    this.icon,
    required this.keyboardType,
    required this.maxLength,
    this.inputFormatters,
    this.autofocus = false,
    this.maxLines = 1,
    this.hideCounter = true,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.onSubmitted,
    this.suggestions,
    this.minHeight,
    this.focusNode,
    this.errorText,
  });

  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;
  final int maxLines;
  final bool hideCounter;
  final int maxLength;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Function(String)? onSubmitted;
  final EdgeInsets padding;
  final List<String>? suggestions;
  final double? minHeight;
  final FocusNode? focusNode;
  final String? errorText;

  @override
  State<BookTextField> createState() => _BookTextFieldState();
}

class _BookTextFieldState extends State<BookTextField> {
  bool showClearButton = false;
  final _ownFocusNode = FocusNode();

  FocusNode get _focusNode => widget.focusNode ?? _ownFocusNode;

  @override
  void initState() {
    super.initState();

    if (widget.controller.text.isNotEmpty) {
      showClearButton = true;
    }

    widget.controller.addListener(() {
      setState(() {
        if (widget.controller.text.isNotEmpty) {
          showClearButton = true;
        } else {
          showClearButton = false;
        }
      });
    });
  }

  @override
  void dispose() {
    _ownFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(minHeight: widget.minHeight ?? 0),
            alignment: widget.minHeight != null ? Alignment.center : null,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
            decoration: BoxDecoration(
              color: widget.errorText != null
                  ? colorScheme.error.withAlpha(20)
                  : colorScheme.surfaceVariant.withOpacity(0.5),
              borderRadius: BorderRadius.circular(cornerRadius),
            ),
            child: Scrollbar(
              child:
                  widget.suggestions != null && widget.suggestions!.isNotEmpty
                      ? _buildTypeAheadField()
                      : _buildTextField(context, focusNode: _focusNode),
            ),
          ),
          if (widget.errorText != null) _buildError(colorScheme),
        ],
      ),
    );
  }

  Widget _buildError(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Text(
        widget.errorText!,
        style: TextStyle(fontSize: 12, color: colorScheme.error),
      ),
    );
  }

  TypeAheadField<String> _buildTypeAheadField() {
    return TypeAheadField(
        controller: widget.controller,
        focusNode: _focusNode,
        hideOnLoading: true,
        hideOnEmpty: true,
        itemBuilder: (context, suggestion) {
          return Container(
            color: Theme.of(context).colorScheme.surfaceVariant,
            child: ListTile(
              title: Text(suggestion),
            ),
          );
        },
        decorationBuilder: (context, child) {
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(cornerRadius),
              // border: Border.all(color: dividerColor),
            ),
            child: child,
          );
        },
        suggestionsCallback: (pattern) {
          return widget.suggestions!.where((String option) {
            return normalizeForSearch(option)
                .contains(normalizeForSearch(pattern));
          }).toList();
        },
        onSelected: (suggestion) {
          widget.controller.text = suggestion;
        },
        builder: (_, __, focusNode) {
          return _buildTextField(context, focusNode: focusNode);
        });
  }

  TextField _buildTextField(
    BuildContext context, {
    FocusNode? focusNode,
  }) {
    return TextField(
      autofocus: widget.autofocus,
      keyboardType: widget.keyboardType,
      inputFormatters: widget.inputFormatters,
      textCapitalization: widget.textCapitalization,
      controller: widget.controller,
      focusNode: focusNode,
      minLines: 1,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      textInputAction: widget.textInputAction,
      style: const TextStyle(fontSize: 14),
      onSubmitted: widget.onSubmitted ?? (_) {},
      decoration: InputDecoration(
        labelText: widget.hint,
        labelStyle: TextStyle(
          fontSize: 14,
          color: widget.errorText != null
              ? Theme.of(context).colorScheme.error
              : null,
        ),
        icon: (widget.icon != null)
            ? Icon(
                widget.icon,
                color: Theme.of(context).colorScheme.primary,
              )
            : null,
        border: InputBorder.none,
        // without a label the text is centered, the same height as the clear button
        isDense: widget.hint == null ? true : null,
        contentPadding: widget.hint == null
            ? const EdgeInsets.symmetric(vertical: 13.5)
            : null,
        counterText: widget.hideCounter ? "" : null,
        suffixIcon: showClearButton
            ? IconButton(
                onPressed: () {
                  widget.controller.clear();
                  setState(() {
                    showClearButton = false;
                  });
                  // the keyboard can be closed while the field keeps the focus
                  if (focusNode?.hasFocus ?? false) {
                    SystemChannels.textInput.invokeMethod('TextInput.show');
                  } else {
                    focusNode?.requestFocus();
                  }
                },
                icon: const Icon(Icons.clear),
              )
            : null,
      ),
    );
  }
}
