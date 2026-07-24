import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

IconData _iconFor(AddressKind k) => switch (k) {
      AddressKind.home => Icons.home_outlined,
      AddressKind.work => Icons.work_outline_rounded,
      AddressKind.other => Icons.place_outlined,
    };

/// Client address book — add / edit / delete saved addresses and set a default.
class SavedAddressesScreen extends StatelessWidget {
  const SavedAddressesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final addresses = context.watch<AddressController>().addresses;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Saved Addresses', subtitle: 'Where your pros come to work'),
            Expanded(
              child: addresses.isEmpty
                  ? SLEmptyState(
                      icon: Icons.location_on_outlined,
                      title: 'No saved addresses',
                      subtitle: 'Add your home or work address to book faster next time.',
                      action: SLOutlineButton('Add address', onTap: () => _showForm(context)),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
                      children: [
                        for (final a in addresses) ...[
                          _AddressCard(address: a),
                          const SizedBox(height: 11),
                        ],
                      ],
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 14),
                child: SLPrimaryButton('+ Add Address', onTap: () => _showForm(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({required this.address});
  final SavedAddress address;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<AddressController>();
    return SLCard(
      onTap: address.isDefault
          ? null
          : () {
              controller.setDefault(address);
              slSnack(context, '${address.label} set as default');
            },
      border: address.isDefault ? Border.all(color: SL.teal.withValues(alpha: .5), width: 1.4) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_iconFor(address.kind), size: 19, color: SL.teal),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(address.label, style: SL.manrope(14, weight: FontWeight.w800)),
                    if (address.isDefault) ...[
                      const SizedBox(width: 8),
                      const SLBadge('Default'),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(address.line, style: SL.manrope(12.5, color: SL.muted, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => _showForm(context, existing: address),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.edit_outlined, size: 17, color: SL.hint),
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              controller.remove(address);
              slSnack(context, 'Address removed', icon: Icons.delete_outline_rounded);
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.delete_outline_rounded, size: 18, color: SL.hint),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showForm(BuildContext context, {SavedAddress? existing}) async {
  final controller = context.read<AddressController>();
  final labelCtl = TextEditingController(text: existing?.label ?? '');
  final lineCtl = TextEditingController(text: existing?.line ?? '');
  var kind = existing?.kind ?? AddressKind.home;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: SL.dividerDark,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(existing == null ? 'Add address' : 'Edit address', style: SL.sora(17)),
                const SizedBox(height: 16),
                const SLFieldLabel('Type'),
                Row(
                  children: [
                    for (final k in AddressKind.values) ...[
                      _KindChip(
                        kind: k,
                        selected: kind == k,
                        onTap: () => setSheet(() => kind = k),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                const SLFieldLabel('Label'),
                SLTextField(
                  controller: labelCtl,
                  hint: 'e.g. Home, Mum’s place',
                  textCapitalization: TextCapitalization.words,
                  fill: SL.bgSubtle,
                ),
                const SizedBox(height: 12),
                const SLFieldLabel('Address'),
                SLTextField(
                  controller: lineCtl,
                  hint: 'Street, city, postcode',
                  maxLines: 2,
                  fill: SL.bgSubtle,
                ),
                const SizedBox(height: 18),
                SLPrimaryButton(
                  existing == null ? 'Save Address' : 'Update Address',
                  onTap: () {
                    final label = labelCtl.text.trim();
                    final line = lineCtl.text.trim();
                    if (label.isEmpty || line.isEmpty) {
                      slSnack(ctx, 'Add a label and address', icon: Icons.info_outline);
                      return;
                    }
                    if (existing == null) {
                      controller.add(SavedAddress(kind: kind, label: label, line: line));
                    } else {
                      controller.edit(existing, kind: kind, label: label, line: line);
                    }
                    Navigator.pop(ctx);
                    slSnack(context, existing == null ? 'Address saved' : 'Address updated');
                  },
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.kind, required this.selected, required this.onTap});
  final AddressKind kind;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = switch (kind) {
      AddressKind.home => 'Home',
      AddressKind.work => 'Work',
      AddressKind.other => 'Other',
    };
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? SL.teal : Colors.white,
          borderRadius: BorderRadius.circular(11),
          border: selected ? null : Border.all(color: SL.border),
        ),
        child: Row(
          children: [
            Icon(_iconFor(kind), size: 14, color: selected ? Colors.white : SL.hint),
            const SizedBox(width: 6),
            Text(label,
                style: SL.manrope(12.5,
                    weight: FontWeight.w700, color: selected ? Colors.white : SL.label)),
          ],
        ),
      ),
    );
  }
}
