import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/chat_service.dart' show chatDayLabel, sameChatDay;
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 05 — Chat. One real conversation per pair of users, resolved via
/// [ChatController.open] from the [otherUserId] the caller supplies (see
/// Task 5's navigation call sites). Either side can send a price quote from
/// the composer's "+" menu; the recipient accepting one hands off to the
/// booking-confirm flow via [BookingController.draft].
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  bool _initialized = false;
  // Chat is REST-only (no push/socket), so an open thread polls for new messages.
  Timer? _poll;
  String? _otherUserId;
  String _partnerName = 'User';
  String? _partnerTrade;

  final _composer = TextEditingController();
  final _scroll = ScrollController();
  String? _lastSig;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map) {
        _otherUserId = args['otherUserId'] as String?;
        _partnerName = (args['partnerName'] as String?) ?? 'User';
        _partnerTrade = args['partnerTrade'] as String?;
      }
      _initialized = true;
      final id = _otherUserId;
      if (id != null && id.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final session = context.read<SessionState>();
          context
              .read<ChatController>()
              .open(id, currentUserId: session.user?.id ?? '', isPro: session.isPro);
          _poll = Timer.periodic(const Duration(seconds: 4), (_) {
            if (mounted) context.read<ChatController>().refresh();
          });
        });
      }
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _composer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// A reader parked at the bottom should see a newly arrived message.
  void _followNewest(List<ChatItem> items) {
    final last = items.isEmpty ? null : items.last;
    final sig = last == null ? "" : "${last.sentAt}|${last.kind}|${last.text}|${last.refId}";
    final first = _lastSig == null;
    final changed = sig != _lastSig;
    final near = !_scroll.hasClients || _scroll.position.maxScrollExtent - _scroll.offset < 160;
    _lastSig = sig;
    if (!first && changed && near) _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  /// Surfaces the controller's recorded failure (e.g. no conversation was ever
  /// resolved) as a toast. Callers bail out after calling it.
  void _snackControllerError(String fallback) {
    final message = context.read<ChatController>().errorMessage ?? fallback;
    slSnack(context, message, icon: Icons.error_outline);
  }

  Future<void> _send() async {
    final text = _composer.text.trim();
    if (text.isEmpty) return;
    try {
      final sent = await context.read<ChatController>().sendText(text);
      if (!mounted) return;
      if (!sent) {
        // Keep the typed text in the field — the user shouldn't lose it just
        // because the conversation never opened.
        _snackControllerError('Message not sent.');
        return;
      }
      _composer.clear();
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      slSnack(context, formatUserFriendlyError(e, fallback: 'Failed to send message.'),
          icon: Icons.error_outline);
    }
  }

  String _initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    return parts.length == 1
        ? parts.first.substring(0, 1).toUpperCase()
        : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  /// Populates the booking draft from an accepted quote and hands off to the
  /// booking-confirm flow. Shared by "Accept Quote" (which accepts the quote
  /// first) and by the "Continue to booking" recovery affordance shown on a
  /// quote that is already ACCEPTED but never became a booking.
  void _startBookingFrom(ChatItem item) {
    if (item.hasBooking || context.read<BookingController>().isQuoteBooked(item.refId)) {
      slSnack(context, 'A booking request has already been submitted for this quote.',
          icon: Icons.info_outline);
      return;
    }
    final session = context.read<SessionState>();
    final booking = context.read<BookingController>();
    final pro = Pro(
      id: _otherUserId ?? '',
      name: _partnerName,
      initials: _initialsOf(_partnerName),
      gradient: session.isPro ? SL.avatarOrange : SL.avatarTeal,
      trade: _partnerTrade ?? 'Service Pro',
      rating: '0.0',
      reviews: '0 reviews',
      distance: '',
      response: '',
      price: item.price,
      bio: '',
    );
    booking.startFor(pro);
    booking.update((d) {
      // A quote from a posted job is booked as that job (its own title and description);
      // otherwise fall back to the quote's message. The issue field caps at 60 chars.
      final issue = (item.jobTitle != null && item.jobTitle!.trim().isNotEmpty) ? item.jobTitle!.trim() : item.title;
      d.issueType = issue.isEmpty ? 'Service visit' : (issue.length > 60 ? '${issue.substring(0, 57)}...' : issue);
      d.description = (item.jobDescription != null && item.jobDescription!.trim().isNotEmpty)
          ? item.jobDescription!.trim()
          : item.title;
      d.visitFee = double.tryParse(item.price.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
      d.repairEst = 0;
      d.quoteId = item.refId;
      d.address = context.read<AddressController>().defaultAddress?.line ?? d.address;
      if (item.date.isNotEmpty) d.dateLabel = item.date;
      // The formatted dateLabel alone is not enough: submitBooking only
      // keyword-parses it ("today"/"tomorrow") as a fallback, so a quote
      // proposing a real date would otherwise be booked for tomorrow.
      if (item.proposedAt != null) d.selectedDateTime = item.proposedAt;
    });
    // Review's Edit buttons pop back into the wizard, so a quote missing its
    // date or address must enter the wizard (date step) rather than land on Review.
    final complete = item.proposedAt != null && booking.draft.address.trim().isNotEmpty;
    Navigator.pushNamed(context, complete ? Routes.bookingConfirm : Routes.bookingTime);
  }

  Future<void> _accept(ChatItem item) async {
    try {
      final accepted = await context.read<ChatController>().acceptQuote(item);
      if (!mounted) return;
      if (!accepted) {
        _snackControllerError('Quote not accepted.');
        return;
      }
      _startBookingFrom(item);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, formatUserFriendlyError(e, fallback: 'Failed to accept quote.'),
          icon: Icons.error_outline);
    }
  }

  Future<void> _decline(ChatItem item) async {
    try {
      final declined = await context.read<ChatController>().declineQuote(item);
      if (!mounted) return;
      if (!declined) _snackControllerError('Quote not declined.');
    } catch (e) {
      if (!mounted) return;
      slSnack(context, formatUserFriendlyError(e, fallback: 'Failed to decline quote.'),
          icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final chat = context.watch<ChatController>();
    final items = chat.items;
    _followNewest(items);
    final partnerInitials = _initialsOf(_partnerName);
    final partnerGradient = isPro ? SL.avatarOrange : SL.avatarTeal;
    final partnerFirst = _partnerName.split(' ').first;
    final hasConversation = _otherUserId != null && _otherUserId!.isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _header(context, _partnerName, partnerInitials, partnerGradient),
            if (!hasConversation)
              const Expanded(
                child: SLEmptyState(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: 'Conversation unavailable',
                  subtitle: "This conversation can't be opened from here yet.",
                ),
              )
            else ...[
              Expanded(
                child: chat.isLoading && items.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: SL.teal))
                    : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        children: [
                          if (chat.hasOlder)
                            Center(
                              child: TextButton(
                                onPressed: chat.isLoadingOlder ? null : () => chat.loadOlder(),
                                child: Text(chat.isLoadingOlder ? 'Loading…' : 'Load earlier messages',
                                    style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                              ),
                            ),
                          for (var i = 0; i < items.length; i++) ...[
                            // A chat can span days but each bubble only shows a time of day, so mark where the day changes.
                            if (items[i].sentAt != null &&
                                (i == 0 || items[i - 1].sentAt == null || !sameChatDay(items[i - 1].sentAt!, items[i].sentAt!)))
                              _DaySeparator(chatDayLabel(items[i].sentAt!))
                            else if (i > 0)
                              const SizedBox(height: 10),
                            _item(context, items[i], isPro),
                          ],
                        ],
                      ),
              ),
              _inputBar(context, partnerFirst),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String name, String initials, Gradient gradient) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.inkHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22)),
        child: CustomPaint(
          painter: const SLDottedTexturePainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 12, 18, 14),
            child: Row(
              children: [
                const SLBackButton(),
                const SizedBox(width: 11),
                SLAvatar(initials, gradient: gradient, size: 40, fontSize: 13),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(name, style: SL.manrope(14.5, weight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, ChatItem item, bool isPro) {
    final mine = item.fromClient != isPro;
    return switch (item.kind) {
      ChatItemKind.text => _Bubble(incoming: !mine, text: item.text, time: item.time),
      ChatItemKind.quote => _QuoteCard(
          item: item,
          mine: mine,
          // Only a client can turn an accepted quote into a booking (the
          // backend derives "the worker" as whichever participant isn't the
          // caller), so accept/continue are gated on the viewer's role.
          viewerIsClient: !isPro,
          onAccept: () => _accept(item),
          onDecline: () => _decline(item),
          onContinue: () => _startBookingFrom(item),
        ),
      ChatItemKind.image => _ImageBubble(incoming: !mine, url: item.imageUrl!, time: item.time),
      ChatItemKind.offer => _OfferCard(item: item, mine: mine),
    };
  }

  Future<void> _sendPhoto(BuildContext context) async {
    final bytes = await pickImageBytes(context);
    if (bytes == null || !context.mounted) return;
    try {
      final sent = await context.read<ChatController>().sendImage(bytes, 'photo.jpg');
      if (!context.mounted) return;
      if (!sent) {
        _snackControllerError('Photo not sent.');
        return;
      }
      _scrollToEnd();
    } catch (e) {
      if (!context.mounted) return;
      slSnack(context, 'Failed to send photo: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
          icon: Icons.error_outline);
    }
  }

  Widget _inputBar(BuildContext context, String partnerFirst) {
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
            label: 'Send a quote or photo',
            child: GestureDetector(
              onTap: () => _openComposerMenu(context),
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
                onSubmitted: (_) => _send(),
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
            onTap: _send,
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

  Future<void> _openComposerMenu(BuildContext context) async {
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
                _composeQuote(context);
              }),
              _sheetAction(ctx, Icons.photo_camera_outlined, 'Send a photo', 'From your gallery', () {
                Navigator.pop(ctx);
                _sendPhoto(context);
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

  Future<void> _composeQuote(BuildContext context) async {
    final description = TextEditingController();
    final price = TextEditingController();
    var includeDateTime = false;
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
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
                const SLFieldLabel('Description (optional)'),
                SLTextField(
                  controller: description,
                  hint: 'e.g. Kitchen sink leak repair',
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => setSheet(() => includeDateTime = !includeDateTime),
                  child: Row(
                    children: [
                      SLCheckbox(checked: includeDateTime),
                      const SizedBox(width: 10),
                      Text('Suggest a date & time (optional)',
                          style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.ink)),
                    ],
                  ),
                ),
                if (includeDateTime) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: selectedDate ?? now,
                              firstDate: now,
                              lastDate: now.add(const Duration(days: 90)),
                            );
                            if (picked != null) setSheet(() => selectedDate = picked);
                          },
                          child: _pickerField(
                            Icons.calendar_today_outlined,
                            selectedDate == null
                                ? 'Pick a date'
                                : '${selectedDate!.month}/${selectedDate!.day}/${selectedDate!.year}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            final picked =
                                await showTimePicker(context: ctx, initialTime: selectedTime ?? TimeOfDay.now());
                            if (picked != null) setSheet(() => selectedTime = picked);
                          },
                          child: _pickerField(
                            Icons.access_time_rounded,
                            selectedTime == null ? 'Pick a time' : selectedTime!.format(ctx),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                SLPrimaryButton('Send Quote', onTap: () async {
                  if (!formKey.currentState!.validate()) return;
                  final priceVal = double.tryParse(price.text.trim()) ?? 0;
                  String? proposedAtIso;
                  if (includeDateTime && selectedDate != null) {
                    final t = selectedTime ?? const TimeOfDay(hour: 10, minute: 0);
                    final combined = DateTime(
                        selectedDate!.year, selectedDate!.month, selectedDate!.day, t.hour, t.minute);
                    proposedAtIso = combined.toUtc().toIso8601String();
                  }
                  Navigator.pop(ctx);
                  try {
                    final sent = await context.read<ChatController>().sendQuote(
                          price: priceVal,
                          message: description.text.trim().isEmpty ? null : description.text.trim(),
                          proposedAtIso: proposedAtIso,
                        );
                    if (!context.mounted) return;
                    if (!sent) {
                      _snackControllerError('Quote not sent.');
                      return;
                    }
                    slSnack(context, 'Quote sent');
                    _scrollToEnd();
                  } catch (e) {
                    if (!context.mounted) return;
                    slSnack(context,
                        'Failed to send quote: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
                        icon: Icons.error_outline);
                  }
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pickerField(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: SL.bgSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SL.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: SL.teal),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: SL.manrope(12.5, weight: FontWeight.w700))),
        ],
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

/// Renders a [ChatItem] of kind image as a photo bubble, fetched from the
/// backend by URL (Cloudinary) rather than held as raw bytes.
class _ImageBubble extends StatelessWidget {
  const _ImageBubble({required this.incoming, required this.url, required this.time});
  final bool incoming;
  final String url;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: Column(
        crossAxisAlignment: incoming ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(incoming ? 5 : 16),
              bottomRight: Radius.circular(incoming ? 16 : 5),
            ),
            child: Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .6),
              decoration: BoxDecoration(boxShadow: SL.cardShadowLg),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(color: SL.teal))),
                errorBuilder: (context, error, stack) =>
                    const SizedBox(height: 120, child: Center(child: Icon(Icons.broken_image_outlined, color: SL.hint))),
              ),
            ),
          ),
          if (time.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3, left: 4, right: 4),
              child: Text(time, style: SL.manrope(10.5, color: SL.hint)),
            ),
        ],
      ),
    );
  }
}

/// Renders a [ChatItem] of kind quote as a card: a client recipient can accept
/// or decline it (accepting hands off to booking-confirm); a worker recipient
/// can only decline, since booking creation is client-only; the sender sees a
/// pending state; a declined/superseded quote shows a closed state instead.
/// An already-ACCEPTED quote offers the client a "Continue to booking" retry.
class _QuoteCard extends StatelessWidget {
  const _QuoteCard({
    required this.item,
    required this.mine,
    required this.viewerIsClient,
    required this.onAccept,
    required this.onDecline,
    required this.onContinue,
  });
  final ChatItem item;
  final bool mine;
  final bool viewerIsClient;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final isBooked = item.hasBooking || context.watch<BookingController>().isQuoteBooked(item.refId);
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SL.rCardLg),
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
                  if (item.accepted || isBooked) const Icon(Icons.check_circle_rounded, size: 16, color: SL.green),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.jobTitle != null && item.jobTitle!.isNotEmpty) ...[
                    Text('Job: ${item.jobTitle}', style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.muted)),
                    const SizedBox(height: 4),
                  ],
                  Text(item.price, style: SL.sora(20, weight: FontWeight.w800, color: SL.teal)),
                  // A quote from a posted job repeats the offer card above it; show its message only otherwise.
                  if (item.title.isNotEmpty && (item.jobTitle == null || item.jobTitle!.isEmpty)) ...[
                    const SizedBox(height: 6),
                    Text(item.title, style: SL.manrope(13, color: SL.body, height: 1.4)),
                  ],
                  if (item.date.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.event_outlined, size: 13, color: SL.muted),
                        const SizedBox(width: 5),
                        Text(item.date, style: SL.manrope(12, color: SL.muted)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 11),
                  _actionRow(
                    accepted: item.accepted,
                    closed: item.closed,
                    mine: mine,
                    viewerIsClient: viewerIsClient,
                    hasBooking: isBooked,
                    onAccept: onAccept,
                    onDecline: onDecline,
                    onContinue: onContinue,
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

/// A full-width informational strip (the "nothing to do here" quote states).
Widget _quoteNotice(String label, {Color? background, Color? foreground}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
    alignment: Alignment.center,
    decoration:
        BoxDecoration(color: background ?? SL.bgSubtle, borderRadius: BorderRadius.circular(10)),
    child: Text(label,
        textAlign: TextAlign.center,
        style: SL.manrope(12.5, weight: FontWeight.w700, color: foreground ?? SL.hint)),
  );
}

Widget _quoteDeclineButton(VoidCallback onDecline) {
  return Semantics(
    button: true,
    label: 'Decline quote',
    child: GestureDetector(
      onTap: onDecline,
      child: Container(
        width: 38,
        height: 38,
        decoration:
            BoxDecoration(border: Border.all(color: SL.border), borderRadius: BorderRadius.circular(10)),
        child: const Icon(Icons.close_rounded, size: 16, color: SL.hint),
      ),
    ),
  );
}

/// Shared action row for a quote card. The states, in order:
/// accepted (plus a client-only "Continue to booking" retry, since an accepted
/// quote whose booking never got created is otherwise a dead end);
/// declined/superseded ("closed"); my-own pending state; a worker recipient
/// (decline only — a worker can never create the booking, so letting them
/// accept would strand the quote as permanently ACCEPTED with no booking);
/// and finally a client recipient's Accept + Decline.
Widget _actionRow({
  required bool accepted,
  required bool closed,
  required bool mine,
  required bool viewerIsClient,
  required bool hasBooking,
  required VoidCallback onAccept,
  required VoidCallback onDecline,
  required VoidCallback onContinue,
}) {
  if (hasBooking) {
    return _quoteNotice('✓ Booking request sent',
        background: SL.green.withValues(alpha: .08), foreground: SL.green);
  }
  if (accepted) {
    final banner = _quoteNotice('✓ Accepted',
        background: SL.green.withValues(alpha: .08), foreground: SL.green);
    if (!viewerIsClient) return banner;
    return Column(
      children: [
        banner,
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: 'Continue to booking',
          child: GestureDetector(
            onTap: onContinue,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SL.teal, width: 1.4),
              ),
              child: Text('Continue to booking',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            ),
          ),
        ),
      ],
    );
  }
  if (closed) {
    return _quoteNotice('No longer active');
  }
  if (mine) {
    return _quoteNotice('Sent — awaiting response');
  }
  if (!viewerIsClient) {
    return Row(
      children: [
        Expanded(child: _quoteNotice('The client accepts this from their side')),
        const SizedBox(width: 8),
        _quoteDeclineButton(onDecline),
      ],
    );
  }
  return Row(
    children: [
      Expanded(
        child: Semantics(
          button: true,
          label: 'Accept quote',
          child: GestureDetector(
            onTap: onAccept,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(10)),
              child: Text('✓ Accept Quote', style: SL.manrope(12.5, weight: FontWeight.w800, color: Colors.white)),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      _quoteDeclineButton(onDecline),
    ],
  );
}

/// A pro's offer on a posted job, as it appears in the chat. The client accepts or
/// declines it from the job's offers screen; this card only reflects its status.
class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.item, required this.mine});
  final ChatItem item;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (item.quoteStatus) {
      'ACCEPTED' => ('✓ Accepted', SL.green),
      'DECLINED' => ('Declined', SL.red),
      _ => (mine ? 'Awaiting the client' : 'Review it in your job post', SL.muted),
    };
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .86),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SL.rCardLg),
          border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
          boxShadow: SL.cardShadowLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.local_offer_outlined, size: 15, color: SL.tealDeep),
                const SizedBox(width: 8),
                Text('Offer on a job', style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(item.price, style: SL.sora(20, weight: FontWeight.w800, color: SL.teal)),
                if (item.text.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text('· ${item.text}', style: SL.manrope(12.5, color: SL.muted)),
                ],
              ],
            ),
            if (item.title.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(item.title, style: SL.manrope(13, color: SL.body, height: 1.4)),
            ],
            const SizedBox(height: 8),
            Text(label, style: SL.manrope(12, weight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }
}

/// A centred "Today" / "Yesterday" / "Mon 9 Nov" pill between messages from different days.
class _DaySeparator extends StatelessWidget {
  const _DaySeparator(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: SL.teal.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(label, style: SL.manrope(11, weight: FontWeight.w700, color: SL.tealDeep)),
        ),
      ),
    );
  }
}
