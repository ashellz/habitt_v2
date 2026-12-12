import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_sync/recovery_code.dart';
import 'package:habitt/util/show_dialog_sheet.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_dialog.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/dialogs/pin_dialog.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:provider/provider.dart';

/// Shows a new Recovery Code and runs [onSaved] once the user confirmed they
/// saved it. Pops with true when that worked; leaving earlier changes nothing.
class SaveRecoveryCodeSheet extends StatefulWidget {
  const SaveRecoveryCodeSheet({
    super.key,
    required this.code,
    required this.onSaved,
    this.note,
  });

  final RecoveryCode code;
  final Future<void> Function() onSaved;
  final String? note;

  @override
  State<SaveRecoveryCodeSheet> createState() => _SaveRecoveryCodeSheetState();
}

class _SaveRecoveryCodeSheetState extends State<SaveRecoveryCodeSheet> {
  bool _saved = false;
  bool _busy = false;
  String? _error;

  Future<void> _continue() async {
    final loc = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSaved();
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

    return HabittSyncFrame(
      title: loc.habittSyncRecoveryCode,
      desc: [
        loc.habittSyncRecoveryCodeDesc,
        if (widget.note != null) widget.note,
      ].join('\n\n'),
      children: [
        RecoveryCodeCard(code: widget.code),
        GestureDetector(
          onTap: _busy ? null : () => setState(() => _saved = !_saved),
          child: Container(
            color: Colors.transparent,
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                IgnorePointer(
                  child: Checkbox(
                    value: _saved,
                    onChanged: (_) {},
                    activeColor: cp.main,
                    side: BorderSide(color: cp.greyText, width: 1.5),
                  ),
                ),
                Expanded(
                  child: Text(
                    loc.habittSyncSavedIt,
                    style: TextStyle(color: cp.text, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
        HabittSyncError(_error),
        NewDefaultButton.primary(
          label: loc.habittSyncContinue,
          enabled: _saved && !_busy,
          isLoading: _busy,
          onPressed: _continue,
        ),
      ],
    );
  }
}

/// The Recovery Code of a linked device, or a way to make a new one when it
/// was changed elsewhere.
class ViewRecoveryCodeSheet extends StatefulWidget {
  const ViewRecoveryCodeSheet({super.key});

  @override
  State<ViewRecoveryCodeSheet> createState() => _ViewRecoveryCodeSheetState();
}

class _ViewRecoveryCodeSheetState extends State<ViewRecoveryCodeSheet> {
  late Future<RecoveryCode?> _code =
      context.read<HabittSyncProvider>().currentRecoveryCode();

  Future<void> _makeNew() async {
    final sync = context.read<HabittSyncProvider>();
    final loc = AppLocalizations.of(context)!;
    String? pin;
    if (sync.hasPin) {
      await showDialogSheet<bool>(
        context: context,
        builder:
            (_) => PinDialog(
              title: loc.habittSyncNewCode,
              desc: loc.habittSyncPinUnlockDesc,
              buttonLabel: loc.habittSyncContinue,
              onConfirm: (entered) async {
                if (!await sync.checkPin(entered)) return false;
                pin = entered;
                return true;
              },
            ),
      );
      if (pin == null || !mounted) return;
    }
    final code = RecoveryCode.generate();
    final replaced = await showHabittSyncSheet<bool>(
      context,
      SaveRecoveryCodeSheet(
        code: code,
        note: loc.habittSyncNewCodeDesc,
        onSaved: () => sync.replaceRecoveryCode(code, pin: pin),
      ),
    );
    if (replaced == true && mounted) {
      setState(() => _code = Future.value(code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return FutureBuilder(
      future: _code,
      builder: (context, snapshot) {
        final loaded = snapshot.connectionState == ConnectionState.done;
        final code = snapshot.data;
        return HabittSyncFrame(
          title: loc.habittSyncRecoveryCode,
          desc: loc.habittSyncRecoveryCodeDesc,
          children: [
            if (!loaded)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: cp.main)),
              )
            else if (snapshot.hasError)
              HabittSyncError(loc.habittSyncErrorNetwork)
            else ...[
              if (code != null)
                RecoveryCodeCard(code: code)
              else
                HabittSyncError(loc.habittSyncCodeReplaced),
              const SizedBox(height: 16),
              NewDefaultButton.secondary(
                label: loc.habittSyncNewCode,
                onPressed: _makeNew,
              ),
            ],
          ],
        );
      },
    );
  }
}

class RecoveryCodeCard extends StatefulWidget {
  const RecoveryCodeCard({super.key, required this.code});

  final RecoveryCode code;

  @override
  State<RecoveryCodeCard> createState() => _RecoveryCodeCardState();
}

class _RecoveryCodeCardState extends State<RecoveryCodeCard> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code.formatted));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final loc = AppLocalizations.of(context)!;

    return HabittSyncCard(
      rows: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final group in widget.code.formatted.split('-'))
                Text(
                  group,
                  style: TextStyle(
                    color: cp.text,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 2,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
        ),
        HabittSyncLink(
          label: _copied ? loc.habittSyncCopied : loc.habittSyncCopy,
          onTap: _copy,
        ),
      ],
    );
  }
}

/// Asks for the Recovery Code and unlocks this device with it.
class EnterRecoveryCodeDialog extends StatefulWidget {
  const EnterRecoveryCodeDialog({super.key});

  @override
  State<EnterRecoveryCodeDialog> createState() =>
      _EnterRecoveryCodeDialogState();
}

class _EnterRecoveryCodeDialogState extends State<EnterRecoveryCodeDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final loc = AppLocalizations.of(context)!;
    final sync = context.read<HabittSyncProvider>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sync.useRecoveryCode(_controller.text);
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
      title: loc.habittSyncUseRecoveryCode,
      primaryButtonLabel: loc.unlockAction,
      primaryButtonEnabled: !_busy,
      onPrimaryButtonPressed: _submit,
      child: NewDefaultTextField(
        controller: _controller,
        autofocus: true,
        hint: 'XXXX-XXXX-XXXX-XXXX-XXXX-XXXX-XXXX',
        maxLines: 2,
        minLines: 1,
        errorText: _error,
        color: cp.isDark ? cp.bg : cp.field,
        showBorder: true,
        onSubmitted: (_) => _submit(),
      ),
    );
  }
}
