import 'package:flutter/material.dart';

import '../routes.dart';
import '../services/api_client.dart';
import '../theme.dart';

/// Transforms raw exceptions, technical API errors, and backend errors into
/// clear, user-friendly, and polite messages.
String formatUserFriendlyError(
  dynamic error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error == null) return fallback;
  String msg = error is ApiException ? error.message : error.toString();
  msg = msg.replaceAll(RegExp(r'^(ApiException\(\d+\):\s*|Exception:\s*)'), '').trim();

  // If the message is a raw JSON map string or validation object, parse or sanitize
  if (msg.startsWith('{') && msg.contains(':')) {
    final match = RegExp(r'"([^"]+)":\s*\[?"([^"\]]+)"\]?').firstMatch(msg);
    if (match != null) {
      final field = match.group(1);
      final issue = match.group(2);
      msg = '$field: $issue';
    }
  }

  // Friendly human mappings
  final lower = msg.toLowerCase();
  if (lower.contains('already been booked') || lower.contains('already booked')) {
    return 'A booking request has already been submitted for this quote.';
  }
  if (lower.contains('quote not found')) {
    return 'This quote is no longer available.';
  }
  if (lower.contains('cannot book from a quote with status')) {
    return 'This quote cannot be booked right now.';
  }
  if (lower.contains('you do not have access')) {
    return 'You do not have permission to book this quote.';
  }
  if (lower.contains('cannot accept your own quote')) {
    return 'You cannot accept your own quote.';
  }
  if (lower.contains('unable to connect') ||
      lower.contains('network error') ||
      lower.contains('socketexception') ||
      lower.contains('connection refused') ||
      lower.contains('failed host lookup')) {
    return 'Unable to connect to the server. Please check your internet connection.';
  }
  if (lower.contains('not authenticated') || lower.contains('jwt')) {
    return 'Your session has expired. Please sign in again.';
  }

  if (msg.isEmpty || msg == 'API Error') {
    return fallback;
  }
  return msg;
}

/// Icons that mark a snack as a problem (coral accent, stays a little longer)
/// instead of a confirmation (green accent). Keyed by icon so the many existing
/// call sites pick the right tone without changing.
final _problemIcons = <IconData>{
  Icons.error_outline,
  Icons.info_outline,
  Icons.warning_amber_rounded,
  Icons.image_not_supported_outlined,
};

/// Flash message: a dark card with a tone-coloured edge and icon chip. Floats
/// above the bottom nav bar; swipe to dismiss.
void slSnack(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_outline,
}) {
  final cleanMessage = formatUserFriendlyError(message);
  final problem = _problemIcons.contains(icon);
  final tone = problem ? SL.red : SL.greenDot;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        duration: Duration(seconds: problem ? 4 : 3),
        content: Container(
          decoration: BoxDecoration(
            color: SL.navy,
            borderRadius: BorderRadius.circular(SL.rBtn),
            boxShadow: const [
              BoxShadow(color: Color(0x33082C34), blurRadius: 20, offset: Offset(0, 8)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: tone),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: .18),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 18, color: tone),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        cleanMessage,
                        style: SL.manrope(13.5, weight: FontWeight.w700, color: Colors.white, height: 1.35),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
}

/// Teal gradient page header with rounded bottom corners, back button,
/// title/subtitle, and optional trailing + bottom content.
class SLHeader extends StatelessWidget {
  const SLHeader({
    super.key,
    this.title,
    this.subtitle,
    this.showBack = true,
    this.trailing,
    this.bottom,
    this.large = false,
    this.radius = 26,
    this.gradient = SL.headerGradient,
    this.dotted = true,
  });

  final String? title;
  final String? subtitle;
  final bool showBack;
  final Widget? trailing;
  final Widget? bottom;
  final bool large;
  final double radius;
  final Gradient gradient;
  final bool dotted;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Row(
            children: [
              if (showBack) ...[
                const SLBackButton(),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title!, style: SL.pageTitle()),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: SL.manrope(
                            12,
                            color: Colors.white.withValues(alpha: .75),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        if (bottom != null) ...[const SizedBox(height: 14), bottom!],
      ],
    );
    final headerPadding = EdgeInsets.fromLTRB(
      22,
      MediaQuery.paddingOf(context).top + 12,
      22,
      large ? 24 : 18,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
      ),
      padding: dotted ? EdgeInsets.zero : headerPadding,
      child: dotted
          ? ClipRRect(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(radius),
              ),
              child: CustomPaint(
                painter: const SLDottedTexturePainter(),
                child: Padding(padding: headerPadding, child: content),
              ),
            )
          : content,
    );
  }
}

/// Sparse dotted texture (5%-opacity white dots on a 14px grid) that sits
/// under header content — matches the Discover & Bookings redesign's ink
/// header background exactly. Pair with [SL.inkHeaderGradient].
class SLDottedTexturePainter extends CustomPainter {
  const SLDottedTexturePainter();
  static const _spacing = 14.0;
  static const _dotRadius = 1.1;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: .05);
    for (double y = 0; y < size.height; y += _spacing) {
      for (double x = 0; x < size.width; x += _spacing) {
        canvas.drawCircle(Offset(x, y), _dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant SLDottedTexturePainter oldDelegate) => false;
}

class SLBackButton extends StatelessWidget {
  const SLBackButton({super.key, this.onTap, this.dark = false});
  final VoidCallback? onTap;
  final bool dark;

  /// A screen opened from a push notification on a cold start has nothing under
  /// it; send the user to their home (splash restores the session) instead of
  /// leaving Back dead.
  static Future<void> _back(BuildContext context) async {
    final nav = Navigator.of(context);
    if (await nav.maybePop() || !context.mounted) return;
    nav.pushNamedAndRemoveUntil(Routes.splash, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Back',
      child: GestureDetector(
        onTap: onTap ?? () => _back(context),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: dark
                ? const Color(0x8C122028)
                : Colors.white.withValues(alpha: .14),
          ),
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 16,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class SLPrimaryButton extends StatefulWidget {
  const SLPrimaryButton(
    this.label, {
    super.key,
    this.onTap,
    this.margin,
    this.fontSize = 15,
    this.loading = false,
    this.success = false,
    this.successLabel,
    this.color,
    this.pressedColor,
    this.gradient = SL.tealButtonGradient,
    this.shadow = SL.ctaShadow,
  });
  final String label;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  final double fontSize;
  final bool loading;

  /// True once the action this button triggers has completed successfully.
  /// Callers flip this on briefly (e.g. for ~700ms) after an awaited
  /// success, before navigating away — never a silent double-tap gap
  /// between "loading" and the screen changing.
  final bool success;

  /// Label shown while [success] is true — defaults to [label] with a
  /// leading check icon if omitted.
  final String? successLabel;
  final Color? color;

  /// Solid fill shown while the button is actively pressed — defaults to
  /// [SL.tealDark] when using the default gradient, or a 15%-darker mix of
  /// [color] for solid-color variants.
  final Color? pressedColor;
  final Gradient? gradient;
  final List<BoxShadow>? shadow;

  @override
  State<SLPrimaryButton> createState() => _SLPrimaryButtonState();
}

class _SLPrimaryButtonState extends State<SLPrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null && !widget.loading && !widget.success;
    // An explicit `color` (e.g. the coral variant) always wins and renders
    // flat; otherwise fall back to the gradient look every primary action
    // uses by default. Disabled/loading/success/pressed all render as a
    // flat fill — the gradient only appears on the plain enabled state.
    final baseColor = widget.color ?? SL.teal;
    final useGradient = widget.color == null && widget.gradient != null;

    Color? flatColor;
    Gradient? gradient;
    if (widget.success) {
      flatColor = SL.green;
    } else if (!enabled) {
      flatColor = baseColor.withValues(alpha: .55);
    } else if (_pressed) {
      flatColor =
          widget.pressedColor ?? (useGradient ? SL.tealDark : baseColor);
    } else if (useGradient) {
      gradient = widget.gradient;
    } else {
      flatColor = baseColor;
    }

    return Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: flatColor,
        gradient: gradient,
        borderRadius: BorderRadius.circular(SL.rBtn),
        boxShadow: (enabled || widget.success) ? widget.shadow : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? widget.onTap : null,
          onHighlightChanged: (isHighlighted) =>
              setState(() => _pressed = isHighlighted),
          borderRadius: BorderRadius.circular(SL.rBtn),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 15),
            alignment: Alignment.center,
            child: widget.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : widget.success
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.successLabel ?? widget.label,
                        style: SL.btn(size: widget.fontSize),
                      ),
                    ],
                  )
                : Text(widget.label, style: SL.btn(size: widget.fontSize)),
          ),
        ),
      ),
    );
  }
}

class SLOutlineButton extends StatelessWidget {
  const SLOutlineButton(
    this.label, {
    super.key,
    this.onTap,
    this.color = SL.teal,
    this.borderColor,
    this.fontSize = 15,
  });
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color? borderColor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(SL.rBtn),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SL.rBtn),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: borderColor ?? color, width: 1.4),
            borderRadius: BorderRadius.circular(SL.rBtn),
          ),
          child: Text(
            label,
            style: SL.btn(size: fontSize, color: color),
          ),
        ),
      ),
    );
  }
}

class SLSecondaryButton extends StatelessWidget {
  const SLSecondaryButton(
    this.label, {
    super.key,
    this.onTap,
    this.margin,
    this.fontSize = 15,
  });
  final String label;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Container(
      margin: margin,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SL.rBtn),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(SL.rBtn),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(
                color: enabled ? SL.teal : SL.teal.withValues(alpha: .5),
                width: 1.4,
              ),
              borderRadius: BorderRadius.circular(SL.rBtn),
            ),
            child: Text(
              label,
              style: SL.btn(
                size: fontSize,
                color: enabled ? SL.teal : SL.teal.withValues(alpha: .5),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SLCard extends StatelessWidget {
  const SLCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.radius = SL.rCard,
    this.shadow = SL.cardShadow,
    this.border,
    this.color = Colors.white,
    this.margin,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<BoxShadow> shadow;
  final BoxBorder? border;
  final Color color;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: shadow,
        border: border,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: card,
    );
  }
}

class SLAvatar extends StatelessWidget {
  const SLAvatar(
    this.initials, {
    super.key,
    this.gradient = SL.avatarTeal,
    this.size = 46,
    this.fontSize,
    this.radius,
    this.border,
  });
  final String initials;
  final Gradient gradient;
  final double size;
  final double? fontSize;
  final double? radius;
  final BoxBorder? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: gradient,
        border: border,
        borderRadius: radius != null ? BorderRadius.circular(radius!) : null,
        shape: radius != null ? BoxShape.rectangle : BoxShape.circle,
      ),
      child: Text(initials, style: SL.sora(size * .32, color: Colors.white)),
    );
  }
}

class SLPill extends StatelessWidget {
  const SLPill(
    this.label, {
    super.key,
    this.selected = false,
    this.onTap,
    this.selectedColor = SL.teal,
    this.icon,
    this.fontSize = 12,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color selectedColor;
  final Widget? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? selectedColor : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: selected ? null : Border.all(color: SL.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 5)],
            Text(
              label,
              style: SL.manrope(
                fontSize,
                weight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? Colors.white : SL.label,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White pill on the teal header (used in header chip rows / tabs).
class SLHeaderPill extends StatelessWidget {
  const SLHeaderPill(
    this.label, {
    super.key,
    this.selected = false,
    this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: SL.manrope(
            12,
            weight: FontWeight.w800,
            color: selected ? SL.tealDeep : Colors.white,
          ),
        ),
      ),
    );
  }
}

class SLBadge extends StatelessWidget {
  const SLBadge(
    this.label, {
    super.key,
    this.color = SL.teal,
    this.background,
    this.icon,
    this.fontSize = 11.5,
  });
  final String label;
  final Color color;
  final Color? background;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: SL.manrope(fontSize, weight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class SLStatusBadge extends StatelessWidget {
  const SLStatusBadge.confirmed({super.key})
    : label = 'Confirmed',
      color = SL.green,
      background = const Color(0x1A22C55E);
  const SLStatusBadge.inProgress({super.key})
    : label = 'In Progress',
      color = SL.tealDeep,
      background = const Color(0x1A0097A7);
  const SLStatusBadge.pending({super.key})
    : label = 'Pending',
      color = SL.amber,
      background = const Color(0x26F5B942);
  const SLStatusBadge.requested({super.key})
    : label = 'Requested',
      color = SL.amber,
      background = const Color(0x26F5B942);
  const SLStatusBadge.proposed({super.key})
    : label = 'New time',
      color = SL.tealDeep,
      background = const Color(0x1A0097A7);
  const SLStatusBadge.declined({super.key, String? customLabel})
    : label = customLabel ?? 'Declined',
      color = SL.redDark,
      background = SL.redBg;
  const SLStatusBadge.expired({super.key})
    : label = 'Expired',
      color = SL.coralDeep,
      background = SL.coralBg;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: SL.manrope(11, weight: FontWeight.w800, color: color),
      ),
    );
  }
}

class SLSectionLabel extends StatelessWidget {
  const SLSectionLabel(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label.toUpperCase(), style: SL.eyebrow());
  }
}

class SLSectionHeader extends StatelessWidget {
  const SLSectionHeader(
    this.title, {
    super.key,
    this.actionLabel,
    this.onAction,
    this.size = 16.5,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: Text(title, style: SL.sora(size, spacing: -.2))),
        if (actionLabel != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              actionLabel!,
              style: SL.manrope(13, weight: FontWeight.w700, color: SL.teal),
            ),
          ),
      ],
    );
  }
}

/// Tinted informational banner (teal or green variants in the design).
class SLBanner extends StatelessWidget {
  const SLBanner(
    this.text, {
    super.key,
    this.icon = Icons.info_outline,
    this.bold,
    this.green = false,
  });
  final String text;
  final String? bold;
  final IconData icon;
  final bool green;

  @override
  Widget build(BuildContext context) {
    final tint = green ? SL.greenBright : SL.teal;
    final textColor = green ? SL.greenText : SL.tealText;
    final iconColor = green ? SL.green : SL.tealDeep;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: green ? .08 : .07),
        border: Border.all(color: tint.withValues(alpha: green ? .25 : .2)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 11),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  if (bold != null)
                    TextSpan(
                      text: '$bold ',
                      style: SL.manrope(
                        12.5,
                        weight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                  TextSpan(text: text),
                ],
              ),
              style: SL.manrope(
                12.5,
                weight: FontWeight.w600,
                color: textColor,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SLInput extends StatelessWidget {
  const SLInput({
    super.key,
    this.hint,
    this.value,
    this.icon,
    this.trailing,
    this.focused = false,
    this.maxLines = 1,
    this.fill = Colors.white,
  });

  final String? hint;
  final String? value;
  final IconData? icon;
  final Widget? trailing;
  final bool focused;
  final int maxLines;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(SL.rInput),
        border: Border.all(
          color: focused ? SL.teal : SL.border,
          width: focused ? 1.6 : 1,
        ),
        boxShadow: focused
            ? [const BoxShadow(color: Color(0x140097A7), spreadRadius: 3)]
            : null,
      ),
      child: Row(
        crossAxisAlignment: maxLines > 1
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: focused ? SL.teal : SL.hint),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              value ?? hint ?? '',
              maxLines: maxLines,
              style: SL.manrope(
                value != null ? 13.5 : 14,
                weight: value != null ? FontWeight.w600 : FontWeight.w500,
                color: value != null ? SL.label : SL.hint,
                height: maxLines > 1 ? 1.55 : null,
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

class SLFieldLabel extends StatelessWidget {
  const SLFieldLabel(this.label, {super.key, this.trailing});
  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(label, style: SL.fieldLabel()),
          if (trailing != null) ...[
            const SizedBox(width: 4),
            Text(trailing!, style: SL.manrope(12, color: SL.hint)),
          ],
        ],
      ),
    );
  }
}

/// Key/value row used inside white summary cards.
class SLKeyValueRow extends StatelessWidget {
  const SLKeyValueRow(
    this.k,
    this.v, {
    super.key,
    this.valueColor = SL.ink,
    this.divider = true,
    this.emphasize = false,
  });
  final String k;
  final String v;
  final Color valueColor;
  final bool divider;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        border: divider
            ? const Border(bottom: BorderSide(color: SL.divider))
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(k, style: SL.manrope(12.5, color: SL.hint)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.right,
              style: emphasize
                  ? SL.sora(15, weight: FontWeight.w800, color: valueColor)
                  : SL.manrope(13, weight: FontWeight.w700, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class SLStars extends StatelessWidget {
  const SLStars({
    super.key,
    this.count = 5,
    this.filled = 5,
    this.size = 12,
    this.onTap,
  });
  final int count;
  final int filled;
  final double size;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          GestureDetector(
            onTap: onTap == null ? null : () => onTap!(i + 1),
            child: Padding(
              padding: EdgeInsets.only(right: i == count - 1 ? 0 : 2),
              child: Icon(
                Icons.star_rounded,
                size: size,
                color: i < filled ? SL.gold : const Color(0xFFD8DEE3),
              ),
            ),
          ),
      ],
    );
  }
}

class SLStatCell extends StatelessWidget {
  const SLStatCell(
    this.value,
    this.label, {
    super.key,
    this.valueColor = SL.ink,
    this.divider = true,
  });
  final String value;
  final String label;
  final Color valueColor;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        decoration: BoxDecoration(
          border: divider
              ? const Border(right: BorderSide(color: SL.divider))
              : null,
        ),
        child: Column(
          children: [
            Text(
              value,
              style: SL.sora(17, weight: FontWeight.w800, color: valueColor),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, maxLines: 1, style: SL.manrope(11, color: SL.hint)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft gradient photo placeholder with a faint icon watermark — a tasteful
/// stand-in for real imagery until photo assets / a CDN are wired.
class SLPhotoPlaceholder extends StatelessWidget {
  const SLPhotoPlaceholder({
    super.key,
    this.height = 96,
    this.radius = 0,
    this.label,
    this.greenish = false,
    this.icon = Icons.image_rounded,
  });
  final double height;
  final double radius;
  final Widget? label;
  final bool greenish;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = greenish
        ? const [Color(0xFFDCF0E8), Color(0xFFB6DFD0)]
        : const [Color(0xFFDEEBEF), Color(0xFFBAD6DE)];
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -height * .06,
              bottom: -height * .12,
              child: Icon(
                icon,
                size: height * .55,
                color: Colors.white.withValues(alpha: .42),
              ),
            ),
            if (label != null) label!,
          ],
        ),
      ),
    );
  }
}

/// Faux map tile — light base, roads, a route line and a centre pin. Stands in
/// where a real map SDK will render (booking / job location previews).
class SLMapPlaceholder extends StatelessWidget {
  const SLMapPlaceholder({
    super.key,
    this.height = 130,
    this.radius = 16,
    this.child,
  });
  final double height;
  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _MapPainter(),
          child: Stack(
            children: [
              Center(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: SL.cardShadow,
                  ),
                  child: const Icon(
                    Icons.place_rounded,
                    size: 20,
                    color: SL.teal,
                  ),
                ),
              ),
              if (child != null) child!,
            ],
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE8EFEC),
    );
    final park = Paint()..color = const Color(0xFFD4E7D3);
    canvas.drawRRect(
      RRect.fromLTRBR(
        size.width * .05,
        size.height * .1,
        size.width * .33,
        size.height * .45,
        const Radius.circular(6),
      ),
      park,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        size.width * .62,
        size.height * .56,
        size.width * .93,
        size.height * .92,
        const Radius.circular(6),
      ),
      park,
    );
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 6;
    canvas.drawLine(
      Offset(0, size.height * .52),
      Offset(size.width, size.height * .34),
      road,
    );
    canvas.drawLine(
      Offset(size.width * .42, 0),
      Offset(size.width * .52, size.height),
      road,
    );
    final road2 = Paint()
      ..color = Colors.white
      ..strokeWidth = 4;
    canvas.drawLine(
      Offset(0, size.height * .82),
      Offset(size.width, size.height * .74),
      road2,
    );
    final route = Paint()
      ..color = SL.teal.withValues(alpha: .55)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(size.width * .16, size.height * .84)
      ..lineTo(size.width * .46, size.height * .6)
      ..lineTo(size.width * .5, size.height * .5);
    canvas.drawPath(path, route);
  }

  @override
  bool shouldRepaint(covariant _MapPainter oldDelegate) => false;
}

/// Verified shield inline icon.
class SLVerifiedIcon extends StatelessWidget {
  const SLVerifiedIcon({super.key, this.size = 14});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.verified_user_outlined, size: size, color: SL.teal);
  }
}

class SLCheckbox extends StatelessWidget {
  const SLCheckbox({super.key, required this.checked, this.color = SL.teal});
  final bool checked;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 23,
      height: 23,
      decoration: BoxDecoration(
        color: checked ? color : Colors.white,
        borderRadius: BorderRadius.circular(7),
        border: checked
            ? null
            : Border.all(color: const Color(0xFFC4CFD6), width: 1.8),
      ),
      child: checked
          ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
          : null,
    );
  }
}

/// iOS-style themed on/off toggle used in settings rows.
class SLSwitch extends StatelessWidget {
  const SLSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      container: true,
      child: GestureDetector(
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          width: 46,
          height: 28,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? SL.teal : const Color(0xFFCBD5DA),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}

/// A single shimmering skeleton block for loading states.
class SLSkeleton extends StatefulWidget {
  const SLSkeleton({super.key, this.width, this.height = 14, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  State<SLSkeleton> createState() => _SLSkeletonState();
}

class _SLSkeletonState extends State<SLSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1 - 2 * _c.value, 0),
            end: Alignment(1 - 2 * _c.value, 0),
            colors: const [
              Color(0xFFEDF1F3),
              Color(0xFFDBE2E6),
              Color(0xFFEDF1F3),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card-shaped skeleton row approximating a list item while data loads.
class SLSkeletonCard extends StatelessWidget {
  const SLSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return SLCard(
      child: Row(
        children: const [
          SLSkeleton(width: 48, height: 48, radius: 14),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SLSkeleton(width: 140, height: 13),
                SizedBox(height: 8),
                SLSkeleton(width: 90, height: 11),
                SizedBox(height: 10),
                SLSkeleton(height: 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A reusable centred empty-state (icon bubble + title + optional subtitle/CTA).
class SLEmptyState extends StatelessWidget {
  const SLEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 32, color: SL.teal),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: SL.sora(16)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: SL.manrope(13, color: SL.hint, height: 1.5),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// A tappable document-upload card (ID, insurance, etc.) that shows a real
/// "Uploaded" state once [done] is true. Shared by Worker Registration and
/// the Verification Status screen.
class SLUploadCard extends StatelessWidget {
  const SLUploadCard({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    this.done = false,
    this.onTap,
  });
  final IconData icon;
  final String title;
  final String sub;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: done ? SL.green : const Color(0xFFB9C6CD),
            width: 1.6,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: (done ? SL.green : SL.teal).withValues(alpha: .09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                done ? Icons.check_rounded : icon,
                size: 18,
                color: done ? SL.green : SL.teal,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SL.manrope(13.5, weight: FontWeight.w800)),
                  Text(
                    done ? 'Uploaded' : sub,
                    style: SL.manrope(11.5, color: done ? SL.green : SL.hint),
                  ),
                ],
              ),
            ),
            Icon(
              done ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
              size: done ? 20 : 17,
              color: done ? SL.green : SL.faint,
            ),
          ],
        ),
      ),
    );
  }
}

/// A single selectable row used by simple picker screens (Language, Currency,
/// Appearance): label + optional subtitle, a trailing check when selected.
class SLSelectableRow extends StatelessWidget {
  const SLSelectableRow({
    super.key,
    required this.label,
    this.subtitle,
    this.leading,
    required this.selected,
    required this.onTap,
    this.divider = true,
  });
  final String label;
  final String? subtitle;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          border: divider
              ? const Border(bottom: BorderSide(color: SL.divider))
              : null,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 13)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: SL.manrope(
                      13.5,
                      weight: selected ? FontWeight.w800 : FontWeight.w700,
                      color: selected ? SL.tealDeep : SL.ink,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: SL.manrope(11.5, color: SL.hint)),
                  ],
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, size: 20, color: SL.teal)
            else
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: SL.border, width: 1.6),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
