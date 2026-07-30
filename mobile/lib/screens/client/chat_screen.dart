import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 05 — Chat. One shared conversation per pro (same pattern as
/// [BookingController]'s shared booking list) rendered from either the
/// client's or the worker's point of view depending on the signed-in role.
/// Either side can compose a price quote or propose an appointment from the
/// composer's "+" menu; the recipient accepting one creates a real confirmed
/// booking via [BookingController.confirmFromChat].
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  bool _initialized = false;
  String _threadKey = 'Marcus Johnson';
  static const _dates = ['Wed, May 27', 'Thu, May 28', 'Fri, May 29', 'Sat, May 30'];
  static const _times = ['9:00 AM', '11:00 AM', '1:00 PM', '3:00 PM', '5:00 PM'];
  static const _durations = ['30 min', '45 min', '1 hr', '2 hr'];

  final _composer = TextEditingController();
  final _scroll = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map && args['partner'] is String) {
        _threadKey = args['partner'] as String;
      } else {
        _threadKey = context.read<SessionState>().isPro ? 'Jenna Torres' : 'Marcus Johnson';
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  void _send(bool isPro) {
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    context.read<ChatController>().sendText(_threadKey, text, fromClient: !isPro);
    _composer.clear();
    _scrollToEnd();
  }

  ChatItem? _lastOfKind(List<ChatItem> items, ChatItemKind kind) {
    for (final it in items.reversed) {
      if (it.kind == kind) return it;
    }
    return null;
  }

  void _accept(ChatItem item, List<ChatItem> items) {
    final chat = context.read<ChatController>();
    final bookings = context.read<BookingController>();
    chat.accept(item);
    final quote = item.kind == ChatItemKind.quote ? item : _lastOfKind(items, ChatItemKind.quote);
    final appt =
        item.kind == ChatItemKind.appointment ? item : _lastOfKind(items, ChatItemKind.appointment);
    final price =
        quote != null ? (double.tryParse(quote.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 75) : 75.0;
    bookings.confirmFromChat(
      pro: MockData.marcus,
      service: (quote != null && quote.title.isNotEmpty) ? quote.title : 'Service visit',
      dateLabel: (appt != null && appt.date.isNotEmpty) ? appt.date : 'To be scheduled',
      timeLabel: appt?.timeRange ?? '',
      total: price,
    );
    slSnack(
      context,
      item.kind == ChatItemKind.quote
          ? 'Quote accepted — booking confirmed!'
          : 'Appointment confirmed — added to your bookings!',
      icon: Icons.check_circle_outline,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final items = context.watch<ChatController>().thread(_threadKey);
    final partnerName = _threadKey;
    final parts = partnerName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final partnerInitials = parts.isEmpty
        ? 'U'
        : (parts.length == 1 ? parts.first.substring(0, 1) : parts.first.substring(0, 1) + parts.last.substring(0, 1))
            .toUpperCase();
    final partnerGradient = isPro ? SL.avatarOrange : SL.avatarTeal;
    final partnerFirst = partnerName.split(' ').first;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _header(context, partnerName, partnerInitials, partnerGradient),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                children: [
                  Center(
                    child: Text('Today, May 25',
                        style: SL.manrope(11, weight: FontWeight.w700, color: SL.hint)),
                  ),
                  const SizedBox(height: 12),
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _item(context, items[i], items, isPro),
                  ],
                ],
              ),
            ),
            _inputBar(context, isPro, partnerFirst),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String name, String initials, Gradient gradient) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.headerGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 12, 18, 14),
      child: Row(
        children: [
          const SLBackButton(),
          const SizedBox(width: 11),
          SLAvatar(initials, gradient: gradient, size: 40, fontSize: 13),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: SL.manrope(14.5, weight: FontWeight.w800, color: Colors.white)),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(color: SL.greenDot, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text('Online now',
                        style: SL.manrope(11, color: Colors.white.withValues(alpha: .85))),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.pushNamed(context, Routes.call),
            child: Container(
              width: 36,
              height: 36,
              decoration:
                  BoxDecoration(color: Colors.white.withValues(alpha: .14), shape: BoxShape.circle),
              child: const Icon(Icons.call_outlined, size: 16, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, ChatItem item, List<ChatItem> items, bool isPro) {
    final mine = item.fromClient != isPro;
    return switch (item.kind) {
      ChatItemKind.text => _Bubble(incoming: !mine, text: item.text, time: item.time),
      ChatItemKind.quote => _QuoteCard(
          item: item,
          mine: mine,
          onAccept: () => _accept(item, items),
          onDismiss: () => context.read<ChatController>().dismiss(_threadKey, item),
        ),
      ChatItemKind.appointment => _AppointmentCard(
          item: item,
          mine: mine,
          onAccept: () => _accept(item, items),
          onDismiss: () => context.read<ChatController>().dismiss(_threadKey, item),
        ),
      ChatItemKind.image => _ImageBubble(incoming: !mine, bytes: item.imageBytes!),
    };
  }

  Future<void> _sendPhoto(BuildContext context, bool isPro) async {
    final bytes = await pickImageBytes(context);
    if (bytes == null || !context.mounted) return;
    context.read<ChatController>().sendImage(_threadKey, fromClient: !isPro, bytes: bytes);
    _scrollToEnd();
  }

  Widget _inputBar(BuildContext context, bool isPro, String partnerFirst) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.paddingOf(context).bottom + 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFECF0F2))),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Send a quote or appointment',
            child: GestureDetector(
              onTap: () => _openComposerMenu(context, isPro),
              child: const Icon(Icons.add_circle_outline_rounded, size: 23, color: SL.teal),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(color: SL.bg, borderRadius: BorderRadius.circular(99)),
              child: TextField(
                controller: _composer,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(isPro),
                cursorColor: SL.teal,
                style: SL.manrope(13.5, weight: FontWeight.w600, color: SL.ink),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Message $partnerFirst…',
                  hintStyle: SL.manrope(13.5, color: SL.hint),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => _send(isPro),
            child: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
              child: const Icon(Icons.send_rounded, size: 17, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openComposerMenu(BuildContext context, bool isPro) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration:
                    BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
              ),
              const SizedBox(height: 14),
              _sheetAction(ctx, Icons.description_outlined, 'Send a quote',
                  'Propose a price for the job', () {
                Navigator.pop(ctx);
                _composeQuote(context, isPro);
              }),
              _sheetAction(ctx, Icons.calendar_today_outlined, 'Propose appointment',
                  'Suggest a date, time & address', () {
                Navigator.pop(ctx);
                _composeAppointment(context, isPro);
              }),
              _sheetAction(ctx, Icons.photo_camera_outlined, 'Send a photo', 'From your gallery', () {
                Navigator.pop(ctx);
                _sendPhoto(context, isPro);
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetAction(
      BuildContext context, IconData icon, String title, String subtitle, VoidCallback onTap) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .09), borderRadius: BorderRadius.circular(11)),
        child: Icon(icon, size: 18, color: SL.teal),
      ),
      title: Text(title, style: SL.manrope(13.5, weight: FontWeight.w800)),
      subtitle: Text(subtitle, style: SL.manrope(11.5, color: SL.hint)),
    );
  }

  Future<void> _composeQuote(BuildContext context, bool isPro) async {
    final title = TextEditingController(text: isPro ? 'Kitchen Sink Leak Repair' : '');
    final price = TextEditingController();
    var duration = _durations[1];
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration:
                        BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Send a quote', style: SL.sora(17)),
                const SizedBox(height: 4),
                Text('They can accept it right from the chat.',
                    style: SL.manrope(12.5, color: SL.muted)),
                const SizedBox(height: 16),
                const SLFieldLabel('Service'),
                SLTextField(
                  controller: title,
                  hint: 'e.g. Kitchen sink leak repair',
                  textCapitalization: TextCapitalization.sentences,
                  validator: (v) => Validators.required(v, 'Service'),
                ),
                const SizedBox(height: 14),
                const SLFieldLabel('Price'),
                SLTextField(
                  controller: price,
                  hint: '95',
                  prefixText: r'$ ',
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => Validators.amount(v, 'Price'),
                ),
                const SizedBox(height: 14),
                const SLFieldLabel('Estimated time'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in _durations)
                      SLPill(d, selected: d == duration, onTap: () => setSheet(() => duration = d)),
                  ],
                ),
                const SizedBox(height: 20),
                SLPrimaryButton('Send Quote', onTap: () {
                  if (!formKey.currentState!.validate()) return;
                  context.read<ChatController>().sendQuote(
                        _threadKey,
                        fromClient: !isPro,
                        title: title.text.trim(),
                        price: '\$${price.text.trim()}',
                        estTime: duration,
                      );
                  Navigator.pop(ctx);
                  slSnack(context, 'Quote sent');
                  _scrollToEnd();
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _composeAppointment(BuildContext context, bool isPro) async {
    final address = TextEditingController(
        text: context.read<AddressController>().defaultAddress?.line ??
            '142 Market St, San Francisco');
    var date = _dates.first;
    var time = _times.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape:
          const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration:
                      BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Propose an appointment', style: SL.sora(17)),
              const SizedBox(height: 4),
              Text('They can confirm it right from the chat.',
                  style: SL.manrope(12.5, color: SL.muted)),
              const SizedBox(height: 16),
              const SLFieldLabel('Date'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _dates)
                    SLPill(d, selected: d == date, onTap: () => setSheet(() => date = d)),
                ],
              ),
              const SizedBox(height: 14),
              const SLFieldLabel('Time'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _times)
                    SLPill(t, selected: t == time, onTap: () => setSheet(() => time = t)),
                ],
              ),
              const SizedBox(height: 14),
              const SLFieldLabel('Address'),
              SLTextField(controller: address, hint: 'Service address', fill: SL.bgSubtle),
              const SizedBox(height: 20),
              SLPrimaryButton('Propose Appointment', onTap: () {
                context.read<ChatController>().sendAppointment(
                      _threadKey,
                      fromClient: !isPro,
                      date: date,
                      timeRange: time,
                      address: address.text.trim(),
                    );
                Navigator.pop(ctx);
                slSnack(context, 'Appointment proposed');
                _scrollToEnd();
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.incoming, required this.text, required this.time});
  final bool incoming;
  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: incoming ? Colors.white : SL.teal,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(incoming ? 5 : 16),
            bottomRight: Radius.circular(incoming ? 16 : 5),
          ),
          boxShadow: incoming
              ? const [
                  BoxShadow(color: Color(0x1F082C34), blurRadius: 8, offset: Offset(0, 2), spreadRadius: -3),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: incoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Text(text, style: SL.manrope(13, color: incoming ? SL.ink : Colors.white, height: 1.5)),
            const SizedBox(height: 4),
            Text(time,
                style: SL.manrope(10, color: incoming ? SL.hint : Colors.white.withValues(alpha: .7))),
          ],
        ),
      ),
    );
  }
}

/// Renders a [ChatItem] of kind image as a photo bubble.
class _ImageBubble extends StatelessWidget {
  const _ImageBubble({required this.incoming, required this.bytes});
  final bool incoming;
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: ClipRRect(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(incoming ? 5 : 16),
          bottomRight: Radius.circular(incoming ? 16 : 5),
        ),
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .6),
          decoration: BoxDecoration(boxShadow: SL.cardShadowLg),
          child: Image.memory(bytes, fit: BoxFit.cover),
        ),
      ),
    );
  }
}

/// Renders a [ChatItem] of kind quote as a card: the recipient can accept it
/// (which creates a real booking); the sender sees a pending state instead.
class _QuoteCard extends StatelessWidget {
  const _QuoteCard(
      {required this.item, required this.mine, required this.onAccept, required this.onDismiss});
  final ChatItem item;
  final bool mine;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
          boxShadow: SL.cardShadowLg,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: SL.teal.withValues(alpha: .07),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.description_outlined, size: 15, color: SL.tealDeep),
                  const SizedBox(width: 8),
                  Text('Custom Quote',
                      style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
                  const Spacer(),
                  if (item.accepted) const Icon(Icons.check_circle_rounded, size: 16, color: SL.green),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title, style: SL.manrope(13.5, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text('Total estimate', style: SL.manrope(12.5, color: SL.muted))),
                      Text(item.price, style: SL.sora(15, weight: FontWeight.w800, color: SL.teal)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(child: Text('Estimated time', style: SL.manrope(12.5, color: SL.muted))),
                      Text(item.estTime, style: SL.manrope(12.5, weight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 11),
                  _actionRow(
                    accepted: item.accepted,
                    mine: mine,
                    acceptLabel: '✓ Accept Quote',
                    pendingLabel: 'Sent — awaiting response',
                    acceptedLabel: '✓ Accepted',
                    onAccept: onAccept,
                    onDismiss: onDismiss,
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

/// Renders a [ChatItem] of kind appointment as a card: the recipient can
/// confirm it (which creates a real booking); the sender sees a pending state.
class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard(
      {required this.item, required this.mine, required this.onAccept, required this.onDismiss});
  final ChatItem item;
  final bool mine;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
          boxShadow: SL.cardShadowLg,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: SL.teal.withValues(alpha: .07),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 15, color: SL.tealDeep),
                  const SizedBox(width: 8),
                  Text('Appointment Request',
                      style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
                  const Spacer(),
                  if (item.accepted) const Icon(Icons.check_circle_rounded, size: 16, color: SL.green),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.date, style: SL.manrope(12.5, weight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text(item.timeRange, style: SL.manrope(12.5, weight: FontWeight.w600, color: SL.muted)),
                  const SizedBox(height: 5),
                  Text(item.address, style: SL.manrope(12.5, weight: FontWeight.w600, color: SL.muted)),
                  const SizedBox(height: 11),
                  _actionRow(
                    accepted: item.accepted,
                    mine: mine,
                    acceptLabel: '✓ Confirm Appointment',
                    pendingLabel: 'Sent — awaiting confirmation',
                    acceptedLabel: '✓ Confirmed',
                    onAccept: onAccept,
                    onDismiss: onDismiss,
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

/// Shared action row for quote/appointment cards: accepted state, my-own
/// pending state, or (for the recipient) Accept + dismiss buttons.
Widget _actionRow({
  required bool accepted,
  required bool mine,
  required String acceptLabel,
  required String pendingLabel,
  required String acceptedLabel,
  required VoidCallback onAccept,
  required VoidCallback onDismiss,
}) {
  if (accepted) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration:
          BoxDecoration(color: SL.green.withValues(alpha: .08), borderRadius: BorderRadius.circular(10)),
      child: Text(acceptedLabel, style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.green)),
    );
  }
  if (mine) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(10)),
      child: Text(pendingLabel, style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.hint)),
    );
  }
  return Row(
    children: [
      Expanded(
        child: GestureDetector(
          onTap: onAccept,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(10)),
            child:
                Text(acceptLabel, style: SL.manrope(12.5, weight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: onDismiss,
        child: Container(
          width: 38,
          height: 38,
          decoration:
              BoxDecoration(border: Border.all(color: SL.border), borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.close_rounded, size: 16, color: SL.hint),
        ),
      ),
    ],
  );
}
