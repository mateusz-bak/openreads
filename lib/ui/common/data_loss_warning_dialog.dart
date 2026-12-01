import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:openreads/core/constants/developer_strings.dart';
import 'package:openreads/core/helpers/cross_platform/alert_dialog.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/ui/settings_screen/settings_backup_screen.dart';

class DataLossWarningDialog extends StatefulWidget {
  const DataLossWarningDialog({
    super.key,
    required this.title,
    required this.message,
  });

  final String title;
  final String message;

  @override
  State<DataLossWarningDialog> createState() => _DataLossWarningDialogState();
}

class _DataLossWarningDialogState extends State<DataLossWarningDialog> {
  static const _countdownSeconds = 5;

  late final Timer _timer;
  int _secondsLeft = _countdownSeconds;

  void _onTimerTick(Timer timer) {
    setState(() {
      _secondsLeft--;
    });

    if (_secondsLeft <= 0) timer.cancel();
  }

  void _onBackupPressed() {
    final navigator = Navigator.of(context);

    navigator.pop(false);
    navigator.push(
      MaterialPageRoute(builder: (context) => const SettingsBackupScreen()),
    );
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), _onTimerTick);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final confirmEnabled = _secondsLeft <= 0;
    final confirmLabel = confirmEnabled
        ? DeveloperStrings.understand
        : '${DeveloperStrings.understand} ($_secondsLeft)';

    return buildPlatformSpecificAlertDialog(
      title: Text(widget.title),
      content: Text(widget.message),
      actions: Platform.isIOS
          ? [
              CupertinoDialogAction(
                onPressed: _onBackupPressed,
                child: const Text(DeveloperStrings.backup),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(DeveloperStrings.cancel),
              ),
              CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: confirmEnabled
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: Text(confirmLabel),
              ),
            ]
          : [
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(cornerRadius),
                  ),
                ),
                onPressed: _onBackupPressed,
                child: const Text(DeveloperStrings.backup),
              ),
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
                onPressed: confirmEnabled
                    ? () => Navigator.of(context).pop(true)
                    : null,
                child: Text(confirmLabel),
              ),
            ],
    );
  }
}
