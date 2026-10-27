import 'package:flutter/material.dart';
import '../services/location_service.dart';
import '../theme.dart';
import 'common.dart';
import 'sl_text_field.dart';

/// Displays the sleek location bottom sheet modal.
void showLocationModalSheet(
  BuildContext context, {
  required String initialLocation,
  required ValueChanged<String> onSelected,
}) {
  showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _LocationModalSheet(
      initialLocation: initialLocation,
      onSelected: (newLoc) {
        onSelected(newLoc);
        Navigator.pop(ctx);
      },
    ),
  );
}

/// Ultra-modern, interactive location card with 1-tap GPS auto-detection,
/// location status badge, and sleek bottom sheet modal.
class SLLocationCard extends StatefulWidget {
  const SLLocationCard({
    super.key,
    required this.location,
    required this.onChanged,
    this.title = 'Your Service Location',
    this.subtitle = 'Used to calculate distance to local service pros',
  });

  final String location;
  final ValueChanged<String> onChanged;
  final String title;
  final String subtitle;

  @override
  State<SLLocationCard> createState() => _SLLocationCardState();
}

class _SLLocationCardState extends State<SLLocationCard> {
  bool _detectingGps = false;

  Future<void> _detectGps() async {
    setState(() => _detectingGps = true);
    try {
      final loc = await LocationService.getCurrentLocation();
      if (loc != null && loc.isNotEmpty && mounted) {
        widget.onChanged(loc);
        slSnack(context, 'Location set to $loc', icon: Icons.near_me_rounded);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _detectingGps = false);
    }
  }

  void _openLocationModal() {
    showLocationModalSheet(
      context,
      initialLocation: widget.location,
      onSelected: widget.onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayLoc = widget.location.trim().isEmpty ? 'Select location…' : widget.location.trim();
    final hasLoc = widget.location.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C082C34),
            blurRadius: 16,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.title, style: SL.sora(15, spacing: -.2)),
                    const SizedBox(height: 3),
                    Text(widget.subtitle, style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
              if (hasLoc)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: SL.green.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(color: SL.green, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text('Active', style: SL.manrope(11, weight: FontWeight.w800, color: SL.greenDark)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // Interactive Location Surface Tile
          GestureDetector(
            onTap: _openLocationModal,
            behavior: HitTestBehavior.opaque,
            child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SL.bgSubtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: hasLoc ? SL.teal.withValues(alpha: .3) : SL.border, width: 1.2),
            ),
            child: Row(
              children: [
                // Glowing Location Pin Badge
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: SL.teal.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.place_rounded, size: 22, color: SL.teal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayLoc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.manrope(14,
                            weight: hasLoc ? FontWeight.w800 : FontWeight.w500,
                            color: hasLoc ? SL.ink : SL.hint),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasLoc ? 'Tap GPS or Edit to change' : 'Tap to set address',
                        style: SL.manrope(11.5, color: SL.hint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Quick 1-Tap GPS Button
                GestureDetector(
                  onTap: _detectingGps ? null : _detectGps,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: SL.teal.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _detectingGps
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: SL.teal),
                          )
                        : const Row(
                            children: [
                              Icon(Icons.my_location_rounded, size: 15, color: SL.teal),
                              SizedBox(width: 4),
                              Text('GPS', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: SL.teal)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(width: 6),
                // Edit Button
                GestureDetector(
                  onTap: _openLocationModal,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: SL.border),
                    ),
                    child: const Icon(Icons.edit_location_alt_rounded, size: 16, color: SL.label),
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
}

/// Ultra-sleek Location Bottom Sheet Modal
class _LocationModalSheet extends StatefulWidget {
  const _LocationModalSheet({required this.initialLocation, required this.onSelected});
  final String initialLocation;
  final ValueChanged<String> onSelected;

  @override
  State<_LocationModalSheet> createState() => _LocationModalSheetState();
}

class _LocationModalSheetState extends State<_LocationModalSheet> {
  late final TextEditingController _controller = TextEditingController(text: widget.initialLocation);
  bool _fetchingGps = false;

  static const _popularCities = [
    'San Francisco, CA',
    'New York, NY',
    'Austin, TX',
    'Chicago, IL',
    'Los Angeles, CA',
    'Dallas, TX',
  ];

  Future<void> _useGps() async {
    setState(() => _fetchingGps = true);
    try {
      final loc = await LocationService.getCurrentLocation();
      if (loc != null && loc.isNotEmpty && mounted) {
        _controller.text = loc;
        widget.onSelected(loc);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _fetchingGps = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(22, 12, 22, MediaQuery.paddingOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5DA),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: SL.teal.withValues(alpha: .1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.near_me_rounded, size: 20, color: SL.teal),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Select Location', style: SL.sora(17, spacing: -.2)),
                    Text('Find local service pros near you', style: SL.manrope(12, color: SL.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Featured 1-Tap GPS Banner Button
          GestureDetector(
            onTap: _fetchingGps ? null : _useGps,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    SL.teal.withValues(alpha: .12),
                    SL.tealMint.withValues(alpha: .08),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: SL.teal.withValues(alpha: .25)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
                    child: _fetchingGps
                        ? const Padding(
                            padding: EdgeInsets.all(9),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.my_location_rounded, size: 18, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Use Current Location (GPS)',
                            style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.tealDark)),
                        Text('Auto-detect address with 1-tap high precision',
                            style: SL.manrope(11.5, color: SL.body)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: SL.teal),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SLFieldLabel('Or type address / city manually'),
          SLTextField(
            controller: _controller,
            icon: Icons.search_rounded,
            hint: 'City, Neighborhood, or ZIP code',
            textCapitalization: TextCapitalization.words,
            suffix: _controller.text.isNotEmpty
                ? GestureDetector(
                    onTap: () => setState(() => _controller.clear()),
                    child: const Icon(Icons.close_rounded, size: 18, color: SL.hint),
                  )
                : null,
          ),
          const SizedBox(height: 16),
          Text('Popular Locations', style: SL.manrope(12, weight: FontWeight.w700, color: SL.hint)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final city in _popularCities)
                GestureDetector(
                  onTap: () {
                    _controller.text = city;
                    widget.onSelected(city);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: SL.bgSubtle,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: SL.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.place_outlined, size: 13, color: SL.hint),
                        const SizedBox(width: 4),
                        Text(city, style: SL.manrope(12, weight: FontWeight.w700, color: SL.label)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          SLPrimaryButton(
            'Confirm Location',
            onTap: () => widget.onSelected(_controller.text.trim()),
          ),
        ],
      ),
    );
  }
}
