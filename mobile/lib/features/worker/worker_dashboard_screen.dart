import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_state.dart';
import 'package:mobile/core/api/dummy_data.dart';

class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  bool _isOnline = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          children: [
            // Status bar spacer is handled by SafeArea, but let's draw the Teal gradient header
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.teal, AppColors.tealDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Profile Avatar
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.22),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 2.5),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'MJ',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      // Name & Trade details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Marcus Johnson',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w800,
                                fontSize: 19,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Master Plumber',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Available Status Toggle Badge
                      GestureDetector(
                        onTap: () => setState(() => _isOnline = !_isOnline),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.0),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: _isOnline ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isOnline ? 'Available' : 'Offline',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Rating Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      '⭐ 4.9 · 127 reviews',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Scrolling Body
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Stats Cards Row
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Row(
                        children: [
                          _buildStatCard('\$1,240', 'This month', AppColors.teal),
                          const SizedBox(width: 10),
                          _buildStatCard('8', 'Jobs done', const Color(0xFF1A1A2E)),
                          const SizedBox(width: 10),
                          _buildStatCard('100%', 'Cash coll.', const Color(0xFF22C55E)),
                        ],
                      ),
                    ),
                    // Today's Jobs List
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                "Today's Jobs",
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                  color: AppColors.lightTextPrimary,
                                ),
                              ),
                              GestureDetector(
                                onTap: () => context.go('/worker/jobs'),
                                child: const Text(
                                  'View all',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.teal,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // Job Card 1 (Confirmed)
                          _buildJobCard(
                            time: '🕘 9:00 AM',
                            title: 'Kitchen sink repair',
                            clientName: 'Jenna Torres',
                            statusLabel: 'Confirmed',
                            statusBg: const Color(0x1F22C55E),
                            statusText: const Color(0xFF15803D),
                            address: '142 Market St',
                            priceText: '\$75 + \$95',
                            onTap: () => context.push('/worker/jobs/detail'),
                          ),
                          const SizedBox(height: 11),
                          // Job Card 2 (Pending)
                          _buildJobCard(
                            time: '🕑 2:00 PM',
                            title: 'Bathroom faucet',
                            clientName: 'Robert Kim',
                            statusLabel: 'Pending',
                            statusBg: const Color(0x1FF59E0B),
                            statusText: const Color(0xFFB45309),
                            address: '88 Pine Ave',
                            priceText: '\$75',
                            onTap: () => context.push('/worker/dashboard/incoming-request'),
                          ),
                        ],
                      ),
                    ),
                    // Weekly Earnings Chart Card
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFEEF1F5)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: const [
                              Text(
                                'Earnings This Week',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.lightTextPrimary,
                                ),
                              ),
                              Text(
                                '\$485 total',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.teal,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Horizontal chart columns (Mon 45, Tue 62, Wed 50, Thu 72, Fri 90(peak), Sat 68, Sun 38)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _buildWeeklyChartCol('Mon', 45, false),
                              _buildWeeklyChartCol('Tue', 62, false),
                              _buildWeeklyChartCol('Wed', 50, false),
                              _buildWeeklyChartCol('Thu', 72, false),
                              _buildWeeklyChartCol('Fri', 90, true), // Peak
                              _buildWeeklyChartCol('Sat', 68, false),
                              _buildWeeklyChartCol('Sun', 38, false),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Job Board Banner
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                      child: GestureDetector(
                        onTap: () => context.go('/worker/job-board'),
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [AppColors.teal.withValues(alpha: 0.1), AppColors.teal.withValues(alpha: 0.04)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(color: AppColors.teal.withValues(alpha: 0.3), width: 1.5),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.teal,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.teal.withValues(alpha: 0.5),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Text('📋', style: TextStyle(fontSize: 21)),
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: const [
                                    Text(
                                      'Job Board',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: Color(0xFF1A1A2E),
                                      ),
                                    ),
                                    Text(
                                      '12 open jobs near you — send offers',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.lightTextSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: const Text(
                                  '12 new',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Quick Actions
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Quick Actions',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: AppColors.lightTextPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            crossAxisSpacing: 11,
                            mainAxisSpacing: 11,
                            childAspectRatio: 2.3,
                            children: [
                              _buildQuickActionCard(context, '📅', 'My Calendar', const Color(0xFFE8F0FF), () => context.push('/worker/profile/calendar')),
                              _buildQuickActionCard(
                                context, 
                                '💬', 
                                'Messages', 
                                const Color(0x1A0097A7), 
                                () => context.go('/worker/inbox'),
                                badgeVal: '2',
                              ),
                              _buildQuickActionCard(context, '⭐', 'My Reviews', const Color(0xFFFFF6DA), () {}),
                              _buildQuickActionCard(context, '⚙️', 'Settings', const Color(0xFFECEFF3), () => context.push('/worker/profile')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String val, String label, Color valueColor) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEEF1F5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              val,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobCard({
    required String time,
    required String title,
    required String clientName,
    required String statusLabel,
    required Color statusBg,
    required Color statusText,
    required String address,
    required String priceText,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEEF1F5)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        time,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.lightTextSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF1A1A2E),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        clientName,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              height: 1,
              color: const Color(0xFFF0F2F5),
              margin: const EdgeInsets.symmetric(vertical: 11),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: const [
                    Text('📍', style: TextStyle(fontSize: 13)),
                    SizedBox(width: 4),
                    Text(
                      '142 Market St',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
                Text(
                  priceText,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.bold,
                    color: AppColors.teal,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyChartCol(String day, double rawHeight, bool isPeak) {
    // Map rawHeight (0..90) into Container height (0..68)
    final barHeight = (rawHeight / 90.0) * 68.0;
    return Column(
      children: [
        Container(
          width: 30,
          height: barHeight,
          decoration: BoxDecoration(
            color: isPeak ? AppColors.teal : AppColors.teal.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(7),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          day,
          style: TextStyle(
            fontSize: 11,
            color: isPeak ? AppColors.teal : AppColors.lightTextTertiary,
            fontWeight: isPeak ? FontWeight.bold : FontWeight.normal,
            fontFamily: 'Inter',
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionCard(BuildContext context, String emoji, String label, Color iconBg, VoidCallback onTap, {String? badgeVal}) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEEF1F5)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(emoji, style: const TextStyle(fontSize: 20)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: AppColors.lightTextPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (badgeVal != null)
            Positioned(
              top: -6,
              right: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(99),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeVal,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Keeping rest of screens inside the same file (same mapping/paths)
class WorkerEarningsDetailScreen extends StatelessWidget {
  const WorkerEarningsDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = DummyData.workerEarningsHistory;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Earnings History', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(20),
        itemCount: history.length,
        itemBuilder: (context, index) {
          final log = history[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE6EAF0)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(log['job'] as String, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text('Client: ${log['client'] as String} · ${log['date'] as String}', style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary)),
                    ],
                  ),
                ),
                Text(
                  '+\$${(log['amount'] as double).toStringAsFixed(0)}',
                  style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.green),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class WorkerServicesScreen extends StatelessWidget {
  const WorkerServicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Services & Pricing', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildItem('General Plumbing Repairs', '\$75 visit fee', 'Fixing faucet leaks, pipe issues, garbage disposals.'),
          _buildItem('Water Heater Replacement', '\$350 flat', 'Uninstalling old water heater and installing a new one.'),
          _buildItem('Drain Snake / Clog Removal', '\$95 flat', 'Using professional machinery to clear clogged lines.'),
          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
              backgroundColor: AppColors.teal,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {},
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add New Service', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(String title, String price, String desc) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
              Text(price, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, color: AppColors.teal)),
            ],
          ),
          const SizedBox(height: 6),
          Text(desc, style: const TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary)),
        ],
      ),
    );
  }
}

class WorkerSubscriptionScreen extends StatelessWidget {
  const WorkerSubscriptionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('My Subscription', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE6EAF0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Pro Plan', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: AppColors.green.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(6)),
                        child: const Text('Active', style: TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.bold, fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: const [
                      Text('\$5.00', style: TextStyle(fontFamily: 'Poppins', fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.teal)),
                      Text(' / month', style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary)),
                    ],
                  ),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  const Text('Payment detail: Stripe checkout subscription.', style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary)),
                  const SizedBox(height: 4),
                  const Text('Next billing date: Aug 12, 2026', style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const Spacer(),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                foregroundColor: Colors.red,
                side: const BorderSide(color: Colors.red),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {},
              child: const Text('Cancel Subscription Plan', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 10),
            const Text('Note: Cancelling blocks profile listing and job board access.', style: TextStyle(fontSize: 11.5, color: AppColors.lightTextTertiary), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class WorkerCalendarScreen extends StatelessWidget {
  const WorkerCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Calendar & Bookings', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        children: [
          // Simulated Month view
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                const Text('July 2026', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                // Calendar Week row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: const [
                    Text('M', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('T', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('W', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('T', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('F', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('S', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                    Text('S', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary)),
                  ],
                ),
                const SizedBox(height: 8),
                // Week numbers
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildDay('6', false),
                    _buildDay('7', false),
                    _buildDay('8', false),
                    _buildDay('9', false),
                    _buildDay('10', false),
                    _buildDay('11', false),
                    _buildDay('12', true), // Today
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Scheduled items list
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                const Text('SCHEDULED TODAY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary, letterSpacing: 0.8)),
                const SizedBox(height: 10),
                _buildScheduleTile('4:00 PM', 'John Doe (Client)', 'Faucet leak repair', '\$95.00'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDay(String num, bool isToday) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isToday ? AppColors.teal : Colors.transparent,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        num,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: isToday ? Colors.white : AppColors.lightTextPrimary,
        ),
      ),
    );
  }

  Widget _buildScheduleTile(String time, String client, String desc, String price) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6EAF0)),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(time, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal)),
              const SizedBox(height: 2),
              Text(client, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(desc, style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary)),
            ],
          ),
          const Spacer(),
          Text(price, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, color: AppColors.teal)),
        ],
      ),
    );
  }
}

class WorkerProfileTabScreen extends ConsumerWidget {
  const WorkerProfileTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Pro Settings', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Worker profile info card
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.teal.withValues(alpha: 0.1),
                    child: const Text('MJ', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, color: AppColors.teal, fontSize: 20)),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Marcus Johnson',
                        style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Master Plumber · SF Bay Area',
                        style: TextStyle(fontSize: 13.5, color: AppColors.lightTextSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Options list
            Container(
              color: Colors.white,
              child: Column(
                children: [
                  _buildMenuItem(context, Icons.calendar_today_rounded, 'My Calendar', () => context.push('/worker/profile/calendar')),
                  _buildMenuItem(context, Icons.payments_outlined, 'Earnings Payouts', () => context.push('/worker/profile/earnings')),
                  _buildMenuItem(context, Icons.engineering_rounded, 'Services & Pricing', () => context.push('/worker/profile/services')),
                  _buildMenuItem(context, Icons.credit_card_rounded, 'Subscription Settings', () => context.push('/worker/profile/subscription')),
                  const Divider(height: 1, color: AppColors.lightBorder, indent: 20, endIndent: 20),
                  _buildMenuItem(
                    context, 
                    Icons.switch_account_rounded, 
                    'Switch to Client Mode', 
                    () {
                      context.go('/client/home');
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

  Widget _buildMenuItem(BuildContext context, IconData icon, String title, VoidCallback onTap, {Color? textColor}) {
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
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.lightTextTertiary),
    );
  }
}
