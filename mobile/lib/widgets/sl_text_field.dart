import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// A real, editable text field styled to match the static [SLInput] design.
/// Backed by [TextFormField] so it participates in [Form] validation with
/// inline error messages, and handles its own show/hide toggle for passwords.
class SLTextField extends StatefulWidget {
  const SLTextField({
    super.key,
    this.controller,
    this.hint,
    this.icon,
    this.suffix,
    this.keyboardType,
    this.obscure = false,
    this.maxLines = 1,
    this.minLines,
    this.validator,
    this.onChanged,
    this.textInputAction,
    this.inputFormatters,
    this.fill = Colors.white,
    this.autofocus = false,
    this.prefixText,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String? hint;
  final IconData? icon;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final bool obscure;
  final int maxLines;
  final int? minLines;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final Color fill;
  final bool autofocus;
  final String? prefixText;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted;

  @override
  State<SLTextField> createState() => _SLTextFieldState();
}

class _SLTextFieldState extends State<SLTextField> {
  late bool _obscured = widget.obscure;

  @override
  Widget build(BuildContext context) {
    final multiline = widget.maxLines > 1;
    return TextFormField(
      controller: widget.controller,
      keyboardType: widget.keyboardType ??
          (multiline ? TextInputType.multiline : TextInputType.text),
      obscureText: _obscured,
      maxLines: _obscured ? 1 : widget.maxLines,
      minLines: widget.minLines,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      autofocus: widget.autofocus,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      textCapitalization: widget.textCapitalization,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      cursorColor: SL.teal,
      style: SL.manrope(14, weight: FontWeight.w600, color: SL.ink, height: multiline ? 1.5 : null),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: widget.fill,
        hintText: widget.hint,
        hintStyle: SL.manrope(14, color: SL.hint),
        prefixText: widget.prefixText,
        prefixStyle: SL.manrope(14, weight: FontWeight.w700, color: SL.label),
        prefixIcon: widget.icon == null
            ? null
            : Padding(
                padding: EdgeInsets.only(left: 14, right: 10, bottom: multiline ? 44 : 0),
                child: Icon(widget.icon, size: 17, color: SL.hint),
              ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: _buildSuffix(),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding: EdgeInsets.fromLTRB(widget.icon == null ? 14 : 0, 13, 14, 13),
        enabledBorder: _border(SL.border, 1),
        focusedBorder: _border(SL.teal, 1.6),
        errorBorder: _border(SL.red, 1.2),
        focusedErrorBorder: _border(SL.red, 1.6),
        errorStyle: SL.manrope(11.5, weight: FontWeight.w600, color: SL.red),
      ),
    );
  }

  Widget? _buildSuffix() {
    if (widget.obscure) {
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: GestureDetector(
          onTap: () => setState(() => _obscured = !_obscured),
          child: Text(_obscured ? 'Show' : 'Hide',
              style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal)),
        ),
      );
    }
    if (widget.suffix != null) {
      return Padding(padding: const EdgeInsets.only(right: 14), child: widget.suffix);
    }
    return null;
  }

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(SL.rInput),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Six-box OTP entry. Reports the concatenated code via [onChanged] and
/// [onCompleted]; auto-advances focus while typing.
class SLOtpField extends StatefulWidget {
  const SLOtpField({super.key, this.length = 6, this.onChanged, this.onCompleted});
  final int length;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  @override
  State<SLOtpField> createState() => SLOtpFieldState();
}

class SLOtpFieldState extends State<SLOtpField> {
  late final List<TextEditingController> _controllers =
      List.generate(widget.length, (_) => TextEditingController());
  late final List<FocusNode> _nodes = List.generate(widget.length, (_) => FocusNode());

  String get code => _controllers.map((c) => c.text).join();

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  void _onChanged(int i, String v) {
    if (v.isNotEmpty && i < widget.length - 1) {
      _nodes[i + 1].requestFocus();
    } else if (v.isEmpty && i > 0) {
      _nodes[i - 1].requestFocus();
    }
    widget.onChanged?.call(code);
    if (code.length == widget.length) widget.onCompleted?.call(code);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < widget.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          SizedBox(
            width: 46,
            height: 56,
            child: TextField(
              controller: _controllers[i],
              focusNode: _nodes[i],
              autofocus: i == 0,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 1,
              cursorColor: SL.teal,
              style: SL.sora(21),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (v) => _onChanged(i, v),
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                contentPadding: EdgeInsets.zero,
                enabledBorder: _box(SL.border, 1),
                focusedBorder: _box(SL.teal, 2),
              ),
            ),
          ),
        ],
      ],
    );
  }

  OutlineInputBorder _box(Color color, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: color, width: width),
      );
}
