import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:mobile/core/theme/app_colors.dart';

class ChooseLocationScreen extends StatefulWidget {
  const ChooseLocationScreen({super.key});

  @override
  State<ChooseLocationScreen> createState() => _ChooseLocationScreenState();
}

class _ChooseLocationScreenState extends State<ChooseLocationScreen> {
  late GoogleMapController _mapController;
  LatLng _currentCenter = const LatLng(37.7749, -122.4194); // Default: SF
  String _currentAddress = 'San Francisco, CA';
  String _addressDetails = 'Market St, Financial District';
  bool _isMoving = false;

  // Detect if we are running inside widget tests
  bool get _isTestEnv {
    if (kIsWeb) return false;
    return Platform.environment.containsKey('FLUTTER_TEST');
  }

  void _onCameraMove(CameraPosition position) {
    setState(() {
      _currentCenter = position.target;
      _isMoving = true;
    });
  }

  void _onCameraIdle() {
    setState(() {
      _isMoving = false;
      // Simulate reverse geocoding or address resolution
      if (_currentCenter.latitude == 37.7749 && _currentCenter.longitude == -122.4194) {
        _currentAddress = 'San Francisco, CA';
        _addressDetails = 'Market St, Financial District';
      } else {
        // Mock values derived from movement to show responsiveness
        final latStr = _currentCenter.latitude.toStringAsFixed(4);
        final lngStr = _currentCenter.longitude.toStringAsFixed(4);
        _currentAddress = 'Custom Selected Location';
        _addressDetails = 'Lat: $latStr, Lng: $lngStr';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Google Maps or Test Placeholder
          _isTestEnv
              ? _buildMockMapCanvas()
              : GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: _currentCenter,
                    zoom: 14.0,
                  ),
                  onMapCreated: (controller) => _mapController = controller,
                  onCameraMove: _onCameraMove,
                  onCameraIdle: _onCameraIdle,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                ),

          // 2. Central Pin Overlay
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 36), // Offset pin slightly so its point is at the center
              child: AnimatedTranslate(
                offset: _isMoving ? const Offset(0, -10) : Offset.zero,
                duration: const Duration(milliseconds: 150),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.teal,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.15),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Text(
                        'Pin Location',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.location_on_rounded,
                      color: AppColors.teal,
                      size: 44,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. Search Bar Header
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              height: 54,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEEF1F5)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded, color: AppColors.lightTextPrimary),
                    onPressed: () => context.pop(),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search address or zip code...',
                        hintStyle: TextStyle(color: AppColors.lightTextTertiary),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const Icon(Icons.search_rounded, color: AppColors.lightTextSecondary),
                ],
              ),
            ),
          ),

          // 4. Current Location Button
          Positioned(
            bottom: 194,
            right: 20,
            child: FloatingActionButton(
              mini: true,
              backgroundColor: Colors.white,
              foregroundColor: AppColors.teal,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onPressed: () {
                if (!_isTestEnv) {
                  _mapController.animateCamera(
                    CameraUpdate.newLatLng(const LatLng(37.7749, -122.4194)),
                  );
                }
              },
              child: const Icon(Icons.my_location_rounded),
            ),
          ),

          // 5. Selected Address Details & Confirm
          Positioned(
            bottom: 20,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.teal.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.location_on_rounded, color: AppColors.teal, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _currentAddress,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.bold,
                                fontSize: 15.5,
                                color: AppColors.lightTextPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _addressDetails,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.lightTextSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    key: const Key('confirm_location_button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.teal,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: () {
                      context.pop('$_currentAddress - 94105');
                    },
                    child: const Text(
                      'Confirm Location',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Simulated Map background for widget tests
  Widget _buildMockMapCanvas() {
    return Container(
      color: const Color(0xFFECEFF1),
      child: Stack(
        children: [
          // Grid lines and roads layout mockup
          CustomPaint(
            size: Size.infinite,
            painter: _MockMapPainter(),
          ),
        ],
      ),
    );
  }
}

class _MockMapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..style = PaintingStyle.stroke;

    // Drawing basic road lines
    canvas.drawLine(Offset(0, size.height * 0.3), Offset(size.width, size.height * 0.3), paint);
    canvas.drawLine(Offset(0, size.height * 0.7), Offset(size.width, size.height * 0.7), paint);
    canvas.drawLine(Offset(size.width * 0.4, 0), Offset(size.width * 0.4, size.height), paint);

    // Minor roads
    paint.strokeWidth = 6;
    paint.color = Colors.white70;
    canvas.drawLine(Offset(0, size.height * 0.5), Offset(size.width, size.height * 0.5), paint);
    canvas.drawLine(Offset(size.width * 0.7, 0), Offset(size.width * 0.7, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AnimatedTranslate extends StatelessWidget {
  final Offset offset;
  final Duration duration;
  final Widget child;

  const AnimatedTranslate({
    super.key,
    required this.offset,
    required this.duration,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: duration,
      transform: Matrix4.translationValues(offset.dx, offset.dy, 0),
      child: child,
    );
  }
}
