import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/models.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// W — Worker · Services & Pricing. The service list, visit fee and the
/// add-service form are all live state.
class ServicesPricingScreen extends StatefulWidget {
  const ServicesPricingScreen({super.key});

  @override
  State<ServicesPricingScreen> createState() => _ServicesPricingScreenState();
}

class _ServicesPricingScreenState extends State<ServicesPricingScreen> {
  final _visitFee = TextEditingController(text: '75');
  final _newName = TextEditingController();
  final _newPrice = TextEditingController();
  final _newDesc = TextEditingController();
  final List<PricedService> _services = [
    PricedService('Leak & pipe repair', r'from $95'),
    PricedService('Water heater install', r'from $280'),
    PricedService('Drain unclogging', r'from $120'),
  ];

  @override
  void dispose() {
    _visitFee.dispose();
    _newName.dispose();
    _newPrice.dispose();
    _newDesc.dispose();
    super.dispose();
  }

  void _add() {
    final name = _newName.text.trim();
    final price = _newPrice.text.trim();
    if (name.isEmpty || price.isEmpty) {
      slSnack(context, 'Add a service name and price', icon: Icons.info_outline);
      return;
    }
    setState(() {
      _services.add(PricedService(name, 'from \$$price'));
      _newName.clear();
      _newPrice.clear();
      _newDesc.clear();
    });
    FocusScope.of(context).unfocus();
    slSnack(context, '"$name" added');
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Services & Pricing'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  const SLFieldLabel('Visit Fee', trailing: '(charged to see the job)'),
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    child: Row(
                      children: [
                        Text(r'$', style: SL.sora(16, weight: FontWeight.w800, color: SL.teal)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: SLTextField(
                            controller: _visitFee,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            fill: Colors.white,
                          ),
                        ),
                        const Icon(Icons.edit_outlined, size: 17, color: SL.hint),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Expanded(child: SLSectionLabel('Your services')),
                      SLBadge('${_services.length} active'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_services.isEmpty)
                    Text('No services yet — add one below.', style: SL.manrope(13, color: SL.hint))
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
                          for (var i = 0; i < _services.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                              decoration: BoxDecoration(
                                border: i == _services.length - 1
                                    ? null
                                    : const Border(bottom: BorderSide(color: SL.divider)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(_services[i].name,
                                        style: SL.manrope(13.5, weight: FontWeight.w700)),
                                  ),
                                  Text(_services[i].price,
                                      style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                                  const SizedBox(width: 14),
                                  GestureDetector(
                                    onTap: () => _edit(i),
                                    child: const Icon(Icons.edit_outlined, size: 15, color: SL.hint),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: () => setState(() => _services.removeAt(i)),
                                    child: const Icon(Icons.delete_outline_rounded, size: 16, color: SL.hint),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('New Service', style: SL.sora(14.5)),
                        const SizedBox(height: 13),
                        const SLFieldLabel('Service name'),
                        SLTextField(
                          controller: _newName,
                          hint: 'e.g. Garbage disposal install',
                          textCapitalization: TextCapitalization.sentences,
                          fill: SL.bgSubtle,
                        ),
                        const SizedBox(height: 12),
                        const SLFieldLabel('Starting price'),
                        SLTextField(
                          controller: _newPrice,
                          prefixText: '\$ ',
                          hint: '150',
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          fill: SL.bgSubtle,
                        ),
                        const SizedBox(height: 12),
                        const SLFieldLabel('Description'),
                        SLTextField(
                          controller: _newDesc,
                          hint: "Briefly describe what's included…",
                          maxLines: 2,
                          fill: SL.bgSubtle,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  _newName.clear();
                                  _newPrice.clear();
                                  _newDesc.clear();
                                  FocusScope.of(context).unfocus();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: SL.border, width: 1.4),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: Text('Cancel', style: SL.sora(13, color: SL.label)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: GestureDetector(
                                onTap: _add,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  alignment: Alignment.center,
                                  decoration:
                                      BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(11)),
                                  child: Text('Add', style: SL.sora(13, color: Colors.white)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SLPrimaryButton('Save Changes',
                      onTap: () {
                        slSnack(context, 'Services & pricing saved');
                        Navigator.maybePop(context);
                      }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(int i) async {
    final nameCtl = TextEditingController(text: _services[i].name);
    final priceCtl = TextEditingController(text: _services[i].price.replaceAll(RegExp(r'[^0-9]'), ''));
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Edit service', style: SL.sora(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SLTextField(controller: nameCtl, hint: 'Service name', fill: SL.bgSubtle),
            const SizedBox(height: 10),
            SLTextField(
              controller: priceCtl,
              prefixText: '\$ ',
              hint: 'Starting price',
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              fill: SL.bgSubtle,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Save', style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
          ),
        ],
      ),
    );
    if (saved == true && nameCtl.text.trim().isNotEmpty && priceCtl.text.trim().isNotEmpty) {
      setState(() {
        _services[i].name = nameCtl.text.trim();
        _services[i].price = 'from \$${priceCtl.text.trim()}';
      });
    }
  }
}
