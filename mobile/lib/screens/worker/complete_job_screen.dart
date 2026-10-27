import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/review_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// N — Worker · Complete Job. Editable charge amounts with a live total, a
/// required cash confirmation, and a client rating.
class CompleteJobScreen extends StatefulWidget {
  const CompleteJobScreen({super.key});

  @override
  State<CompleteJobScreen> createState() => _CompleteJobScreenState();
}

class _CompleteJobScreenState extends State<CompleteJobScreen> {
  static const _chips = ['On time', 'Paid promptly', 'Clear description', 'Easy to work with'];
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _cashReceived = false;
  int _stars = 0;
  final Set<int> _selectedChips = {};
  bool _submitting = false;
  bool _initialized = false;
  Booking? _booking;

  @override
  void initState() {
    super.initState();
    _amount.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      final bookingArg = args is Booking ? args : context.read<BookingController>().active;
      if (bookingArg != null) {
        _booking = bookingArg;
        final cleanTotal = bookingArg.total.replaceAll(RegExp(r'[^\d]'), '');
        _amount.text = cleanTotal.isNotEmpty ? cleanTotal : '100';

        final cId = bookingArg.clientId;
        if (cId.isNotEmpty && (_booking?.clientRating == null || _booking!.clientRating == 0)) {
          ReviewService().getClientReviewSummary(cId).then((summary) {
            if (mounted && summary['avgRating'] != null) {
              final avg = (summary['avgRating'] as num).toDouble();
              setState(() {
                _booking?.clientRating = avg;
                _booking?.clientReviewCount = (summary['total'] as num?)?.toInt() ?? 0;
              });
            }
          }).catchError((_) {});
        }
      } else {
        _amount.text = '100';
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _total => int.tryParse(_amount.text) ?? 0;

  Future<void> _complete() async {
    if (!_cashReceived) {
      slSnack(context, 'Confirm you received cash first', icon: Icons.info_outline);
      return;
    }
    if (_stars == 0) {
      slSnack(context, 'Please rate your client', icon: Icons.star_border_rounded);
      return;
    }
    if (_submitting) return;
    setState(() => _submitting = true);
    FocusScope.of(context).unfocus();
    final booking = _booking;
    if (booking != null) {
      final selectedTags = _selectedChips.map((i) => _chips[i]).toList();
      try {
        await context.read<BookingController>().workerComplete(
              booking,
              cashReceived: _total.toDouble(),
              rating: _stars,
              note: _note.text.trim(),
              tags: selectedTags,
            );
        if (mounted) {
          context.read<EarningsController>().reload();
          Navigator.pushNamed(context, Routes.earnings);
        }
      } catch (e) {
        if (mounted) {
          final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
          slSnack(context, 'Failed to complete job: $msg', icon: Icons.error_outline);
        }
      } finally {
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientFirstName = _booking?.clientName.split(' ').first ?? 'Client';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
                title: 'Complete job',
                subtitle:
                    '${_booking?.service ?? 'Kitchen sink repair'} · ${_booking?.clientName ?? 'Awais'}'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  // Amount charged card with live total calculation
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SLSectionLabel('Amount charged'),
                        const SizedBox(height: 12),
                        _amountRow('Gig amount', _amount, focused: true),
                        const SizedBox(height: 13),
                        Container(
                          padding: const EdgeInsets.only(top: 12),
                          decoration:
                              const BoxDecoration(border: Border(top: BorderSide(color: SL.divider))),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text('Total collected',
                                    style: SL.manrope(13.5, weight: FontWeight.w800)),
                              ),
                              Text('\$$_total',
                                  style: SL.sora(19, weight: FontWeight.w800, color: SL.teal)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Cash confirmation card with check icon
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                    radius: 16,
                    shadow: SL.cardShadow,
                    onTap: () => setState(() => _cashReceived = !_cashReceived),
                    child: Row(
                      children: [
                        SLCheckbox(checked: _cashReceived, color: SL.green),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Cash received from client',
                                  style: SL.manrope(13.5, weight: FontWeight.w800)),
                              Text('Confirm $clientFirstName paid in full',
                                  style: SL.manrope(11.5, color: SL.hint)),
                            ],
                          ),
                        ),
                        if (_cashReceived)
                          const Icon(Icons.check_circle_rounded, size: 20, color: SL.green),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('Rate your client', style: SL.sora(15, weight: FontWeight.w800, color: SL.ink)),
                  const SizedBox(height: 10),

                  // Rate client surface card
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            SLAvatar(_booking?.clientInitials ?? 'A', gradient: SL.avatarOrange, size: 40),
                            const SizedBox(width: 11),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_booking?.clientName ?? 'Awais',
                                    style: SL.manrope(13.5, weight: FontWeight.w800)),
                                Text.rich(
                                  TextSpan(children: [
                                    const WidgetSpan(
                                      alignment: PlaceholderAlignment.middle,
                                      child: Icon(Icons.star_rounded, size: 11, color: SL.gold),
                                    ),
                                    TextSpan(text: _booking != null ? ' ${displayClientRating(_booking!)} · ' : ' 5.0 rating · '),
                                    TextSpan(text: _booking != null ? 'Client · ${_booking!.ref}' : 'Client · BK-#C295C0'),
                                  ]),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SL.manrope(11.5, color: SL.hint),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        SLStars(filled: _stars, size: 30, onTap: (n) => setState(() => _stars = n)),
                        const SizedBox(height: 13),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (var i = 0; i < _chips.length; i++)
                              SLPill(
                                _selectedChips.contains(i) ? '✓ ${_chips[i]}' : _chips[i],
                                selected: _selectedChips.contains(i),
                                onTap: () => setState(() {
                                  _selectedChips.contains(i)
                                      ? _selectedChips.remove(i)
                                      : _selectedChips.add(i);
                                }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SLFieldLabel('Write a review', trailing: '(optional)'),
                            SLTextField(
                              controller: _note,
                              hint: 'How was working with this client?…',
                              maxLines: 3,
                              fill: SL.bgSubtle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLBanner('Dashboard & monthly total update instantly.',
                      bold: '\$$_total will be added to your earnings.',
                      icon: Icons.trending_up_rounded),
                  const SizedBox(height: 16),
                  SLPrimaryButton('✓ Complete & Submit', onTap: _complete),
                  const SizedBox(height: 10),
                  Center(
                    child: Text('Earnings update on your dashboard immediately',
                        style: SL.manrope(12, color: SL.hint)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountRow(String label, TextEditingController controller, {required bool focused}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: SL.manrope(13, color: SL.body))),
        SizedBox(
          width: 96,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 2),
            decoration: BoxDecoration(
              color: focused ? Colors.white : SL.bgSubtle,
              border: Border.all(color: focused ? SL.teal : SL.border, width: focused ? 1.6 : 1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Text(r'$',
                    style: SL.manrope(13, weight: FontWeight.w800, color: focused ? SL.teal : SL.hint)),
                const SizedBox(width: 4),
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    cursorColor: SL.teal,
                    style: SL.sora(15, weight: FontWeight.w800),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
