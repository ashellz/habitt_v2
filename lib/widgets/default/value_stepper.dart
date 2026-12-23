import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
import 'package:habitt/providers/color_provider.dart';
import 'package:provider/provider.dart';

/// Minus, a big number with its caption, plus. Tapping the number edits it
/// with the keyboard, holding plus repeats.
class ValueStepper extends StatefulWidget {
  const ValueStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.caption,
    this.min = 0,
    this.max = 9999,
    this.step = 1,
    this.valueText,
    this.editable = true,
    this.onTapValue,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final String? caption;
  final int min;
  final int max;
  final int step;

  /// Shown instead of the plain number, for values like durations.
  final String? valueText;
  final bool editable;

  /// Replaces keyboard editing, e.g. with a time picker.
  final VoidCallback? onTapValue;

  @override
  State<ValueStepper> createState() => _ValueStepperState();
}

class _ValueStepperState extends State<ValueStepper> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _repeat;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus && _editing) setState(() => _editing = false);
    });
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _change(int delta) {
    final next = (widget.value + delta).clamp(widget.min, widget.max);
    if (next == widget.value) return;
    HapticFeedback.selectionClick();
    widget.onChanged(next);
    if (_editing) _setText(next);
  }

  void _setText(int value) {
    final text = value.toString();
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _startRepeating() {
    _repeat?.cancel();
    _repeat = Timer.periodic(
      const Duration(milliseconds: 150),
      (_) => _change(widget.step),
    );
  }

  void _stopRepeating() {
    _repeat?.cancel();
    _repeat = null;
  }

  void _startEditing() {
    _setText(widget.value);
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    setState(() => _editing = true);
    _focusNode.requestFocus();
  }

  // an empty field keeps the last value
  void _onTyped(String text) {
    final parsed = int.tryParse(text);
    if (parsed == null) return;
    final next = parsed.clamp(widget.min, widget.max);
    if (next != parsed) _setText(next);
    widget.onChanged(next);
  }

  Widget _roundButton(ColorProvider cp, String icon, Key key) {
    return Container(
      key: key,
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: cp.field, shape: BoxShape.circle),
      child: SvgPicture.asset(
        'assets/images/new-svg/$icon.svg',
        colorFilter: ColorFilter.mode(cp.text, BlendMode.srcIn),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<ColorProvider>();
    final valueStyle = TextStyle(
      color: cp.text,
      fontSize: 32,
      fontWeight: FontWeight.w500,
      height: 1.2,
    );

    return Row(
      children: [
        Semantics(
          button: true,
          label: '−',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _change(-widget.step),
            child: _roundButton(cp, 'minus', const Key('stepperMinus')),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_editing)
                Container(
                  width: 120,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: cp.main, width: 2),
                    ),
                  ),
                  child: TextField(
                    key: const Key('stepperField'),
                    controller: _controller,
                    focusNode: _focusNode,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    cursorColor: cp.main,
                    style: valueStyle,
                    decoration: const InputDecoration.collapsed(hintText: ''),
                    onChanged: _onTyped,
                  ),
                )
              else
                GestureDetector(
                  key: const Key('stepperValue'),
                  behavior: HitTestBehavior.opaque,
                  onTap:
                      widget.onTapValue ??
                      (widget.editable ? _startEditing : null),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 80),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        widget.valueText ?? '${widget.value}',
                        textAlign: TextAlign.center,
                        style: valueStyle,
                      ),
                    ),
                  ),
                ),
              if (widget.caption != null)
                Text(
                  widget.caption!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cp.greyText, fontSize: 13),
                ),
            ],
          ),
        ),
        Semantics(
          button: true,
          label: '+',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _change(widget.step),
            onLongPressStart: (_) => _startRepeating(),
            onLongPressEnd: (_) => _stopRepeating(),
            onLongPressCancel: _stopRepeating,
            child: _roundButton(cp, 'plus', const Key('stepperPlus')),
          ),
        ),
      ],
    );
  }
}
