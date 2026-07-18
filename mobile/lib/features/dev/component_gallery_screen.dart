import 'package:flutter/material.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/app_bottom_nav.dart';
import 'package:mobile/core/widgets/app_card.dart';
import 'package:mobile/core/widgets/app_filter_chip.dart';
import 'package:mobile/core/widgets/app_text_field.dart';
import 'package:mobile/core/widgets/avatar.dart';
import 'package:mobile/core/widgets/pill.dart';
import 'package:mobile/core/widgets/primary_button.dart';
import 'package:mobile/core/widgets/section_header.dart';
import 'package:mobile/core/widgets/worker_card.dart';

/// Dev-only visual reference for comparing components against
/// `Design/ServLocal App (standalone).html` at 412px.
class ComponentGalleryScreen extends StatelessWidget {
  const ComponentGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Component Gallery')),
      bottomNavigationBar: AppBottomNav(
        current: AppBottomNavTab.home,
        onSelect: (_) {},
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          Text('Typography', style: AppTypography.displayMedium),
          const SizedBox(height: AppSpacing.md),
          Text('displayLarge 26', style: AppTypography.displayLarge),
          Text('displayMedium 22', style: AppTypography.displayMedium),
          Text('titleLarge 18', style: AppTypography.titleLarge),
          Text('titleMedium 16', style: AppTypography.titleMedium),
          Text('bodyLarge 16', style: AppTypography.bodyLarge),
          Text('bodyMedium 14', style: AppTypography.bodyMedium),
          Text('labelSmall 12', style: AppTypography.labelSmall),
          const SizedBox(height: AppSpacing.xxl),

          const SectionHeader(title: 'Buttons', actionLabel: 'See all'),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: 'Sign In', onPressed: () {}),
          const SizedBox(height: AppSpacing.md),
          const PrimaryButton(label: 'Disabled', onPressed: null),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(label: 'Loading', isLoading: true, onPressed: () {}),
          const SizedBox(height: AppSpacing.md),
          SecondaryButton(label: 'Cancel', onPressed: () {}),
          const SizedBox(height: AppSpacing.xxl),

          Text('Pills', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              Pill(label: 'Verified'),
              Pill(label: 'BG Checked', tone: PillTone.successSolid),
              Pill(label: 'Zero Commission', tone: PillTone.teal),
              Pill(label: 'Ink', tone: PillTone.ink),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Chips', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Wrap(
            spacing: AppSpacing.sm,
            children: [
              AppFilterChip(label: 'Plumbing', selected: true),
              AppFilterChip(label: 'Electrical'),
              AppFilterChip(label: 'Cleaning'),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Fields', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            hint: 'Find a plumber, electrician...',
            icon: Icons.search_rounded,
            variant: AppTextFieldVariant.search,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppTextField(
            label: 'Email',
            hint: 'you@example.com',
            errorText: 'Invalid email',
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Avatars', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const Row(
            children: [
              Avatar(initials: 'MJ', size: AvatarSize.sm),
              SizedBox(width: AppSpacing.md),
              Avatar(initials: 'AW'),
              SizedBox(width: AppSpacing.md),
              Avatar(initials: 'SC', size: AvatarSize.lg),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),

          Text('Cards', style: AppTypography.titleLarge),
          const SizedBox(height: AppSpacing.md),
          const WorkerCard(
            name: 'Marcus Johnson',
            trade: 'Master Plumber',
            initials: 'MJ',
            rating: 4.9,
            reviewCount: 127,
            distance: '1.2 mi',
            price: r'$75 visit fee',
            isVerified: true,
          ),
          const SizedBox(height: AppSpacing.md),
          const AppCard(child: Text('A plain AppCard')),
          const SizedBox(height: AppSpacing.xxxl),
        ],
      ),
    );
  }
}
