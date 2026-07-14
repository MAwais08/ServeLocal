import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/api/dummy_data.dart';

class ClientBookingDateTimeScreen extends StatefulWidget {
  const ClientBookingDateTimeScreen({super.key});

  @override
  State<ClientBookingDateTimeScreen> createState() => _ClientBookingDateTimeScreenState();
}

class _ClientBookingDateTimeScreenState extends State<ClientBookingDateTimeScreen> {
  int _selectedDateIndex = 0;
  String _selectedTimeSlot = '2:30 PM';

  final List<Map<String, String>> _dates = [
    {'day': 'Mon', 'num': '13', 'month': 'Jul'},
    {'day': 'Tue', 'num': '14', 'month': 'Jul'},
    {'day': 'Wed', 'num': '15', 'month': 'Jul'},
    {'day': 'Thu', 'num': '16', 'month': 'Jul'},
    {'day': 'Fri', 'num': '17', 'month': 'Jul'},
    {'day': 'Sat', 'num': '18', 'month': 'Jul'},
    {'day': 'Sun', 'num': '19', 'month': 'Jul'},
  ];

  final List<String> _slots = [
    '9:00 AM',
    '10:30 AM',
    '12:00 PM',
    '1:30 PM',
    '2:30 PM',
    '4:00 PM',
    '5:30 PM',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Select Date & Time', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select Date',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 12),
                  // Horizontal Date Picker
                  SizedBox(
                    height: 84,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _dates.length,
                      itemBuilder: (context, index) {
                        final date = _dates[index];
                        final isSel = _selectedDateIndex == index;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedDateIndex = index),
                          child: Container(
                            width: 62,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: isSel ? AppColors.teal : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: isSel ? AppColors.teal : const Color(0xFFEEF1F5)),
                              boxShadow: [
                                if (isSel)
                                  BoxShadow(
                                    color: AppColors.teal.withValues(alpha: 0.2),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                              ],
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  date['day']!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isSel ? Colors.white70 : AppColors.lightTextTertiary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  date['num']!,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: isSel ? Colors.white : AppColors.lightTextPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 26),
                  const Text(
                    'Available Time Slots',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 12),
                  // Slots Wrap
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: _slots.map((slot) {
                      final isSel = _selectedTimeSlot == slot;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedTimeSlot = slot),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: isSel ? AppColors.teal : Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isSel ? AppColors.teal : const Color(0xFFEEF1F5)),
                          ),
                          child: Text(
                            slot,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isSel ? Colors.white : AppColors.lightTextSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          // Continue Button
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.lightBorder, width: 1)),
            ),
            padding: const EdgeInsets.all(20),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: AppColors.teal,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                final dateStr = '${_dates[_selectedDateIndex]['day']}, ${_dates[_selectedDateIndex]['month']} ${_dates[_selectedDateIndex]['num']}';
                context.push('/client/explore/worker-profile/booking-details', extra: {
                  'date': dateStr,
                  'time': _selectedTimeSlot,
                });
              },
              child: const Text(
                'Continue',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ClientBookingDetailsScreen extends StatefulWidget {
  const ClientBookingDetailsScreen({super.key, this.bookingData});
  final Map<String, dynamic>? bookingData;

  @override
  State<ClientBookingDetailsScreen> createState() => _ClientBookingDetailsScreenState();
}

class _ClientBookingDetailsScreenState extends State<ClientBookingDetailsScreen> {
  final _detailsController = TextEditingController();
  bool _attachedPhoto = false;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Job Details', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Describe the problem',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Provide details on what needs to be fixed so the pro can bring the right tools.',
                    style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                  ),
                  const SizedBox(height: 12),
                  // Text Area
                  TextField(
                    controller: _detailsController,
                    maxLines: 6,
                    decoration: InputDecoration(
                      hintText: 'e.g. Toilet is constantly running after flushing, causing water leak. Need gasket replaced...',
                      hintStyle: const TextStyle(color: AppColors.lightTextTertiary, fontSize: 14),
                      fillColor: Colors.white,
                      filled: true,
                      contentPadding: const EdgeInsets.all(16),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: Color(0xFFE6EAF0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.teal),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Attach Photos (Optional)',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 12),
                  // Attachment Box
                  GestureDetector(
                    onTap: () {
                      setState(() => _attachedPhoto = true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Mock photo attached successfully.'), duration: Duration(seconds: 1)),
                      );
                    },
                    child: Container(
                      width: double.infinity,
                      height: 110,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.teal.withValues(alpha: 0.3), style: BorderStyle.values[1], width: 1.5),
                      ),
                      child: _attachedPhoto
                          ? Stack(
                              children: [
                                Positioned.fill(
                                  child: Container(
                                    margin: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.teal.withValues(alpha: 0.05),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: const [
                                        Icon(Icons.check_circle_outline_rounded, color: AppColors.green, size: 24),
                                        SizedBox(width: 8),
                                        Text('1 Photo Attached', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary)),
                                      ],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: GestureDetector(
                                    onTap: () => setState(() => _attachedPhoto = false),
                                    child: const CircleAvatar(
                                      radius: 12,
                                      backgroundColor: Colors.red,
                                      child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: const [
                                Icon(Icons.add_a_photo_outlined, color: AppColors.teal, size: 30),
                                SizedBox(height: 6),
                                Text(
                                  'Upload reference image',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.teal),
                                ),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Continue Button
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.lightBorder, width: 1)),
            ),
            padding: const EdgeInsets.all(20),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: AppColors.teal,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                final fullData = Map<String, dynamic>.from(widget.bookingData ?? {});
                fullData['details'] = _detailsController.text.isNotEmpty
                    ? _detailsController.text
                    : 'Leaking bathroom tub / sink pipe repair needed.';
                context.push('/client/explore/worker-profile/booking-confirm', extra: fullData);
              },
              child: const Text(
                'Continue',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ClientBookingConfirmScreen extends StatefulWidget {
  const ClientBookingConfirmScreen({super.key, this.bookingData});
  final Map<String, dynamic>? bookingData;

  @override
  State<ClientBookingConfirmScreen> createState() => _ClientBookingConfirmScreenState();
}

class _ClientBookingConfirmScreenState extends State<ClientBookingConfirmScreen> {
  bool _isCash = true;

  @override
  Widget build(BuildContext context) {
    final worker = DummyData.workers[0]; // Marcus Johnson
    final date = widget.bookingData?['date'] ?? 'Mon, Jul 13';
    final time = widget.bookingData?['time'] ?? '2:30 PM';
    final details = widget.bookingData?['details'] ?? 'Bathroom faucet repairs.';

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Confirm Booking', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Worker details card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE6EAF0)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: worker.gradient,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            worker.initials,
                            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 18),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              worker.name,
                              style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                            Text(
                              worker.trade,
                              style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Booking summary card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE6EAF0)),
                    ),
                    child: Column(
                      children: [
                        _buildSummaryRow(Icons.calendar_today_rounded, 'Date', date),
                        const Divider(height: 24, color: AppColors.lightBorder),
                        _buildSummaryRow(Icons.access_time_rounded, 'Time', time),
                        const Divider(height: 24, color: AppColors.lightBorder),
                        _buildSummaryRow(Icons.location_on_outlined, 'Address', '244 California St, San Francisco'),
                        const Divider(height: 24, color: AppColors.lightBorder),
                        _buildSummaryRow(Icons.description_outlined, 'Details', details, maxLines: 1),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Payment method card
                  const Text(
                    'Payment Method',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Zero commission. You pay the professional directly.',
                    style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                  ),
                  const SizedBox(height: 12),
                  // Cash option (cash first constraint!)
                  GestureDetector(
                    onTap: () => setState(() => _isCash = true),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _isCash ? AppColors.teal.withValues(alpha: 0.04) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _isCash ? AppColors.teal : const Color(0xFFE6EAF0), width: 1.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.payments_outlined, color: AppColors.teal, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: const [
                                Text('Cash Payment (Recommended)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                Text('Pay directly to the worker after completion.', style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary)),
                              ],
                            ),
                          ),
                          Icon(_isCash ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: AppColors.teal),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Price confirmation and Book Button
          Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: AppColors.lightBorder, width: 1)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Total Price Estimate', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    Text('\$${worker.price.toStringAsFixed(0)} flat', style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.teal)),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: AppColors.teal,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    // Add booking to list
                    DummyData.clientBookings.insert(
                      0,
                      DummyBooking(
                        id: 'B-85${10 + DummyData.clientBookings.length}',
                        workerName: worker.name,
                        trade: worker.trade,
                        initials: worker.initials,
                        gradient: worker.gradient,
                        date: date,
                        time: time,
                        status: 'active',
                        amount: worker.price,
                        address: '244 California St, San Francisco, CA',
                        jobDetails: details,
                        progressStep: 1,
                      ),
                    );
                    context.push('/client/explore/worker-profile/booking-success');
                  },
                  child: const Text(
                    'Confirm Booking',
                    style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(IconData icon, String label, String value, {int maxLines = 2}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.lightTextSecondary, size: 20),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.lightTextTertiary, fontWeight: FontWeight.w500)),
            const SizedBox(height: 2),
            SizedBox(
              width: 280,
              child: Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.lightTextPrimary),
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ClientBookingSuccessScreen extends StatelessWidget {
  const ClientBookingSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),
              // Checked animation
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.green.withValues(alpha: 0.3), width: 2),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.check_rounded, color: AppColors.green, size: 48),
              ),
              const SizedBox(height: 26),
              const Text(
                'Booking Confirmed ✓',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Your service professional has been notified. They will update you once on the way.',
                style: TextStyle(
                  fontSize: 14.5,
                  color: AppColors.lightTextSecondary,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: AppColors.teal,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () {
                  // Go to my bookings tab
                  context.go('/client/account/bookings');
                },
                child: const Text(
                  'Track Booking',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: () => context.go('/client/home'),
                child: const Text(
                  'Back to Home',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.teal,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
