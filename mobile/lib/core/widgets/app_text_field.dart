import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Form fields and search fields differ in the design: the search field is
/// rounder (14 vs 12) and sits on the page background rather than a fill.
enum AppTextFieldVariant { form, search }

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.icon,
    this.trailing,
    this.controller,
    this.obscureText = false,
    this.errorText,
    this.variant = AppTextFieldVariant.form,
    this.onChanged,
    this.keyboardType,
    // Form-field extras (all optional, backward-compatible)
    this.validator,
    this.autovalidateMode,
    this.maxLines = 1,
    this.enabled,
    this.focusNode,
    this.textInputAction,
    this.onFieldSubmitted,
    this.inputFormatters,
  });

  final String? label;
  final String? hint;
  final IconData? icon;
  final Widget? trailing;
  final TextEditingController? controller;
  final bool obscureText;
  final String? errorText;
  final AppTextFieldVariant variant;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;

  // FormField parameters
  final FormFieldValidator<String>? validator;
  final AutovalidateMode? autovalidateMode;
  final int? maxLines;
  final bool? enabled;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final isSearch = variant == AppTextFieldVariant.search;
    final radius = isSearch ? AppRadius.card : AppRadius.md;
    final fill = isSearch ? AppColors.background : AppColors.surfaceSubtle;
    final borderColor = isSearch ? AppColors.borderSubtle : AppColors.border;

    OutlineInputBorder outline(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: BorderSide(color: color, width: width),
        );

    final field = TextFormField(
      controller: controller,
      obscureText: obscureText,
      onChanged: onChanged,
      keyboardType: keyboardType,
      validator: validator,
      autovalidateMode: autovalidateMode,
      maxLines: obscureText ? 1 : maxLines,
      enabled: enabled,
      focusNode: focusNode,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      inputFormatters: inputFormatters,
      style: AppTypography.bodyLarge,
      decoration: InputDecoration(
        hintText: hint,
        errorText: errorText,
        filled: true,
        fillColor: fill,
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 20, color: AppColors.textTertiary),
        suffixIcon: trailing,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        hintStyle:
            AppTypography.bodyLarge.copyWith(color: AppColors.textTertiary),
        border: outline(borderColor),
        enabledBorder: outline(borderColor),
        focusedBorder: outline(AppColors.teal, width: 1.5),
        errorBorder: outline(AppColors.error),
        focusedErrorBorder: outline(AppColors.error, width: 1.5),
      ),
    );

    if (label == null) return field;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label!,
          style: AppTypography.labelSmall.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        field,
      ],
    );
  }
}
