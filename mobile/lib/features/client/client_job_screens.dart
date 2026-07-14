import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/api/dummy_data.dart';

class ClientPostJobScreen extends StatefulWidget {
  const ClientPostJobScreen({super.key});

  @override
  State<ClientPostJobScreen> createState() => _ClientPostJobScreenState();
}

class _ClientPostJobScreenState extends State<ClientPostJobScreen> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _budgetController = TextEditingController();
  String _selectedCategory = 'Electrical';
  String _urgency = 'Medium';

  final List<String> _categories = [
    'Plumbing', 'Electrical', 'Cleaning', 'Lawn Care', 'Carpentry', 'AC Repair'
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Post a Job', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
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
                    'Job Title',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      hintText: 'e.g. Fix Flickering Lights in Living Room',
                      fillColor: Colors.white,
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Category',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 6),
                  // Dropdown Container
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE6EAF0)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCategory,
                        isExpanded: true,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.lightTextSecondary),
                        items: _categories.map((cat) {
                          return DropdownMenuItem(value: cat, child: Text(cat));
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedCategory = val);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Describe what needs to be done',
                    style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _descController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'Three lights are flickering, replaced bulbs but dimmer switch behaves weirdly...',
                      fillColor: Colors.white,
                      filled: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Budget (USD)',
                              style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _budgetController,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                prefixText: '\$ ',
                                hintText: '120',
                                fillColor: Colors.white,
                                filled: true,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Urgency',
                              style: TextStyle(fontFamily: 'Poppins', fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE6EAF0)),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _urgency,
                                  isExpanded: true,
                                  items: ['Low', 'Medium', 'High'].map((urg) {
                                    return DropdownMenuItem(value: urg, child: Text(urg));
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _urgency = val);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Post Job Button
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
                final title = _titleController.text.isNotEmpty
                    ? _titleController.text
                    : 'Fix Flickering Lights in Living Room';
                final budget = double.tryParse(_budgetController.text) ?? 120.0;
                
                // Add to client job posts list
                final newPost = DummyJobPost(
                  id: 'JP-${9000 + DummyData.clientJobPosts.length}',
                  title: title,
                  category: _selectedCategory,
                  description: _descController.text.isNotEmpty ? _descController.text : 'Flickering dimming lights.',
                  urgency: _urgency,
                  budget: budget,
                  offersCount: 2,
                  date: 'Just now',
                  offers: [
                    const DummyJobOffer(
                      id: 'JO-1',
                      workerName: 'Arthur Dent',
                      trade: 'Licensed Electrician',
                      price: 110.0,
                      message: 'Hi! I can replace your dimming switch today. Fixed rate, cash direct to me.',
                      rating: 4.8,
                      reviewsCount: 42,
                      initials: 'AD',
                      gradient: LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFF87171)]),
                    ),
                    const DummyJobOffer(
                      id: 'JO-2',
                      workerName: 'Ken Masters',
                      trade: 'Electrical General Pro',
                      price: 90.0,
                      message: 'Hello, dimmer switch issues are common. Ready to help today. No commission.',
                      rating: 4.7,
                      reviewsCount: 31,
                      initials: 'KM',
                      gradient: LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)]),
                    ),
                  ],
                );
                DummyData.clientJobPosts.insert(0, newPost);
                context.push('/client/post-job/offers');
              },
              child: const Text(
                'Post Job Now',
                style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ClientJobOffersScreen extends StatelessWidget {
  const ClientJobOffersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final post = DummyData.clientJobPosts[0]; // Recent posted job

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Job Bids / Offers', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, fontSize: 17)),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header summarizing the job post
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    post.category,
                    style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  post.title,
                  style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  'Budget: \$${post.budget.toStringAsFixed(0)} · Urgency: ${post.urgency}',
                  style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Text(
              'PROPOSALS RECEIVED',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.lightTextTertiary, letterSpacing: 0.8),
            ),
          ),
          // Bids list
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: post.offers.length,
              itemBuilder: (context, index) {
                final offer = post.offers[index];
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
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: offer.gradient,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              offer.initials,
                              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  offer.workerName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
                                ),
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 14),
                                    const SizedBox(width: 2),
                                    Text(
                                      '${offer.rating}',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                    Text(
                                      ' (${offer.reviewsCount}) · ${offer.trade}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '\$${offer.price.toStringAsFixed(0)}',
                                style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.teal),
                              ),
                              const Text('estimated', style: TextStyle(fontSize: 10, color: AppColors.lightTextTertiary)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          offer.message,
                          style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary, height: 1.4),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: AppColors.teal),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () => context.push('/client/inbox/chat'),
                              child: const Text('Chat First', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.teal)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.teal,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () {
                                // Simulate hire
                                showDialog<void>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Hire Service Pro'),
                                    content: Text('Confirm hiring ${offer.workerName} for \$${offer.price.toStringAsFixed(0)}? Booking will be created cash-on-delivery.'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                                      TextButton(
                                        onPressed: () {
                                          Navigator.pop(context);
                                          // Add booking
                                          DummyData.clientBookings.insert(
                                            0,
                                            DummyBooking(
                                              id: 'B-94${30 + DummyData.clientBookings.length}',
                                              workerName: offer.workerName,
                                              trade: offer.trade,
                                              initials: offer.initials,
                                              gradient: offer.gradient,
                                              date: 'Tomorrow, Jul 13',
                                              time: '10:00 AM',
                                              status: 'active',
                                              amount: offer.price,
                                              address: '244 California St, San Francisco, CA',
                                              jobDetails: post.title,
                                            ),
                                          );
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text('Hired ${offer.workerName} successfully!')),
                                          );
                                          context.go('/client/account/bookings');
                                        },
                                        child: const Text('Confirm Hire', style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              child: const Text('Hire Pro', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
