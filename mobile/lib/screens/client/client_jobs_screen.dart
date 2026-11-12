import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// Z3 — Dedicated Client Jobs Dashboard Screen. A thin shell around
/// [JobPostsList], which is also embedded in the Bookings tab's "Job Posts"
/// segment (see bookings_screen.dart) so both entry points share one
/// implementation.
class ClientJobsScreen extends StatelessWidget {
  const ClientJobsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                ),
                const Expanded(child: JobPostsList()),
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

/// The posted-jobs list content: "Post a new job" CTA, stat summary, status
/// filter chips, and job cards. Self-contained (owns its own filter state)
/// so it can be embedded standalone in [ClientJobsScreen] or inside the
/// Bookings tab's "Job Posts" segment.
class JobPostsList extends StatefulWidget {
  const JobPostsList({super.key});

  @override
  State<JobPostsList> createState() => _JobPostsListState();
}

class _JobPostsListState extends State<JobPostsList> {
  int _selectedFilter = 0; // 0: All, 1: Active, 2: In Progress, 3: Completed

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final ctrl = context.read<JobController>();
        if (!ctrl.hasLoadedMyPosts && !ctrl.isLoading) {
          ctrl.loadMyJobPosts();
        }
      }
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
                      style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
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
                        Text('${job.offers} ${job.offers == 1 ? 'offer' : 'offers'}',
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
                'View ${job.offers} Pro ${job.offers == 1 ? 'Offer' : 'Offers'} →',
                color: SL.teal,
                shadow: SL.ctaShadow,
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

  Widget _filterChip(String label, int index) {
    final selected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? SL.teal : SL.bgSubtle,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? SL.teal : SL.border),
          boxShadow: selected ? SL.ctaShadow : null,
        ),
        child: Text(
          label,
          style: SL.manrope(11.5,
              weight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? Colors.white : SL.ink),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        GestureDetector(
          onTap: () => Navigator.pushNamed(context, Routes.postJob),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: SL.tealButtonGradient,
              borderRadius: BorderRadius.circular(SL.rCardLg),
              boxShadow: SL.ctaShadow,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .22),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.add_rounded, size: 22, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Post a new job',
                          style: SL.sora(14, weight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(height: 1),
                      Text('Local pros submit direct cash offers in minutes',
                          style: SL.manrope(11.5, color: Colors.white.withValues(alpha: .85))),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _filterChip('All (${posts.length})', 0),
              const SizedBox(width: 8),
              _filterChip('Active ($activeCount)', 1),
              const SizedBox(width: 8),
              _filterChip('In Progress ($inProgressCount)', 2),
              const SizedBox(width: 8),
              _filterChip('Completed ($completedCount)', 3),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
            JobCard(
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
    );
  }
}

class JobCard extends StatelessWidget {
  const JobCard({
    super.key,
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
      JobStatus.active => (SL.tealDeep, SL.teal.withValues(alpha: .12), 'Active · ${job.offers} ${job.offers == 1 ? 'Offer' : 'Offers'}'),
      JobStatus.inProgress => (SL.tealDeep, SL.tealSoft, 'In Progress · Pro hired'),
      JobStatus.completed => (SL.muted, SL.bg, 'Completed ✓'),
      JobStatus.cancelled => (SL.red, SL.redBg, 'Cancelled'),
    };

    final primaryBtnText = switch (job.status) {
      JobStatus.active => 'View ${job.offers} Pro ${job.offers == 1 ? 'Offer' : 'Offers'} →',
      JobStatus.inProgress => 'Track Service & Pro →',
      JobStatus.completed => '',
      JobStatus.cancelled => 'Repost Job',
    };
    final isInProgress = job.status == JobStatus.inProgress;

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
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.tealDeep)),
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
                Icon(Icons.payments_outlined, size: 15, color: SL.tealDeep),
                const SizedBox(width: 6),
                Flexible(
                    child: Text(job.budget,
                        style: SL.manrope(12.5, weight: FontWeight.w800), overflow: TextOverflow.ellipsis)),
                if (job.status != JobStatus.completed && job.status != JobStatus.cancelled) ...[
                  const Spacer(),
                  Flexible(
                      child: Text('${job.offers} ${job.offers == 1 ? 'offer' : 'offers'}',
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
              color: isInProgress ? SL.teal : SL.teal,
              shadow: isInProgress ? SL.ctaShadow : SL.ctaShadow,
            ),
          ],
        ],
      ),
    );
  }
}
