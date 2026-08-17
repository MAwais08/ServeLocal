import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Z2 — Job Offers received (client). Reads the posted job and turns an
/// accepted offer into a real booking.
class JobOffersScreen extends StatefulWidget {
  const JobOffersScreen({super.key});

  @override
  State<JobOffersScreen> createState() => _JobOffersScreenState();
}

class _JobOffersScreenState extends State<JobOffersScreen> {
  String? _acceptingOfferId;
  String? _acceptedOfferId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final job = context.read<JobController>().current;
      if (job != null && job.id.isNotEmpty && !job.id.startsWith('post-')) {
        context.read<JobController>().loadJobPostDetail(job.id);
      }
    });
  }

  Future<void> _accept(BuildContext context, JobOffer offer) async {
    if (_acceptingOfferId != null || _acceptedOfferId != null) return;
    setState(() => _acceptingOfferId = offer.id);

    final jobController = context.read<JobController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final job = jobController.current;

    if (offer.id.isEmpty || job == null || job.id.isEmpty) {
      setState(() => _acceptingOfferId = null);
      messenger.showSnackBar(
        const SnackBar(content: Text('This offer is missing required data.')),
      );
      return;
    }

    try {
      await jobController.acceptOffer(offer.id, jobPostId: job.id);
      if (!mounted) return;
      setState(() {
        _acceptingOfferId = null;
        _acceptedOfferId = offer.id;
      });
      // Brief success flash before navigating — never a silent double-tap
      // gap between "loading" and the next screen appearing.
      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      // Accepting an offer creates a Quote in the conversation with this
      // worker (see backend acceptOffer) — the client reviews and accepts
      // that quote from chat, same mechanism as any other quote, which is
      // what turns it into a real Booking.
      navigator.pushNamed(
        Routes.chat,
        arguments: {'otherUserId': offer.workerId, 'partnerName': offer.name},
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _acceptingOfferId = null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Failed to accept offer: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = context.watch<JobController>().current;
    final title = job?.title ?? 'My job post';
    final views = job?.views ?? 0;
    final offersToDisplay = job?.offersList ?? <JobOffer>[];
    final offerCount = offersToDisplay.length;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Column(
          children: [
            SLHeader(
              title: 'My job post',
              subtitle: title,
              showBack: true,
              gradient: SL.inkHeaderGradient,
              dotted: true,
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: SL.greenDot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      job?.status == JobStatus.inProgress ? 'Filled' : 'Active',
                      style: SL.manrope(
                        11,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              bottom: Row(
                children: [
                  _HeaderStat(value: '$views', label: ' viewed'),
                  const SizedBox(width: 8),
                  _HeaderStat(value: '$offerCount', label: ' offers'),
                  const SizedBox(width: 8),
                  _HeaderStat(value: '', label: job?.urgency ?? 'ASAP'),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Offers ($offerCount)',
                          style: SL.sora(15.5),
                        ),
                      ),
                      Text(
                        'Best rated ▾',
                        style: SL.manrope(
                          12,
                          weight: FontWeight.w700,
                          color: SL.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (offersToDisplay.isEmpty)
                    const SLEmptyState(
                      icon: Icons.local_offer_outlined,
                      title: 'No offers yet',
                      subtitle:
                          'Local pros will review your job details and submit direct cash offers soon.',
                    )
                  else
                    for (final offer in offersToDisplay) ...[
                      _OfferCard(
                        offer: offer,
                        isAccepting: _acceptingOfferId == offer.id,
                        isAccepted: _acceptedOfferId == offer.id,
                        onAccept: () => _accept(context, offer),
                      ),
                      const SizedBox(height: 12),
                    ],
                  const SizedBox(height: 2),
                  Center(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Pay in cash when done · '),
                          TextSpan(
                            text: r'$0 platform fee',
                            style: SL.manrope(
                              12,
                              weight: FontWeight.w800,
                              color: SL.green,
                            ),
                          ),
                        ],
                      ),
                      style: SL.manrope(12, color: SL.hint),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderStat extends StatelessWidget {
  const _HeaderStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              if (value.isNotEmpty)
                TextSpan(
                  text: value,
                  style: SL.manrope(
                    14,
                    weight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              TextSpan(text: label),
            ],
          ),
          style: SL.manrope(11.5, weight: FontWeight.w700, color: Colors.white),
        ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.onAccept,
    this.isAccepting = false,
    this.isAccepted = false,
  });
  final JobOffer offer;
  final VoidCallback onAccept;
  final bool isAccepting;
  final bool isAccepted;

  @override
  Widget build(BuildContext context) {
    return SLCard(
      radius: 18,
      shadow: SL.cardShadowLg,
      border: offer.highlighted
          ? Border.all(color: SL.teal.withValues(alpha: .45), width: 1.4)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SLAvatar(offer.initials, gradient: offer.gradient, size: 46),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            offer.name,
                            style: SL.manrope(14, weight: FontWeight.w800),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const SLVerifiedIcon(size: 13),
                        if (offer.highlighted) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: SL.coralBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '★ Top Pick',
                              style: SL.sora(
                                9.5,
                                weight: FontWeight.w800,
                                color: SL.coralDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(offer.meta, style: SL.manrope(11.5, color: SL.muted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    offer.price,
                    style: SL.sora(17, weight: FontWeight.w800, color: SL.teal),
                  ),
                  Text(offer.time, style: SL.manrope(10.5, color: SL.hint)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: SL.bgSubtle,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '"${offer.message}"',
              style: SL
                  .manrope(12.5, color: SL.body, height: 1.5)
                  .copyWith(fontStyle: FontStyle.italic),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 14,
                child: SLPrimaryButton(
                  '✓ Accept Offer',
                  fontSize: 13,
                  loading: isAccepting,
                  success: isAccepted,
                  successLabel: 'Accepted!',
                  color: SL.teal,
                  onTap: (isAccepting || isAccepted) ? null : onAccept,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                flex: 10,
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(
                    context,
                    Routes.chat,
                    arguments: {
                      'otherUserId': offer.workerId,
                      'partnerName': offer.name,
                    },
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: SL.border, width: 1.4),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Text('Chat', style: SL.sora(13, color: SL.label)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
