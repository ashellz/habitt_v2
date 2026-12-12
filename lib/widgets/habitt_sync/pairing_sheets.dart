import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:habitt/l10n/app_localizations.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:habitt/providers/habitt_sync_provider.dart';
import 'package:habitt/services/habitt_sync/pairing.dart';
import 'package:habitt/services/habitt_sync/pairing_store.dart';
import 'package:habitt/widgets/default/new_default_button.dart';
import 'package:habitt/widgets/default/new_default_text_field.dart';
import 'package:habitt/widgets/habitt_sync/habitt_sync_frame.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// New device: shows a QR code (or a short code) for a linked device. Pops
/// with true once this device has the keys.
class LinkThisDeviceSheet extends StatefulWidget {
  const LinkThisDeviceSheet({super.key});

  @override
  State<LinkThisDeviceSheet> createState() => _LinkThisDeviceSheetState();
}

class _LinkThisDeviceSheetState extends State<LinkThisDeviceSheet> {
  late PairingReceiver _receiver;

  @override
  void initState() {
    super.initState();
    _start(PairingMode.qr);
  }

  void _start(PairingMode mode) {
    _receiver =
        context.read<HabittSyncProvider>().newReceiver(mode)
          ..addListener(_changed)
          ..start();
  }

  void _restart(PairingMode mode) {
    _receiver.dispose();
    setState(() => _start(mode));
  }

  void _changed() {
    if (!mounted) return;
    if (_receiver.step == ReceiverStep.done) {
      Navigator.pop(context, true);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _receiver.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final qr = _receiver.mode == PairingMode.qr;
    final other = qr ? PairingMode.code : PairingMode.qr;

    return HabittSyncFrame(
      title: loc.habittSyncLinkThis,
      desc: switch (_receiver.step) {
        ReceiverStep.starting || ReceiverStep.waiting =>
          qr ? loc.habittSyncShowQrDesc : loc.habittSyncShowCodeDesc,
        _ => null,
      },
      children: switch (_receiver.step) {
        ReceiverStep.starting || ReceiverStep.done => const [_Loading()],
        ReceiverStep.waiting => [
          if (qr) _QrCode(_receiver.qrData!) else _BigText(_code),
          const SizedBox(height: 16),
          HabittSyncLink(
            label: qr ? loc.habittSyncUseCode : loc.habittSyncUseQr,
            onTap: () => _restart(other),
          ),
        ],
        ReceiverStep.comparing => [
          _CompareDigits(
            digits: _receiver.digits!,
            onYes: _receiver.confirmDigits,
            onNo: _receiver.rejectDigits,
          ),
        ],
        ReceiverStep.waitingForApproval => [
          _BigText(_groupDigits(_receiver.digits!)),
          const SizedBox(height: 16),
          _Centered(loc.habittSyncConfirmOther),
          const _Loading(),
        ],
        ReceiverStep.failed => [
          HabittSyncError(habittSyncPairingText(loc, _receiver.failure!)),
          NewDefaultButton.primary(
            label: loc.habittSyncTryAgain,
            onPressed: () => _restart(_receiver.mode),
          ),
        ],
      },
    );
  }

  String get _code {
    final code = _receiver.code!;
    return '${code.substring(0, 4)}-${code.substring(4)}';
  }
}

/// Linked device: scans the new device's QR code, or takes its short code.
/// Pops with true once the keys are on their way.
class LinkAnotherDeviceSheet extends StatefulWidget {
  const LinkAnotherDeviceSheet({super.key});

  @override
  State<LinkAnotherDeviceSheet> createState() => _LinkAnotherDeviceSheetState();
}

class _LinkAnotherDeviceSheetState extends State<LinkAnotherDeviceSheet> {
  /// mobile_scanner has no Windows or Linux version.
  static final _canScan =
      kIsWeb ||
      const {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  final _codeField = TextEditingController();
  late PairingSender _sender;
  bool _scanning = _canScan;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _sender =
        context.read<HabittSyncProvider>().newSender()..addListener(_changed);
  }

  void _restart() {
    _sender.dispose();
    setState(_start);
  }

  void _changed() {
    if (!mounted) return;
    if (_sender.step == SenderStep.done) {
      Navigator.pop(context, true);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _sender.dispose();
    _codeField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return HabittSyncFrame(
      title: loc.habittSyncLinkAnother,
      desc:
          _sender.step != SenderStep.idle
              ? null
              : _scanning
              ? loc.habittSyncScanDesc
              : loc.habittSyncEnterCodeDesc,
      children: switch (_sender.step) {
        SenderStep.idle => [
          if (_scanning)
            _Scanner(onCode: _sender.sendToQr)
          else ...[
            NewDefaultTextField(
              controller: _codeField,
              hint: loc.habittSyncCode,
              autofocus: true,
              showBorder: true,
              onSubmitted: _sender.joinCode,
            ),
            const SizedBox(height: 16),
            NewDefaultButton.primary(
              label: loc.habittSyncContinue,
              onPressed: () => _sender.joinCode(_codeField.text),
            ),
          ],
          if (_canScan)
            HabittSyncLink(
              label: _scanning ? loc.habittSyncUseCode : loc.habittSyncUseQr,
              onTap: () => setState(() => _scanning = !_scanning),
            ),
        ],
        SenderStep.connecting || SenderStep.done => const [_Loading()],
        SenderStep.comparing => [
          _CompareDigits(
            digits: _sender.digits!,
            onYes: _sender.approve,
            onNo: _sender.reject,
          ),
        ],
        SenderStep.failed => [
          HabittSyncError(habittSyncPairingText(loc, _sender.failure!)),
          NewDefaultButton.primary(
            label: loc.habittSyncTryAgain,
            onPressed: _restart,
          ),
        ],
      },
    );
  }
}

class _Scanner extends StatefulWidget {
  const _Scanner({required this.onCode});

  final ValueChanged<String> onCode;

  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 300,
        child: MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final text = capture.barcodes.firstOrNull?.rawValue;
            if (text != null) widget.onCode(text);
          },
          errorBuilder:
              (context, _) => ColoredBox(
                color: context.watch<ColorProvider>().field,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(child: _Centered(loc.habittSyncNoCamera)),
                ),
              ),
        ),
      ),
    );
  }
}

/// Black on white in both themes: that's what cameras read best.
class _QrCode extends StatelessWidget {
  const _QrCode(this.data);

  final String data;

  @override
  Widget build(BuildContext context) => Center(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: QrImageView(
        data: data,
        size: 260,
        padding: const EdgeInsets.all(20),
        backgroundColor: Colors.white,
      ),
    ),
  );
}

String _groupDigits(String digits) =>
    '${digits.substring(0, 3)} ${digits.substring(3)}';

class _CompareDigits extends StatelessWidget {
  const _CompareDigits({
    required this.digits,
    required this.onYes,
    required this.onNo,
  });

  final String digits;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Centered(loc.habittSyncCompareDesc),
        const SizedBox(height: 16),
        _BigText(_groupDigits(digits)),
        const SizedBox(height: 24),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: NewDefaultButton.secondary(
                label: loc.habittSyncNo,
                onPressed: onNo,
              ),
            ),
            Expanded(
              child: NewDefaultButton.primary(
                label: loc.habittSyncYes,
                onPressed: onYes,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BigText extends StatelessWidget {
  const _BigText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      style: TextStyle(
        color: context.watch<ColorProvider>().text,
        fontSize: 40,
        fontWeight: FontWeight.w600,
        letterSpacing: 4,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    ),
  );
}

class _Centered extends StatelessWidget {
  const _Centered(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(color: context.watch<ColorProvider>().text, fontSize: 16),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: CircularProgressIndicator(
        color: context.watch<ColorProvider>().main,
      ),
    ),
  );
}
