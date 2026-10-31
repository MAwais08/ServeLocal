import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// Z3 — Worker · Job Board. Filter chips narrow the list by trade, distance or
/// recency.
class JobBoardScreen extends StatefulWidget {
  const JobBoardScreen({super.key});

  @override
  State<JobBoardScreen> createState() => _JobBoardScreenState();
}

class _JobBoardScreenState extends State<JobBoardScreen> {
  static const _filters = ['All Jobs', 'Plumbing', '≤ 5 mi', 'Newest'];
  int _filter = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<JobController>().loadJobBoard();
    });
  }

  @override
  Widget build(BuildContext context) {
    final jobController = context.watch<JobController>();
    final realJobs = jobController.boardJobs;

    List<JobPost> visibleJobs;
    switch (_filter) {
      case 1:
        visibleJobs = realJobs.where((j) => j.category.toLowerCase().contains('plumb')).toList();
        break;
      default:
        visibleJobs = realJobs;
        break;
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'Job board',
                  subtitle: '${visibleJobs.length} open job${visibleJobs.length == 1 ? '' : 's'} near you',
                  bottom: SizedBox(
                    height: 33,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _filters.length,
                      separatorBuilder: (_, index) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => SLHeaderPill(
                        _filters[i],
                        selected: i == _filter,
                        onTap: () => setState(() => _filter = i),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: visibleJobs.isEmpty
                      ? Center(
                          child: Text('No jobs match this filter',
                              style: SL.manrope(13.5, weight: FontWeight.w700, color: SL.hint)),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                          itemCount: visibleJobs.length,
                          separatorBuilder: (_, index) => const SizedBox(height: 12),
                          itemBuilder: (context, i) => _RealJobCard(job: visibleJobs[i]),
                        ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.jobs),
            ),
          ],
        ),
      ),
    );
  }
}

class _RealJobCard extends StatelessWidget {
  const _RealJobCard({required this.job});
  final JobPost job;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: SL.teal.withValues(alpha: .09),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.handyman_outlined, size: 11, color: SL.tealDeep),
                    const SizedBox(width: 6),
                    Text(job.category,
                        style: SL.manrope(11, weight: FontWeight.w800, color: SL.tealDeep)),
                  ],
                ),
              ),
              const Spacer(),
              Text(job.postedTime, style: SL.manrope(11, color: SL.hint)),
            ],
          ),
          const SizedBox(height: 9),
          Text(job.title, style: SL.manrope(14.5, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(job.description, style: SL.manrope(12.5, color: SL.body, height: 1.5)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(job.location, style: SL.manrope(11.5, color: SL.muted)),
              Text('·', style: SL.manrope(11.5, color: SL.muted)),
              Text(job.urgency,
                  style: SL.manrope(11.5, weight: FontWeight.w800, color: SL.red)),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration:
                const BoxDecoration(border: Border(top: BorderSide(color: SL.divider))),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Budget', style: SL.manrope(10.5, color: SL.hint)),
                      Text(job.budget, style: SL.manrope(13, weight: FontWeight.w800)),
                    ],
                  ),
                ),
                Text('${job.offers} ${job.offers == 1 ? 'offer' : 'offers'}', style: SL.manrope(11.5, color: SL.hint)),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    context.read<JobController>().select(job);
                    Navigator.pushNamed(context, Routes.sendOffer, arguments: job);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                        color: job.hasOffered ? SL.muted : SL.teal,
                        borderRadius: BorderRadius.circular(11)),
                    child: Text(job.hasOffered ? 'Offer Sent ✓' : 'Send Offer',
                        style: SL.sora(12.5, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
