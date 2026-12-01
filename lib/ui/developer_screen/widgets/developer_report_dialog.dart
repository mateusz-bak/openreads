import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:openreads/core/constants/developer_strings.dart';
import 'package:openreads/core/helpers/backup/backup.dart';
import 'package:openreads/core/helpers/cross_platform/alert_dialog.dart';
import 'package:openreads/core/themes/app_theme.dart';

class DeveloperReportDialog extends StatelessWidget {
  const DeveloperReportDialog({
    super.key,
    required this.title,
    required this.report,
  });

  final String title;
  final String report;

  void _copyReport(BuildContext context) {
    Clipboard.setData(ClipboardData(text: report));
    BackupGeneral.showInfoSnackbar(DeveloperStrings.copied);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return buildPlatformSpecificAlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: SelectableText(
          report,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
      actions: Platform.isIOS
          ? [
              CupertinoDialogAction(
                onPressed: () => _copyReport(context),
                child: const Text(DeveloperStrings.copy),
              ),
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(DeveloperStrings.close),
              ),
            ]
          : [
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(cornerRadius),
                  ),
                ),
                onPressed: () => _copyReport(context),
                child: const Text(DeveloperStrings.copy),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(cornerRadius),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(DeveloperStrings.close),
              ),
            ],
    );
  }
}
