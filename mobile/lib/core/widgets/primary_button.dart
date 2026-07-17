import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';

/// Measured from the approved prototype: large CTAs are 55–57px tall
/// (normalized to 56) with a 14px radius — NOT a pill. The 99px pill is for
/// badges and chips.
enum PrimaryButtonSize { large, medium, small }

extension PrimaryButtonSizeX on PrimaryButtonSize {
  double get height => switch (this) {
    PrimaryButtonSize.large => 56,
    PrimaryButtonSize.medium => 44,
    PrimaryButtonSize.small => 36,
  };

  double get radius => switch (this) {
    PrimaryButtonSize.large => AppRadius.card,
    PrimaryButtonSize.medium => AppRadius.md,
    PrimaryButtonSize.small => AppRadius.md,
  };

  TextStyle get textStyle => switch (this) {
    PrimaryButtonSize.large => AppTypography.titleMedium.copyWith(
      fontWeight: FontWeight.w700,
    ),
    _ => AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w700),
  };

  bool get hasGlow => this == PrimaryButtonSize.large;
}

/// The teal call-to-action.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.size = PrimaryButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final PrimaryButtonSize size;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onPressed != null && !isLoading;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size.radius),
        boxShadow: isEnabled && size.hasGlow ? AppShadows.tealGlow : null,
      ),
      child: ElevatedButton(
        onPressed: isEnabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.textDisabled,
          disabledForegroundColor: AppColors.onPrimary,
          elevation: 0,
          minimumSize: Size.fromHeight(size.height),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(size.radius),
          ),
          textStyle: size.textStyle,
        ),
        child: isLoading
            ? SizedBox(
                height: size.height * 0.4,
                width: size.height * 0.4,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.onPrimary,
                  ),
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// The outlined counterpart to [PrimaryButton].
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.size = PrimaryButtonSize.large,
  });

  final String label;
  final VoidCallback? onPressed;
  final PrimaryButtonSize size;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.teal,
        minimumSize: Size.fromHeight(size.height),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(size.radius),
        ),
        textStyle: size.textStyle,
      ),
      child: Text(label),
    );
  }
}
