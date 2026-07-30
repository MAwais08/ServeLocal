import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// M — Worker · Earnings (interactive tabs).
class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});

  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  static const _tabs = ['This Week', 'This Month', 'All Time'];
  static const _stats = [
    (r'$485', '5', r'$97'),
    (r'$1,240', '8', r'$155'),
    (r'$8,420', '64', r'$132'),
  ];
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final stats = _stats[_tab];
    final txs = _txFor(_tab);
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
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 110),
                    children: [
                      SLCard(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            SLStatCell(stats.$1, 'Total earned', valueColor: SL.teal),
                            SLStatCell(stats.$2, 'Jobs done'),
                            SLStatCell(stats.$3, 'Avg / job', divider: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _dailyBreakdown(_tab),
                      const SizedBox(height: 18),
                      Text('Transactions', style: SL.sora(15.5)),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: SL.cardShadow,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (var i = 0; i < txs.length; i++)
                              _txRow(txs[i], divider: i != txs.length - 1),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      const SLBanner(
                          'ServLocal only charges your flat \$5/mo subscription.',
                          bold: r'$0 commission taken.',
                          icon: Icons.favorite_border_rounded,
                          green: true),
                    ],
                  ),
                ),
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

  static const _breakdownTitles = ['Daily breakdown', 'Weekly breakdown', 'Monthly breakdown'];

  List<double> _barsFor(int tab) => switch (tab) {
        1 => MockData.monthBars,
        2 => MockData.allBars,
        _ => MockData.weekBars,
      };
  List<String> _labelsFor(int tab) => switch (tab) {
        1 => MockData.monthDays,
        2 => MockData.allDays,
        _ => MockData.weekDays,
      };
  List<EarningTx> _txFor(int tab) => switch (tab) {
        1 => MockData.earningTxsMonth,
        2 => MockData.earningTxsAll,
        _ => MockData.earningTxs,
      };

  Widget _dailyBreakdown(int tab) {
    final bars = _barsFor(tab);
    final labels = _labelsFor(tab);
    var maxV = 0.0;
    for (final b in bars) {
      if (b > maxV) maxV = b;
    }
    return SLCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_breakdownTitles[tab], style: SL.sora(14)),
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
                        color: bars[i] == maxV ? SL.teal : const Color(0xFFD3EAEE),
                        borderRadius:
                            const BorderRadius.vertical(top: Radius.circular(6)),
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

  Widget _txRow(EarningTx tx, {required bool divider}) {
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
            child: Icon(tx.icon, size: 17, color: SL.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.title, style: SL.manrope(13.5, weight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(tx.meta, style: SL.manrope(11.5, color: SL.hint)),
              ],
            ),
          ),
          Text(tx.amount, style: SL.sora(14, weight: FontWeight.w800, color: SL.green)),
        ],
      ),
    );
  }
}
