import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_auth.dart';
import 'package:openreads/core/helpers/bookwyrm/bookwyrm_sync.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/bookwyrm_sync_cubit.dart';

class SettingsBookwyrmScreen extends StatefulWidget {
  const SettingsBookwyrmScreen({super.key});

  @override
  State<SettingsBookwyrmScreen> createState() => _SettingsBookwyrmScreenState();
}

class _SettingsBookwyrmScreenState extends State<SettingsBookwyrmScreen> {
  final _instanceController = TextEditingController();
  String? _instanceError;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<BookwyrmSyncCubit>();
    cubit.load().then((_) {
      if (mounted) _instanceController.text = cubit.state.instance;
    });
  }

  @override
  void dispose() {
    _instanceController.dispose();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String text) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(LocaleKeys.cancel.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(LocaleKeys.ok.tr()),
          ),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> _signIn() async {
    if (normalizeInstanceUrl(_instanceController.text) == null) {
      setState(
          () => _instanceError = LocaleKeys.bookwyrm_invalid_instance.tr());
      return;
    }
    setState(() => _instanceError = null);
    final error = await context
        .read<BookwyrmSyncCubit>()
        .signIn(_instanceController.text);
    if (!mounted || error == null || error == 'canceled') return;
    _snack('${LocaleKeys.bookwyrm_sync_failed.tr()}: $error');
  }

  Future<void> _signOut() async {
    if (!await _confirm(LocaleKeys.bookwyrm_sign_out_question.tr())) return;
    if (!mounted) return;
    await context.read<BookwyrmSyncCubit>().signOut();
  }

  Future<void> _sync() async {
    final cubit = context.read<BookwyrmSyncCubit>();
    if (cubit.state.lastSync == null &&
        !await _confirm(LocaleKeys.bookwyrm_first_sync_question.tr())) {
      return;
    }
    final result = await cubit.sync();
    if (!mounted) return;
    if (result != null) {
      _snack('${LocaleKeys.bookwyrm_sync_done.tr()}. ${_summary(result)}');
    } else if (cubit.state.error == 'session_expired') {
      _snack(LocaleKeys.bookwyrm_session_expired.tr());
    } else if (cubit.state.error != null) {
      _snack('${LocaleKeys.bookwyrm_sync_failed.tr()}: ${cubit.state.error}');
    }
  }

  String _summary(SyncResult r) => LocaleKeys.bookwyrm_sync_summary.tr(args: [
        '${r.pulled}',
        '${r.pushed}',
        '${r.created}',
        '${r.linked}',
        '${r.unmatched}',
        '${r.failed}',
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          LocaleKeys.bookwyrm_sync.tr(),
          style: const TextStyle(fontSize: 18),
        ),
      ),
      body: BlocBuilder<BookwyrmSyncCubit, BookwyrmSyncState>(
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(LocaleKeys.bookwyrm_sync_description.tr()),
              const SizedBox(height: 8),
              Text(
                LocaleKeys.bookwyrm_what_syncs.tr(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              if (!BookwyrmSyncCubit.platformSupported)
                Text(LocaleKeys.bookwyrm_not_supported.tr())
              else if (!state.signedIn)
                ..._buildSignedOut(state)
              else
                ..._buildSignedIn(state),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildSignedOut(BookwyrmSyncState state) {
    final busy = state.status == BookwyrmSyncStatus.signingIn;
    return [
      TextField(
        controller: _instanceController,
        enabled: !busy,
        keyboardType: TextInputType.url,
        autocorrect: false,
        decoration: InputDecoration(
          labelText: LocaleKeys.bookwyrm_instance.tr(),
          hintText: LocaleKeys.bookwyrm_instance_hint.tr(),
          helperText: LocaleKeys.bookwyrm_instance_note.tr(),
          helperMaxLines: 3,
          errorText: _instanceError,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: busy ? null : _signIn,
        icon: busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.login),
        label: Text(LocaleKeys.bookwyrm_sign_in.tr()),
      ),
    ];
  }

  List<Widget> _buildSignedIn(BookwyrmSyncState state) {
    final syncing = state.status == BookwyrmSyncStatus.syncing;
    final account = state.account!;
    final lastSync = state.lastSync != null
        ? DateFormat.yMd(context.locale.toString())
            .add_Hm()
            .format(state.lastSync!.toLocal())
        : LocaleKeys.bookwyrm_never_synced.tr();

    return [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.account_circle_outlined, size: 40),
        title: Text(account.displayName?.isNotEmpty == true
            ? account.displayName!
            : account.username),
        subtitle: Text('@${account.handle}\n${state.instance}'),
        isThreeLine: true,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(LocaleKeys.bookwyrm_last_sync.tr()),
        subtitle: Text(lastSync),
      ),
      if (state.lastResult != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            _summary(state.lastResult!),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      if (syncing && state.progressTotal > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: LinearProgressIndicator(
            value: state.progressDone / state.progressTotal,
          ),
        ),
      FilledButton.icon(
        onPressed: syncing ? null : _sync,
        icon: const Icon(Icons.sync),
        label: Text(syncing
            ? LocaleKeys.bookwyrm_syncing.tr()
            : LocaleKeys.bookwyrm_sync_now.tr()),
      ),
      const SizedBox(height: 16),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(LocaleKeys.bookwyrm_sync_on_start.tr()),
        subtitle: Text(LocaleKeys.bookwyrm_sync_on_start_description.tr()),
        value: state.syncOnStart,
        onChanged: syncing
            ? null
            : (v) => context.read<BookwyrmSyncCubit>().setSyncOnStart(v),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(LocaleKeys.bookwyrm_sync_reviews.tr()),
        subtitle: Text(LocaleKeys.bookwyrm_sync_reviews_description.tr()),
        value: state.syncReviews,
        onChanged: syncing
            ? null
            : (v) => context.read<BookwyrmSyncCubit>().setSyncReviews(v),
      ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: syncing ? null : _signOut,
        icon: const Icon(Icons.logout),
        label: Text(LocaleKeys.bookwyrm_sign_out.tr()),
      ),
    ];
  }
}
