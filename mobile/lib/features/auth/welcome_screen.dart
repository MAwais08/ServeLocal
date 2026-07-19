import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/primary_button.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          child: Column(
            children: [
              const SizedBox(height: 54),
              // Logo row
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      gradient: const LinearGradient(
                        colors: [AppColors.teal, AppColors.tealDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.teal.withValues(alpha: 0.35),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.home_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    'ServLocal',
                    style: AppTypography.displayLarge.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Local services. Zero commission.',
                style: AppTypography.bodyMedium,
              ),
              // Custom schematic drawing
              Expanded(
                child: Center(
                  child: CustomPaint(
                    size: const Size(240, 220),
                    painter: _WelcomeDrawingPainter(),
                  ),
                ),
              ),
              PrimaryButton(
                label: 'Find a Pro',
                onPressed: () => context.go('/sign-in'),
              ),
              const SizedBox(height: AppSpacing.md),
              SecondaryButton(
                label: "I'm a Service Pro",
                onPressed: () => context.go('/worker/landing'),
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                '🛡 Join 5,000+ verified professionals',
                style: AppTypography.labelSmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeDrawingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double scaleX = size.width / 240.0;
    final double scaleY = size.height / 220.0;

    final paintCircle = Paint()
      ..color = AppColors.teal.withValues(alpha: 0.14)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(Offset(120 * scaleX, 118 * scaleY), 92 * scaleX, paintCircle);

    final paintLine = Paint()
      ..color = AppColors.teal
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // 1. House Outline
    final pathHouse = Path()
      ..moveTo(70 * scaleX, 130 * scaleY)
      ..lineTo(120 * scaleX, 92 * scaleY)
      ..lineTo(170 * scaleX, 130 * scaleY)
      ..lineTo(170 * scaleX, 178 * scaleY)
      ..lineTo(70 * scaleX, 178 * scaleY)
      ..close();
    canvas.drawPath(pathHouse, paintLine);

    // 2. Door
    final pathDoor = Path()
      ..moveTo(104 * scaleX, 178 * scaleY)
      ..lineTo(104 * scaleX, 150 * scaleY)
      ..lineTo(136 * scaleX, 150 * scaleY)
      ..lineTo(136 * scaleX, 178 * scaleY);
    canvas.drawPath(pathDoor, paintLine);

    // 3. Chimney/top line
    canvas.drawLine(Offset(120 * scaleX, 92 * scaleY), Offset(120 * scaleX, 70 * scaleY), paintLine);

    // 4. Window
    final pathWindow = Path()
      ..moveTo(152 * scaleX, 116 * scaleY)
      ..lineTo(152 * scaleX, 100 * scaleY)
      ..lineTo(168 * scaleX, 100 * scaleY)
      ..lineTo(168 * scaleX, 116 * scaleY)
      ..close();
    canvas.drawPath(pathWindow, paintLine);

    // 5. Left tool circle
    final paintToolCircle = Paint()
      ..color = AppColors.teal
      ..strokeWidth = 3.4
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset(48 * scaleX, 86 * scaleY), 13 * scaleX, paintToolCircle);

    // 6. Left tool line
    canvas.drawLine(Offset(48 * scaleX, 99 * scaleY), Offset(48 * scaleX, 120 * scaleY), paintLine);

    // 7. Right tool mark 1
    canvas.drawLine(Offset(180 * scaleX, 74 * scaleY), Offset(206 * scaleX, 100 * scaleY), paintLine);
    canvas.drawLine(Offset(196 * scaleX, 64 * scaleY), Offset(172 * scaleX, 88 * scaleY), paintLine);

    // 8. Right tool mark 2 (secondary, dimmed)
    final paintToolSecondary = Paint()
      ..color = AppColors.teal.withValues(alpha: 0.5)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(198 * scaleX, 150 * scaleY), Offset(214 * scaleX, 166 * scaleY), paintToolSecondary);
    canvas.drawLine(Offset(206 * scaleX, 142 * scaleY), Offset(182 * scaleX, 166 * scaleY), paintToolSecondary);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
