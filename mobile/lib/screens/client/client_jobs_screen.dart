import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// Z3 — Dedicated Client Jobs Dashboard Screen.
/// Displays all posted jobs, status tracking (Active, In Progress, Completed),
/// summary metrics, and direct pro offers management.
class ClientJobsScreen extends StatefulWidget {
  const ClientJobsScreen({super.key});

  @override
  State<ClientJobsScreen> createState() => _ClientJobsScreenState();
}

class _ClientJobsScreenState extends State<ClientJobsScreen> {
  int _selectedFilter = 0; // 0: All, 1: Active, 2: In Progress, 3: Completed

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<JobController>().loadMyJobPosts();
    });
  }

  List<JobPost> _getFilteredJobs(List<JobPost> posts) {
    switch (_selectedFilter) {
      case 1:
        return posts.where((j) => j.status == JobStatus.active).toList();
      case 2:
        return posts.where((j) => j.status == JobStatus.inProgress).toList();
      case 3:
        return posts.where((j) => j.status == JobStatus.completed).toList();
      default:
        return posts;
    }
  }

  void _showJobSpecSheet(BuildContext context, JobPost job) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(22, 16, 22, MediaQuery.paddingOf(ctx).bottom + 24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4.5,
                decoration: BoxDecoration(
                  color: SL.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: SL.teal.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(job.category,
                      style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealText)),
                ),
                const Spacer(),
                Text(job.postedTime, style: SL.manrope(12, color: SL.muted)),
              ],
            ),
            const SizedBox(height: 10),
            Text(job.title, style: SL.sora(18, weight: FontWeight.w800)),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 14, color: SL.muted),
                const SizedBox(width: 4),
                Text(job.location, style: SL.manrope(12.5, color: SL.muted)),
                const SizedBox(width: 10),
                const Icon(Icons.access_time_rounded, size: 14, color: SL.muted),
                const SizedBox(width: 4),
                Text('Urgency: ${job.urgency}', style: SL.manrope(12.5, color: SL.muted)),
              ],
            ),
            const SizedBox(height: 16),
            const SLSectionLabel('Job Description'),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: SL.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SL.border),
              ),
              child: Text(job.description, style: SL.manrope(13, color: SL.label, height: 1.5)),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SL.tealSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Budget Range', style: SL.manrope(11, color: SL.muted)),
                        const SizedBox(height: 2),
                        Text(job.budget, style: SL.sora(15, weight: FontWeight.w800, color: SL.navy)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SL.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SL.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Activity', style: SL.manrope(11, color: SL.muted)),
                        const SizedBox(height: 2),
                        Text('${job.views} views · ${job.offers} offers',
                            style: SL.sora(13.5, weight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (job.status == JobStatus.active)
              SLPrimaryButton(
                'View ${job.offers} Pro Offers →',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(context, Routes.jobOffers);
                },
              )
            else if (job.status == JobStatus.inProgress)
              SLPrimaryButton(
                'Track Service & Worker (${job.assignedProName}) →',
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.pushNamed(context, Routes.myBookings);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final jobController = context.watch<JobController>();
    final posts = jobController.posts;

    final activeCount = posts.where((j) => j.status == JobStatus.active).length;
    final inProgressCount = posts.where((j) => j.status == JobStatus.inProgress).length;
    final completedCount = posts.where((j) => j.status == JobStatus.completed).length;
    final totalOffers = posts.fold<int>(0, (sum, j) => sum + j.offers);

    final filteredJobs = _getFilteredJobs(posts);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'My Job Posts',
                  subtitle: 'Track status & worker offers for all your posted tasks',
                  showBack: Navigator.canPop(context),
                  bottom: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        SLHeaderPill('All (${posts.length})',
                            selected: _selectedFilter == 0,
                            onTap: () => setState(() => _selectedFilter = 0)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Active ($activeCount)',
                            selected: _selectedFilter == 1,
                            onTap: () => setState(() => _selectedFilter = 1)),
                        const SizedBox(width: 8),
                        SLHeaderPill('In Progress ($inProgressCount)',
                            selected: _selectedFilter == 2,
                            onTap: () => setState(() => _selectedFilter = 2)),
                        const SizedBox(width: 8),
                        SLHeaderPill('Completed ($completedCount)',
                            selected: _selectedFilter == 3,
                            onTap: () => setState(() => _selectedFilter = 3)),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                    children: [
                      // CTA to post a new job
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, Routes.postJob),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [SL.navy, Color(0xFF104A58)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: SL.cardShadow,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.add_rounded, size: 22, color: Colors.white),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Post a new task or job',
                                        style: SL.sora(14, weight: FontWeight.w700, color: Colors.white)),
                                    const SizedBox(height: 1),
                                    Text('Local pros submit direct cash offers in minutes',
                                        style: SL.manrope(11.5, color: Colors.white.withValues(alpha: .8))),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Overview stat summary card
                      SLCard(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                        shadow: SL.floatShadow,
                        child: Row(
                          children: [
                            SLStatCell('$activeCount', 'Active Posts'),
                            SLStatCell('$totalOffers', 'Total Offers'),
                            const SLStatCell(r'$0', 'Platform Fees', valueColor: SL.green, divider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const SLSectionLabel('Posted Jobs History'),
                      const SizedBox(height: 10),
                      if (filteredJobs.isEmpty)
                        SLEmptyState(
                          icon: Icons.post_add_rounded,
                          title: 'No job posts in this status',
                          subtitle: 'Tap the button above to post a job and get cash offers from top local pros.',
                        )
                      else
                        for (final job in filteredJobs) ...[
                          _JobCard(
                            job: job,
                            onTap: () {
                              context.read<JobController>().select(job);
                              _showJobSpecSheet(context, job);
                            },
                            onPrimaryAction: () {
                              context.read<JobController>().select(job);
                              if (job.status == JobStatus.active) {
                                Navigator.pushNamed(context, Routes.jobOffers);
                              } else if (job.status == JobStatus.inProgress) {
                                Navigator.pushNamed(context, Routes.myBookings);
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                        ],
                    ],
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: ClientNavBar(active: ClientTab.bookings),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.onTap,
    required this.onPrimaryAction,
  });

  final JobPost job;
  final VoidCallback onTap;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusBg, statusText) = switch (job.status) {
      JobStatus.active => (SL.green, SL.green.withValues(alpha: .12), 'Active · ${job.offers} Offers'),
      JobStatus.inProgress => (SL.teal, SL.tealSoft, 'In Progress · Hired Pro'),
      JobStatus.completed => (SL.muted, SL.bg, 'Completed ✓'),
      JobStatus.cancelled => (SL.red, SL.redBg, 'Cancelled'),
    };

    final primaryBtnText = switch (job.status) {
      JobStatus.active => 'View ${job.offers} Pro Offers →',
      JobStatus.inProgress => 'Track Service & Pro →',
      JobStatus.completed => '',
      JobStatus.cancelled => 'Repost Job',
    };

    return SLCard(
      radius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: SL.teal.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(job.category,
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealText)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(statusText,
                        style: SL.manrope(11, weight: FontWeight.w800, color: statusColor)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(job.title, style: SL.sora(15.5, weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text('${job.location} · Urgency: ${job.urgency} · Posted ${job.postedTime}',
              style: SL.manrope(12, color: SL.muted)),
          if (job.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              job.description,
              style: SL.manrope(12.5, color: SL.label, height: 1.4),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: SL.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.payments_outlined, size: 15, color: SL.teal),
                const SizedBox(width: 6),
                Flexible(child: Text(job.budget, style: SL.manrope(12.5, weight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                if (job.status != JobStatus.completed && job.status != JobStatus.cancelled) ...[
                  const Spacer(),
                  Flexible(child: Text('${job.views} views · ${job.offers} offers',
                      style: SL.manrope(11.5, color: SL.muted), overflow: TextOverflow.ellipsis)),
                ],
              ],
            ),
          ),
          if (job.status != JobStatus.completed && job.status != JobStatus.cancelled) ...[
            const SizedBox(height: 12),
            SLPrimaryButton(
              primaryBtnText,
              onTap: onPrimaryAction,
            ),
          ],
        ],
      ),
    );
  }
}
