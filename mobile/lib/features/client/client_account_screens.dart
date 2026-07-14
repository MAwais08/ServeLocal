import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/core/api/dummy_data.dart';

class ClientAccountScreen extends ConsumerWidget {
  const ClientAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'Account',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile Card
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.teal.withOpacity(0.1),
                    child: const Text(
                      'JT',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.bold,
                        color: AppColors.teal,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Jenna Torres',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'jenna.torres@email.com',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Menu options
            Container(
              color: Colors.white,
              child: Column(
                children: [
                  _buildMenuItem(
                    context,
                    Icons.calendar_today_rounded,
                    'My Bookings',
                    () => context.push('/client/account/bookings'),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.favorite_border_rounded,
                    'Favourites',
                    () => context.push('/client/account/favourites'),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.notifications_none_rounded,
                    'Notifications',
                    () => context.push('/client/account/notifications'),
                  ),
                  _buildMenuItem(
                    context,
                    Icons.help_outline_rounded,
                    'Help & Support',
                    () => context.push('/client/account/help'),
                  ),
                  const Divider(
                    height: 1,
                    color: AppColors.lightBorder,
                    indent: 20,
                    endIndent: 20,
                  ),
                  _buildMenuItem(
                    context,
                    Icons.switch_account_rounded,
                    'Switch to Worker Mode',
                    () {
                      // Navigate to worker onboarding/registration landing
                      context.go('/worker/landing');
                    },
                    textColor: AppColors.teal,
                  ),
                  _buildMenuItem(
                    context,
                    Icons.logout_rounded,
                    'Log Out',
                    () async {
                      await ref.read(authNotifierProvider.notifier).signOut();
                      if (context.mounted) context.go('/welcome');
                    },
                    textColor: Colors.red,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    IconData icon,
    String title,
    VoidCallback onTap, {
    Color? textColor,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: textColor ?? AppColors.lightTextSecondary),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: textColor ?? AppColors.lightTextPrimary,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.lightTextTertiary,
      ),
    );
  }
}

class ClientMyBookingsScreen extends StatelessWidget {
  const ClientMyBookingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bookings = DummyData.clientBookings;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          title: const Text(
            'My Bookings',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          backgroundColor: Colors.white,
          elevation: 0.5,
          bottom: const TabBar(
            labelColor: AppColors.teal,
            unselectedLabelColor: AppColors.lightTextSecondary,
            indicatorColor: AppColors.teal,
            labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            tabs: [
              Tab(text: 'Active'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildBookingsList(
              context,
              bookings.where((b) => b.status == 'active').toList(),
            ),
            _buildBookingsList(
              context,
              bookings.where((b) => b.status == 'completed').toList(),
            ),
            _buildBookingsList(
              context,
              bookings.where((b) => b.status == 'cancelled').toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingsList(BuildContext context, List<DummyBooking> list) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(
              Icons.calendar_today_rounded,
              size: 48,
              color: AppColors.lightTextTertiary,
            ),
            SizedBox(height: 12),
            Text(
              'No bookings found',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final b = list[index];
        return GestureDetector(
          onTap: () =>
              context.push('/client/account/bookings/detail', extra: b),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6EAF0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: b.gradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        b.initials,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.workerName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                            ),
                          ),
                          Text(
                            b.trade,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: b.status == 'active'
                            ? AppColors.teal.withOpacity(0.08)
                            : const Color(0xFFEEF1F5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        b.status == 'active'
                            ? 'Active'
                            : (b.status == 'completed'
                                  ? 'Completed'
                                  : 'Cancelled'),
                        style: TextStyle(
                          color: b.status == 'active'
                              ? AppColors.teal
                              : AppColors.lightTextSecondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: AppColors.lightBorder),
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 14,
                      color: AppColors.lightTextTertiary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${b.date} · ${b.time}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '\$${b.amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ClientBookingDetailScreen extends StatelessWidget {
  const ClientBookingDetailScreen({super.key, this.booking});
  final DummyBooking? booking;

  @override
  Widget build(BuildContext context) {
    final b = booking ?? DummyData.clientBookings[0];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text(
          'Booking ${b.id}',
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status tracker
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE6EAF0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Booking Tracker',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildTrackerStep(
                    'Confirmed',
                    'Service pro has scheduled this slot.',
                    b.progressStep >= 1,
                    true,
                  ),
                  _buildTrackerStep(
                    'Pro on the Way',
                    'Pro is heading to California St.',
                    b.progressStep >= 2,
                    b.progressStep >= 1,
                  ),
                  _buildTrackerStep(
                    'In Progress',
                    'Job is being worked on.',
                    b.progressStep >= 3,
                    b.progressStep >= 2,
                  ),
                  _buildTrackerStep(
                    'Completed',
                    'Paid in Cash direct to Pro.',
                    b.progressStep >= 4,
                    b.progressStep >= 3,
                    isLast: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Worker Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE6EAF0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: b.gradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      b.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.workerName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          b.trade,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: AppColors.teal,
                    ),
                    onPressed: () => context.push('/client/inbox/chat'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Details Card
            Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE6EAF0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Job Summary',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSummaryInfo('Date & Time', '${b.date} at ${b.time}'),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildSummaryInfo('Address', b.address),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildSummaryInfo('Job Details', b.jobDetails),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildSummaryInfo(
                    'Payment Estimate',
                    '\$${b.amount.toStringAsFixed(0)} (Cash directly to pro)',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Action button (cancel)
            if (b.status == 'active')
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Cancel Booking'),
                      content: const Text(
                        'Are you sure you want to cancel this booking request?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('No, Keep'),
                        ),
                        TextButton(
                          onPressed: () {
                            b.status = 'cancelled';
                            Navigator.pop(context);
                            context.pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Booking cancelled successfully.',
                                ),
                              ),
                            );
                          },
                          child: const Text(
                            'Yes, Cancel',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                },
                child: const Text(
                  'Cancel Booking Request',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackerStep(
    String title,
    String desc,
    bool isCompleted,
    bool isLineActive, {
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isCompleted ? AppColors.teal : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isCompleted ? AppColors.teal : const Color(0xFFDCDFE5),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: isCompleted
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 14,
                    )
                  : null,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 38,
                color: isLineActive ? AppColors.teal : const Color(0xFFEEF1F5),
              ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: isCompleted
                      ? AppColors.lightTextPrimary
                      : AppColors.lightTextTertiary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.lightTextTertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
            color: AppColors.lightTextPrimary,
          ),
        ),
      ],
    );
  }
}

class ClientFavouritesScreen extends StatelessWidget {
  const ClientFavouritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final workers = DummyData.workers; // Show existing list

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'Favourite Workers',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: workers.length,
        itemBuilder: (context, index) {
          final w = workers[index];
          return GestureDetector(
            onTap: () => context.push('/client/explore/worker-profile'),
            child: Container(
              margin: const EdgeInsets.only(bottom: 14),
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
                      gradient: w.gradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      w.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          w.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          w.trade,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFF59E0B),
                    size: 16,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${w.rating}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class ClientNotificationsScreen extends StatelessWidget {
  const ClientNotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notifs = DummyData.clientNotifications;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: notifs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 48,
                    color: AppColors.lightTextTertiary,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'No new notifications',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 10),
              itemCount: notifs.length,
              itemBuilder: (context, index) {
                final n = notifs[index];
                return Container(
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 2),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8F0FF),
                      child: Icon(
                        Icons.notifications_active_outlined,
                        color: AppColors.teal,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      n.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 2),
                        Text(
                          n.body,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n.time,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.lightTextTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class ClientHelpScreen extends StatelessWidget {
  const ClientHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, String>> faqs = [
      {
        'q': 'How do I pay the service professional?',
        'a':
            'ServLocal is a cash-first and zero-commission platform. You pay the professional directly in cash (or agreed direct transfer like Venmo/Zelle) after the job is completed. We never take any transaction cut.',
      },
      {
        'q': 'Are the professionals on ServLocal verified?',
        'a':
            'Yes, all professionals are required to submit identity and professional verification documents before getting active listings on the platform. Admins manually review these submissions.',
      },
      {
        'q': 'What if I need to cancel my booking?',
        'a':
            'You can cancel a booking request for free from your active bookings list before the pro starts travelling. Please coordinate directly with the pro via chat if plans change.',
      },
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text(
          'Help & Support',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: faqs.length,
        itemBuilder: (context, index) {
          final faq = faqs[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE6EAF0)),
            ),
            child: ExpansionTile(
              title: Text(
                faq['q']!,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    faq['a']!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.lightTextSecondary,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
