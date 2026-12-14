import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// State-of-the-art, editable text field styled with active focus glow,
/// micro-animations, and rich typography. Backed by [TextFormField] so it
/// participates in [Form] validation with inline error messages.
class SLTextField extends StatefulWidget {
  const SLTextField({
    super.key,
    this.controller,
    this.focusNode,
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
    this.prefix,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
    this.hasError = false,
    this.semanticLabel,
  });

  /// Screen-reader name; falls back to [hint].
  final String? semanticLabel;

  final TextEditingController? controller;
  final FocusNode? focusNode;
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
  /// Replaces [icon] as the leading widget (e.g. the country-code picker).
  final Widget? prefix;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted;
  final bool hasError;

  @override
  State<SLTextField> createState() => _SLTextFieldState();
}

class _SLTextFieldState extends State<SLTextField> {
  late bool _obscured = widget.obscure;
  late FocusNode _focusNode;
  bool _internalFocus = false;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _focusNode = FocusNode();
      _internalFocus = true;
    } else {
      _focusNode = widget.focusNode!;
    }
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted && _hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  @override
  void didUpdateWidget(SLTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      if (oldWidget.focusNode == null) {
        _focusNode.removeListener(_onFocusChange);
      } else {
        oldWidget.focusNode!.removeListener(_onFocusChange);
      }
      if (_internalFocus) {
        _focusNode.dispose();
      }
      if (widget.focusNode == null) {
        _focusNode = FocusNode();
        _internalFocus = true;
      } else {
        _focusNode = widget.focusNode!;
        _internalFocus = false;
      }
      _focusNode.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    if (_internalFocus) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multiline = widget.maxLines > 1;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SL.rInput),
        boxShadow: _hasFocus
            ? const [
                BoxShadow(
                  color: Color(0x220097A7),
                  blurRadius: 12,
                  offset: Offset(0, 3),
                  spreadRadius: 1,
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x08082C34),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                  spreadRadius: 0,
                ),
              ],
      ),
      child: Semantics(
        // The visible field label is a separate Text, so name the field from its hint for screen readers.
        label: widget.semanticLabel ?? widget.hint,
        textField: true,
        child: TextFormField(
        controller: widget.controller,
        focusNode: _focusNode,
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
        cursorWidth: 2,
        cursorRadius: const Radius.circular(2),
        style: SL.manrope(14, weight: FontWeight.w600, color: SL.ink, height: multiline ? 1.5 : null),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: widget.hasError
              ? const Color(0xFFFFF5F5)
              : (_hasFocus ? const Color(0xFFF4FAFA) : widget.fill),
          hintText: widget.hint,
          hintStyle: SL.manrope(14, color: SL.hint),
          prefixText: widget.prefixText,
          prefixStyle: SL.manrope(14, weight: FontWeight.w800, color: _hasFocus ? SL.tealDark : SL.label),
          prefixIcon: widget.prefix != null
              ? Padding(padding: const EdgeInsets.only(left: 6), child: widget.prefix)
              : widget.icon == null
              ? null
              : AnimatedPadding(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.only(left: 14, right: 10, bottom: multiline ? 44 : 0),
                  child: Icon(
                    widget.icon,
                    size: 18,
                    color: _hasFocus ? SL.teal : SL.hint,
                  ),
                ),
          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
          suffixIcon: _buildSuffix(),
          suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
          contentPadding: EdgeInsets.fromLTRB(widget.icon == null && widget.prefix == null ? 14 : 0, 14, 14, 14),
          enabledBorder: widget.hasError ? _border(SL.red, 1.4) : _border(SL.border, 1.2),
          focusedBorder: widget.hasError ? _border(SL.red, 1.8) : _border(SL.teal, 1.8),
          errorBorder: _border(SL.red, 1.2),
          focusedErrorBorder: _border(SL.red, 1.8),
          errorStyle: SL.manrope(11.5, weight: FontWeight.w600, color: SL.red),
        ),
        ),
      ),
    );
  }

  Widget? _buildSuffix() {
    if (widget.obscure) {
      return Padding(
        padding: const EdgeInsets.only(right: 14),
        child: Semantics(
          button: true,
          label: _obscured ? 'Show password' : 'Hide password',
          excludeSemantics: true,
          onTap: () => setState(() => _obscured = !_obscured),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _obscured = !_obscured),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              // widthFactor/heightFactor: a bare Center would fill the whole field and hide the hint.
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  _obscured ? 'Show' : 'Hide',
                  style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal),
                ),
              ),
            ),
          ),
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

/// Six-box OTP entry with interactive active focus highlights, smooth elevation,
/// and auto-advance focus behavior.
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

  /// Wipes every box and returns focus to the first one — used after a
  /// rejected code so the user isn't left staring at a wrong-but-still-filled
  /// entry.
  void clear() {
    for (final c in _controllers) {
      c.clear();
    }
    if (mounted) {
      _nodes.first.requestFocus();
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < widget.length; i++) {
      _nodes[i].addListener(_onNodeFocus);
    }
  }

  void _onNodeFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (var i = 0; i < widget.length; i++) {
      _nodes[i].removeListener(_onNodeFocus);
      _nodes[i].dispose();
      _controllers[i].dispose();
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
          // Flexible: the fixed 48 px box is clamped to its share, so six boxes fit a 360 dp phone.
          Flexible(child: _buildOtpBox(i)),
        ],
      ],
    );
  }

  Widget _buildOtpBox(int i) {
    final hasFocus = _nodes[i].hasFocus;
    final isFilled = _controllers[i].text.isNotEmpty;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      width: 48,
      height: 58,
      decoration: BoxDecoration(
        color: hasFocus
            ? const Color(0xFFF0FDFD)
            : (isFilled ? Colors.white : const Color(0xFFFAFCFD)),
        borderRadius: BorderRadius.circular(14),
        boxShadow: hasFocus
            ? const [
                BoxShadow(
                  color: Color(0x300097A7),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                  spreadRadius: 1,
                ),
              ]
            : (isFilled
                ? const [
                    BoxShadow(
                      color: Color(0x10082C34),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null),
      ),
      child: Focus(
        // TextField.onChanged never fires for a backspace press when the box is
        // already empty (there's nothing to delete), so the existing focus-back
        // logic in _onChanged never runs for that case — handle the raw key here.
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.backspace &&
              _controllers[i].text.isEmpty &&
              i > 0) {
            _controllers[i - 1].clear();
            _nodes[i - 1].requestFocus();
            widget.onChanged?.call(code);
            setState(() {});
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Semantics(
          label: 'Code digit ${i + 1} of ${widget.length}',
          child: TextField(
          controller: _controllers[i],
          focusNode: _nodes[i],
          autofocus: i == 0,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          maxLength: 1,
          cursorColor: SL.teal,
          cursorWidth: 2.2,
          style: SL.sora(22, weight: FontWeight.w800, color: SL.ink),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: i == 0 ? const [AutofillHints.oneTimeCode] : null,
          onChanged: (v) => _onChanged(i, v),
          decoration: InputDecoration(
            counterText: '',
            filled: false,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: isFilled ? SL.tealDark : SL.border,
                width: isFilled ? 1.4 : 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                color: SL.teal,
                width: 2.0,
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }
}
