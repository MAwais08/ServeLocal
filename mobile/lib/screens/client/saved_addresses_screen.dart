import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../services/location_service.dart';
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
class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AddressController>().ensureLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<AddressController>();
    final addresses = controller.addresses;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Saved Addresses', subtitle: 'Where your pros come to work'),
            Expanded(
              child: controller.isLoading && !controller.hasLoaded
                  ? const Center(child: CircularProgressIndicator(color: SL.teal))
                  : controller.errorMessage != null && addresses.isEmpty
                      ? SLEmptyState(
                          icon: Icons.cloud_off_rounded,
                          title: "Couldn't load addresses",
                          subtitle: controller.errorMessage,
                        )
                      : addresses.isEmpty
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
          : () async {
              final ok = await controller.setDefault(address);
              if (!context.mounted) return;
              if (ok) {
                slSnack(context, '${address.label} set as default');
              } else {
                slSnack(context, controller.errorMessage ?? 'Could not set default',
                    icon: Icons.error_outline);
              }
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
            onTap: () async {
              final ok = await controller.remove(address);
              if (!context.mounted) return;
              if (ok) {
                slSnack(context, 'Address removed', icon: Icons.delete_outline_rounded);
              } else {
                slSnack(context, controller.errorMessage ?? 'Could not remove address',
                    icon: Icons.error_outline);
              }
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
  var locating = false;
  var isSaving = false;
  String? formError;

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
                  hint: 'e.g. Home, Mom’s place',
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (formError != null) setSheet(() => formError = null);
                  },
                  fill: SL.bgSubtle,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SLFieldLabel('Address'),
                    GestureDetector(
                      onTap: locating
                          ? null
                          : () async {
                              setSheet(() => locating = true);
                              try {
                                final loc = await LocationService.getCurrentLocation();
                                if (loc != null) {
                                  lineCtl.text = loc;
                                  if (ctx.mounted) {
                                    slSnack(ctx, 'Location updated: $loc',
                                        icon: Icons.my_location_rounded);
                                  }
                                }
                              } catch (_) {
                                if (ctx.mounted) {
                                  slSnack(ctx, 'Could not fetch location',
                                      icon: Icons.location_off_rounded);
                                }
                              } finally {
                                setSheet(() => locating = false);
                              }
                            },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2F1),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: const Color(0xFF80CBC4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            locating
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: SL.tealDeep),
                                  )
                                : const Icon(Icons.my_location_rounded,
                                    size: 13, color: SL.tealDeep),
                            const SizedBox(width: 5),
                            Text(locating ? 'Locating…' : 'Use live location',
                                style: SL.sora(11, weight: FontWeight.w800, color: SL.tealDeep)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SLTextField(
                  controller: lineCtl,
                  hint: 'Street, city, ZIP code',
                  maxLines: 2,
                  onChanged: (_) {
                    if (formError != null) setSheet(() => formError = null);
                  },
                  fill: SL.bgSubtle,
                ),
                if (formError != null) ...[
                  const SizedBox(height: 10),
                  Text(formError!, style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.redDark)),
                ],
                const SizedBox(height: 18),
                SLPrimaryButton(
                  existing == null ? 'Save Address' : 'Update Address',
                  loading: isSaving,
                  onTap: () async {
                    if (isSaving) return;
                    final label = labelCtl.text.trim();
                    final line = lineCtl.text.trim();
                    if (label.isEmpty || line.isEmpty) {
                      setSheet(() => formError = 'Add a label and an address');
                      return;
                    }
                    setSheet(() {
                      isSaving = true;
                      formError = null;
                    });
                    final ok = existing == null
                        ? await controller.add(SavedAddress(kind: kind, label: label, line: line))
                        : await controller.edit(existing, kind: kind, label: label, line: line);
                    if (!ctx.mounted) return;
                    if (ok) {
                      Navigator.pop(ctx);
                      if (!context.mounted) return;
                      slSnack(context, existing == null ? 'Address saved' : 'Address updated');
                    } else {
                      setSheet(() {
                        isSaving = false;
                        formError = controller.errorMessage ?? 'Could not save the address';
                      });
                    }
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
