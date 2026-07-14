import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26.0),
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
                          color: AppColors.teal.withOpacity(0.35),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: const Icon(Icons.home_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'ServLocal',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Local services. Zero commission.',
                style: TextStyle(
                  fontSize: 15,
                  color: AppColors.lightTextSecondary,
                ),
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
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: AppColors.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 2,
                  shadowColor: AppColors.teal.withOpacity(0.4),
                ),
                onPressed: () => context.go('/sign-in'),
                child: const Text(
                  'Find a Pro',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  foregroundColor: AppColors.teal,
                  side: const BorderSide(color: AppColors.teal, width: 1.6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => context.go('/worker/landing'),
                child: const Text(
                  "I'm a Service Pro",
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Text(
                    '🛡 Join 5,000+ verified professionals',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.lightTextTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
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
    // Standard drawing parameters matching the mockup SVG
    final double scaleX = size.width / 240.0;
    final double scaleY = size.height / 220.0;

    final paintCircle = Paint()
      ..color = AppColors.teal.withOpacity(0.14)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Background circle: cx=120, cy=118, r=92
    canvas.drawCircle(Offset(120 * scaleX, 118 * scaleY), 92 * scaleX, paintCircle);

    final paintLine = Paint()
      ..color = AppColors.teal
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // 1. House Outline: M70 130 L120 92 L170 130 V178 H70 Z
    final pathHouse = Path()
      ..moveTo(70 * scaleX, 130 * scaleY)
      ..lineTo(120 * scaleX, 92 * scaleY)
      ..lineTo(170 * scaleX, 130 * scaleY)
      ..lineTo(170 * scaleX, 178 * scaleY)
      ..lineTo(70 * scaleX, 178 * scaleY)
      ..close();
    canvas.drawPath(pathHouse, paintLine);

    // 2. Door: M104 178 V150 H136 V178
    final pathDoor = Path()
      ..moveTo(104 * scaleX, 178 * scaleY)
      ..lineTo(104 * scaleX, 150 * scaleY)
      ..lineTo(136 * scaleX, 150 * scaleY)
      ..lineTo(136 * scaleX, 178 * scaleY);
    canvas.drawPath(pathDoor, paintLine);

    // 3. Chimney/top line: M120 92 V70
    canvas.drawLine(Offset(120 * scaleX, 92 * scaleY), Offset(120 * scaleX, 70 * scaleY), paintLine);

    // 4. Window: M152 116 V100 H168 V116 Z
    final pathWindow = Path()
      ..moveTo(152 * scaleX, 116 * scaleY)
      ..lineTo(152 * scaleX, 100 * scaleY)
      ..lineTo(168 * scaleX, 100 * scaleY)
      ..lineTo(168 * scaleX, 116 * scaleY)
      ..close();
    canvas.drawPath(pathWindow, paintLine);

    // 5. Left tool circle: cx=48, cy=86, r=13
    final paintToolCircle = Paint()
      ..color = AppColors.teal
      ..strokeWidth = 3.4
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(Offset(48 * scaleX, 86 * scaleY), 13 * scaleX, paintToolCircle);

    // 6. Left tool line: M48 99 L48 120
    canvas.drawLine(Offset(48 * scaleX, 99 * scaleY), Offset(48 * scaleX, 120 * scaleY), paintLine);

    // 7. Right tool mark 1: M180 74 L206 100 and M196 64 L172 88
    canvas.drawLine(Offset(180 * scaleX, 74 * scaleY), Offset(206 * scaleX, 100 * scaleY), paintLine);
    canvas.drawLine(Offset(196 * scaleX, 64 * scaleY), Offset(172 * scaleX, 88 * scaleY), paintLine);

    // 8. Right tool mark 2 (Secondary color): M198 150 L214 166 and M206 142 L182 166
    final paintToolSecondary = Paint()
      ..color = AppColors.teal.withOpacity(0.5)
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(198 * scaleX, 150 * scaleY), Offset(214 * scaleX, 166 * scaleY), paintToolSecondary);
    canvas.drawLine(Offset(206 * scaleX, 142 * scaleY), Offset(182 * scaleX, 166 * scaleY), paintToolSecondary);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
