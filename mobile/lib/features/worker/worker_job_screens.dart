import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/api/dummy_data.dart';

class WorkerIncomingRequestScreen extends StatelessWidget {
  const WorkerIncomingRequestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final req = DummyData.workerIncomingRequest;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 28),
                onPressed: () => context.pop(),
              ),
              const SizedBox(height: 10),
              Center(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(99)),
                      child: const Text('INCOMING REQUEST', style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.bold, fontSize: 11, letterSpacing: 0.8)),
                    ),
                    const SizedBox(height: 20),
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.teal.withValues(alpha: 0.1),
                      child: Text(req['avatar'] as String, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal, fontSize: 24)),
                    ),
                    const SizedBox(height: 14),
                    Text(req['clientName'] as String, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 20)),
                    Text(req['location'] as String, style: const TextStyle(fontSize: 13.5, color: AppColors.lightTextSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              const Text('REQUESTED SERVICE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary, letterSpacing: 0.8)),
              const SizedBox(height: 6),
              Text(req['service'] as String, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              const Text('CLIENT MESSAGE', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary, letterSpacing: 0.8)),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: const Color(0xFFF8FAFC), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE6EAF0))),
                child: Text(req['message'] as String, style: const TextStyle(fontSize: 13.5, color: AppColors.lightTextSecondary, height: 1.45)),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Proposed Payment', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  Text('\$${(req['proposedPrice'] as double).toStringAsFixed(0)}', style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontSize: 24, color: AppColors.teal)),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        context.pop();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request declined.')));
                      },
                      child: const Text('Decline Request', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: AppColors.teal,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        // Accept request -> add to active bookings
                        DummyData.workerBookings.insert(
                          0,
                          DummyBooking(
                            id: 'B-10${20 + DummyData.workerBookings.length}',
                            workerName: req['clientName'] as String,
                            trade: 'Client',
                            initials: req['avatar'] as String,
                            gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF334155)]),
                            date: 'Today, Jul 12',
                            time: '5:30 PM',
                            status: 'active',
                            amount: req['proposedPrice'] as double,
                            address: 'California St, San Francisco, CA',
                            jobDetails: req['service'] as String,
                          ),
                        );
                        context.pop();
                        context.go('/worker/jobs');
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request accepted successfully!')));
                      },
                      child: const Text('Accept Request', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class WorkerJobBoardScreen extends StatelessWidget {
  const WorkerJobBoardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final jobs = DummyData.workerJobBoard;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Job Board', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: jobs.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.list_alt_rounded, size: 48, color: AppColors.lightTextTertiary),
                  SizedBox(height: 12),
                  Text('No jobs available right now', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextSecondary)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: jobs.length,
              itemBuilder: (context, index) {
                final job = jobs[index];
                return Container(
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: AppColors.teal.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(6)),
                            child: Text(job.category, style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.bold, fontSize: 11)),
                          ),
                          Text(job.date, style: const TextStyle(fontSize: 11, color: AppColors.lightTextTertiary)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(job.title, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(job.description, style: const TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary), maxLines: 2, overflow: TextOverflow.ellipsis),
                      const Divider(height: 24, color: AppColors.lightBorder),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Budget Estimate', style: TextStyle(fontSize: 11, color: AppColors.lightTextTertiary)),
                              Text('\$${job.budget.toStringAsFixed(0)}', style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.teal)),
                            ],
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.teal,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () => context.push('/worker/job-board/send-offer', extra: job),
                            child: const Text('Send Offer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class WorkerSendOfferScreen extends StatefulWidget {
  const WorkerSendOfferScreen({super.key, this.jobPost});
  final DummyJobPost? jobPost;

  @override
  State<WorkerSendOfferScreen> createState() => _WorkerSendOfferScreenState();
}

class _WorkerSendOfferScreenState extends State<WorkerSendOfferScreen> {
  final _priceController = TextEditingController();
  final _messageController = TextEditingController();

  @override
  void dispose() {
    _priceController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.jobPost ?? DummyData.workerJobBoard[0];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Send Offer', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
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
                  const Text('Job Post Details', style: TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE6EAF0))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(job.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(job.description, style: const TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('Your Bid Price (USD)', style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      prefixText: '\$ ',
                      hintText: job.budget.toStringAsFixed(0),
                      fillColor: Colors.white,
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Introduce yourself & proposal details', style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _messageController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Hi, I can come over this afternoon to fix your pipe. Experience in emergency repiping. Price includes visit and labor.',
                      fillColor: Colors.white,
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Submit Button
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
                context.pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Offer sent to client for \$${_priceController.text.isNotEmpty ? _priceController.text : job.budget.toStringAsFixed(0)}!')),
                );
              },
              child: const Text('Send Bid Offer', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

class WorkerJobsScreen extends StatelessWidget {
  const WorkerJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final list = DummyData.workerBookings;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          title: const Text('My Jobs', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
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
            _buildJobsList(context, list.where((b) => b.status == 'active').toList()),
            _buildJobsList(context, list.where((b) => b.status == 'completed').toList()),
            _buildJobsList(context, list.where((b) => b.status == 'cancelled').toList()),
          ],
        ),
      ),
    );
  }

  Widget _buildJobsList(BuildContext context, List<DummyBooking> list) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.work_outline_rounded, size: 48, color: AppColors.lightTextTertiary),
            SizedBox(height: 12),
            Text('No jobs logged', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextSecondary)),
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
          onTap: () => context.push('/worker/jobs/detail', extra: b),
          child: Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE6EAF0))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.teal.withValues(alpha: 0.08),
                      child: Text(b.initials, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.workerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                          Text(b.jobDetails, style: const TextStyle(fontSize: 12.5, color: AppColors.lightTextSecondary), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    Text('\$${b.amount.toStringAsFixed(0)}', style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, color: AppColors.teal, fontSize: 14.5)),
                  ],
                ),
                const Divider(height: 20, color: AppColors.lightBorder),
                Row(
                  children: [
                    const Icon(Icons.calendar_today_rounded, size: 13, color: AppColors.lightTextTertiary),
                    const SizedBox(width: 6),
                    Text('${b.date} · ${b.time}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.lightTextSecondary)),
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

class WorkerJobDetailScreen extends StatefulWidget {
  const WorkerJobDetailScreen({super.key, this.booking});
  final DummyBooking? booking;

  @override
  State<WorkerJobDetailScreen> createState() => _WorkerJobDetailScreenState();
}

class _WorkerJobDetailScreenState extends State<WorkerJobDetailScreen> {
  late DummyBooking _b;

  @override
  void initState() {
    super.initState();
    _b = widget.booking ?? DummyData.workerBookings[0];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text('Active Job ${_b.id}', style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Client card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE6EAF0))),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.teal.withValues(alpha: 0.08),
                    child: Text(_b.initials, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_b.workerName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        const Text('Client', style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chat_bubble_outline_rounded, color: AppColors.teal),
                    onPressed: () => context.push('/worker/inbox/chat'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Job Details
            Container(
              padding: const EdgeInsets.all(20),
              width: double.infinity,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE6EAF0))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Job Details', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 12),
                  _buildDetailRow('Scheduled Time', '${_b.date} at ${_b.time}'),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildDetailRow('Client Address', _b.address),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildDetailRow('Description', _b.jobDetails),
                  const Divider(height: 24, color: AppColors.lightBorder),
                  _buildDetailRow('Cash Payout Estimate', '\$${_b.amount.toStringAsFixed(0)} (Keep 100%)'),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (_b.status == 'active')
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: AppColors.teal,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => context.push('/worker/jobs/detail/complete', extra: _b),
                child: const Text('Mark Job as Completed', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.lightTextTertiary, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      ],
    );
  }
}

class WorkerCompleteJobScreen extends StatefulWidget {
  const WorkerCompleteJobScreen({super.key, this.booking});
  final DummyBooking? booking;

  @override
  State<WorkerCompleteJobScreen> createState() => _WorkerCompleteJobScreenState();
}

class _WorkerCompleteJobScreenState extends State<WorkerCompleteJobScreen> {
  int _rating = 5;
  late DummyBooking _b;

  @override
  void initState() {
    super.initState();
    _b = widget.booking ?? DummyData.workerBookings[0];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Complete Job', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 10),
            const Icon(Icons.check_circle_outline_rounded, size: 56, color: AppColors.green),
            const SizedBox(height: 16),
            Text('Complete Job with ${_b.workerName}?', style: const TextStyle(fontFamily: 'Poppins', fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('Please confirm the final cash payment directly from the client is \$${_b.amount.toStringAsFixed(0)}.', style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary), textAlign: TextAlign.center),
            const SizedBox(height: 32),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Rate the Client', style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 10),
            // Star rating selector
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final isLit = index < _rating;
                return GestureDetector(
                  onTap: () => setState(() => _rating = index + 1),
                  child: Icon(isLit ? Icons.star_rounded : Icons.star_border_rounded, color: const Color(0xFFF59E0B), size: 36),
                );
              }),
            ),
            const Spacer(),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: AppColors.teal,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () {
                _b.status = 'completed';
                // Pop back to active jobs
                context.go('/worker/jobs');
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Job marked completed! Payout logged.')));
              },
              child: const Text('Confirm Completion', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }
}

// Simple Worker Inbox and Chat lists
class WorkerInboxScreen extends StatelessWidget {
  const WorkerInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Inbox', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 18)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        children: [
          ListTile(
            onTap: () => context.push('/worker/inbox/chat'),
            leading: const CircleAvatar(backgroundColor: Color(0xFF1E293B), child: Text('JT', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white))),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('Jenna Torres', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                Text('2:15 PM', style: TextStyle(fontSize: 10, color: AppColors.lightTextTertiary)),
              ],
            ),
            subtitle: const Text('I am on my way to your address now.', style: TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

class WorkerChatScreen extends StatelessWidget {
  const WorkerChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Jenna Torres', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 16)),
            Text('Client', style: TextStyle(fontSize: 11, color: AppColors.lightTextSecondary)),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.chat_bubble_outline_rounded, size: 42, color: AppColors.lightTextTertiary),
            const SizedBox(height: 12),
            const Text('Chat initialized. Coordinate directly.', style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary)),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal, foregroundColor: Colors.white),
              onPressed: () => context.pop(),
              child: const Text('Close Chat'),
            ),
          ],
        ),
      ),
    );
  }
}
