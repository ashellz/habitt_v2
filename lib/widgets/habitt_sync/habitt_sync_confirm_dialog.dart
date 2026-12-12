import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:provider/provider.dart';

/// Asks before [onConfirm], runs it and shows its error if it throws. Pops
/// with true when it worked. With [askPassword] it also takes a password.
class HabittSyncConfirmDialog extends StatefulWidget {
  const HabittSyncConfirmDialog({
    super.key,
    required this.title,
    required this.desc,
    required this.confirmLabel,
    required this.onConfirm,
    this.destructive = false,
    this.askPassword = false,
  });

  final String title;
  final String desc;
  final String confirmLabel;
  final bool destructive;
  final bool askPassword;
  final Future<void> Function(String password) onConfirm;

  @override
  State<HabittSyncConfirmDialog> createState() =>
      _HabittSyncConfirmDialogState();
}

class _HabittSyncConfirmDialogState extends State<HabittSyncConfirmDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final loc = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onConfirm(_password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = habittSyncErrorText(loc, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return NewDefaultDialog(
      title: widget.title,
      desc: widget.desc,
      primaryButtonLabel: widget.confirmLabel,
      primaryButtonColor: widget.destructive ? cp.fail : null,
      primaryButtonEnabled: !_busy,
      onPrimaryButtonPressed: _confirm,
      child:
          widget.askPassword
              ? NewDefaultTextField(
                controller: _password,
                hint: loc.habittSyncPassword,
                obscureText: true,
                autofocus: true,
                showBorder: true,
                errorText: _error,
                color: cp.isDark ? cp.bg : cp.field,
                onSubmitted: (_) => _confirm(),
              )
              : _busy
              ? Center(child: CircularProgressIndicator(color: cp.main))
              : _error == null
              ? null
              : HabittSyncError(_error),
    );
  }
}
