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
      if (mounted) context.read<EarningsController>().reload();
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

  /// Bars come from the server only as heights relative to the best day (0..1). Because each bar is
  /// amount ÷ best-day amount, a bar's dollars are exactly bar ÷ sum(bars) × the period total.
  Widget _dailyBreakdown(EarningsPeriod period) {
    final bars = period.bars;
    final labels = period.labels;
    final sum = bars.fold<double>(0, (a, b) => a + b);
    final best = bars.fold<double>(0, (a, b) => b > a ? b : a);
    const track = 96.0;

    return SLCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(_breakdownTitles[_tab], style: SL.sora(15))),
              if (sum > 0)
                Text('Best: ${_money(period.totalEarned * best / sum)}',
                    style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
            ],
          ),
          const SizedBox(height: 14),
          if (sum <= 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: SL.teal.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.bar_chart_rounded, size: 22, color: SL.tealDeep),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('No earnings in this period', style: SL.manrope(13.5, weight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('Completed jobs show up here by day.', style: SL.manrope(12, color: SL.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else ...[
            SizedBox(
              height: track + 20,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < bars.length; i++) ...[
                    if (i > 0) SizedBox(width: bars.length > 8 ? 3 : 8),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Dollar label only on days with earnings, and only when the columns are wide enough to read.
                          if (bars[i] > 0 && bars.length <= 8)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(_money(period.totalEarned * bars[i] / sum),
                                    style: SL.manrope(10.5, weight: FontWeight.w800,
                                        color: bars[i] == best ? SL.tealDeep : SL.muted)),
                              ),
                            ),
                          SizedBox(
                            height: track,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: SL.teal.withValues(alpha: .07),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                Container(
                                  height: bars[i] <= 0 ? 0 : (track * bars[i]).clamp(6.0, track),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: bars[i] == best
                                          ? const [SL.tealBright, SL.teal]
                                          : [SL.teal.withValues(alpha: .5), SL.teal.withValues(alpha: .34)],
                                    ),
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) SizedBox(width: bars.length > 8 ? 3 : 8),
                  Expanded(
                    child: Text(labels[i],
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        style: SL.manrope(10.5,
                            weight: i < bars.length && bars[i] == best ? FontWeight.w800 : FontWeight.w600,
                            color: i < bars.length && bars[i] == best ? SL.tealDeep : SL.hint)),
                  ),
                ],
              ],
            ),
          ],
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
