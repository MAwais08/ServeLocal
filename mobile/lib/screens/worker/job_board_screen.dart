import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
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

  List<BoardJob> get _visible {
    const jobs = MockData.boardJobs;
    switch (_filter) {
      case 1:
        return jobs.where((j) => j.category == 'Plumbing').toList();
      case 2:
        return jobs.where((j) => j.miles <= 5).toList();
      case 3:
        return [...jobs]..sort((a, b) => a.hoursAgo.compareTo(b.hoursAgo));
      default:
        return jobs;
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobs = _visible;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'Job board',
                  subtitle: '${jobs.length} open job${jobs.length == 1 ? '' : 's'} near you',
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
                  child: jobs.isEmpty
                      ? Center(
                          child: Text('No jobs match this filter',
                              style: SL.manrope(13.5, weight: FontWeight.w700, color: SL.hint)),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                          itemCount: jobs.length,
                          separatorBuilder: (_, index) => const SizedBox(height: 12),
                          itemBuilder: (context, i) => _JobCard(job: jobs[i]),
                        ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.jobBoard),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});
  final BoardJob job;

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
                    Icon(job.icon, size: 11, color: SL.tealDeep),
                    const SizedBox(width: 6),
                    Text(job.category,
                        style: SL.manrope(11, weight: FontWeight.w800, color: SL.tealDeep)),
                  ],
                ),
              ),
              const Spacer(),
              Text(job.posted, style: SL.manrope(11, color: SL.hint)),
            ],
          ),
          const SizedBox(height: 9),
          Text(job.title, style: SL.manrope(14.5, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(job.desc, style: SL.manrope(12.5, color: SL.body, height: 1.5)),
          const SizedBox(height: 9),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(job.where, style: SL.manrope(11.5, color: SL.muted)),
              Text('·', style: SL.manrope(11.5, color: SL.muted)),
              Text(job.client, style: SL.manrope(11.5, color: SL.muted)),
              Text('·', style: SL.manrope(11.5, color: SL.muted)),
              Text(job.urgency,
                  style: SL.manrope(11.5, weight: FontWeight.w800, color: job.urgencyColor)),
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
                Text(job.offers, style: SL.manrope(11.5, color: SL.hint)),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.sendOffer),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                        color: SL.teal, borderRadius: BorderRadius.circular(11)),
                    child: Text('Send Offer', style: SL.sora(12.5, color: Colors.white)),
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
