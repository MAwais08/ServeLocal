import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _txMeta(DateTime when) =>
    '${_weekdayNames[when.weekday - 1]} ${_monthNames[when.month - 1]} ${when.day} · Cash';

String _money(double amount) {
  final rounded = amount.round();
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '${rounded < 0 ? '-' : ''}\$$buf';
}

/// M — Worker · Earnings (interactive tabs). Backed by the real earnings
/// ledger (`GET /api/workers/me/earnings`), derived server-side from
/// completed, cash-confirmed bookings — see EarningsService.
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  static const _tabs = ['This Week', 'This Month', 'All Time'];
  static const _breakdownTitles = ['Daily breakdown', 'Weekly breakdown', 'Monthly breakdown'];
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<EarningsController>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<EarningsController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                SLHeader(
                  title: 'My earnings',
                  bottom: Row(
                    children: [
                      for (var i = 0; i < _tabs.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        SLHeaderPill(_tabs[i],
                            selected: i == _tab, onTap: () => setState(() => _tab = i)),
                      ],
                    ],
                  ),
                ),
                Expanded(child: _body(controller)),
              ],
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: WorkerNavBar(active: WorkerTab.dashboard),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(EarningsController controller) {
    if (controller.isLoading && !controller.hasLoaded) {
      return const Center(child: CircularProgressIndicator(color: SL.teal));
    }
    if (controller.errorMessage != null && !controller.hasLoaded) {
      return SLEmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load earnings",
        subtitle: controller.errorMessage,
      );
    }

    final period = _periodFor(controller.summary);
    final txs = period.transactions;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
      children: [
        SLCard(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              SLStatCell(_money(period.totalEarned), 'Total earned', valueColor: SL.teal),
              SLStatCell('${period.jobsDone}', 'Jobs done'),
              SLStatCell(_money(period.avgPerJob), 'Avg / job', divider: false),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _dailyBreakdown(period),
        const SizedBox(height: 18),
        Text('Transactions', style: SL.sora(15.5)),
        const SizedBox(height: 10),
        if (txs.isEmpty)
          SLCard(
            child: Text('No completed jobs in this period yet.',
                style: SL.manrope(13, color: SL.hint)),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: SL.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < txs.length; i++) _txRow(txs[i], divider: i != txs.length - 1),
              ],
            ),
          ),
        const SizedBox(height: 14),
        const SLBanner('ServLocal only charges your flat \$5/mo subscription.',
            bold: r'$0 commission taken.',
            icon: Icons.favorite_border_rounded,
            green: true),
      ],
    );
  }

  EarningsPeriod _periodFor(EarningsSummary summary) => switch (_tab) {
        1 => summary.month,
        2 => summary.allTime,
        _ => summary.week,
      };

  Widget _dailyBreakdown(EarningsPeriod period) {
    final bars = period.bars;
    final labels = period.labels;
    var maxV = 0.0;
    for (final b in bars) {
      if (b > maxV) maxV = b;
    }
    return SLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_breakdownTitles[_tab], style: SL.sora(14)),
          const SizedBox(height: 12),
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++) ...[
                  if (i > 0) const SizedBox(width: 7),
                  Expanded(
                    child: Container(
                      height: 64 * bars[i],
                      decoration: BoxDecoration(
                        color: bars[i] == maxV && maxV > 0 ? SL.teal : const Color(0xFFD3EAEE),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 7),
                Expanded(
                  child: Text(labels[i],
                      textAlign: TextAlign.center,
                      style: SL.manrope(9.5, weight: FontWeight.w700, color: SL.hint)),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _txRow(EarningsTransaction tx, {required bool divider}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.payments_outlined, size: 17, color: SL.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.title, style: SL.manrope(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(_txMeta(tx.when), style: SL.manrope(11.5, color: SL.hint)),
              ],
            ),
          ),
          Text('+${_money(tx.amount)}', style: SL.sora(14, weight: FontWeight.w800, color: SL.green)),
        ],
      ),
    );
  }
}
