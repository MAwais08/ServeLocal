import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/notification_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Notifications — the signed-in user's real feed (`GET /notifications`).
/// Shared by the client Account tab and the worker Profile tab.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationController>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<NotificationController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Notifications',
              trailing: GestureDetector(
                onTap: c.unreadCount == 0 ? null : c.markAllRead,
                child: Text(c.unreadCount == 0 ? 'All read' : 'Mark all read',
                    style: SL.manrope(12,
                        weight: FontWeight.w800, color: Colors.white.withValues(alpha: .85))),
              ),
            ),
            Expanded(child: _body(c)),
          ],
        ),
      ),
    );
  }

  /// Marks the row read, then opens what it is about: the chat for a message,
  /// the booking for a booking event. Other kinds (e.g. a resolved report) only mark read.
  Future<void> _open(NotificationController c, AppNotification n) async {
    c.markRead(n);
    final nav = Navigator.of(context);
    final senderId = n.data['senderId'] as String?;
    if (n.type == 'new_message' && senderId != null && senderId.isNotEmpty) {
      nav.pushNamed(Routes.chat, arguments: {'otherUserId': senderId, 'partnerName': n.title});
      return;
    }
    final bookingId = n.data['bookingId'] as String?;
    if (bookingId == null || bookingId.isEmpty) return;
    final bookings = context.read<BookingController>();
    Booking? find() {
      for (final b in bookings.bookings) {
        if (b.id == bookingId) return b;
      }
      return null;
    }

    var booking = find();
    if (booking == null) {
      await bookings.loadBookings();
      if (!mounted) return;
      booking = find();
    }
    if (booking == null) {
      slSnack(context, 'This booking is no longer available', icon: Icons.info_outline);
      return;
    }
    if (context.read<SessionState>().isPro) {
      // A request waiting for an answer belongs on the Jobs list, where Accept/Decline live.
      if (booking.status == BookingStatus.pending) {
        nav.pushNamed(Routes.workerJobs);
      } else {
        nav.pushNamed(Routes.workerJobDetail, arguments: booking);
      }
    } else {
      bookings.select(booking);
      nav.pushNamed(Routes.bookingDetail);
    }
  }

  Widget _body(NotificationController c) {
    if (c.isLoading && c.items.isEmpty) return const Center(child: CircularProgressIndicator());
    if (c.errorMessage != null && c.items.isEmpty) {
      return SLEmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Could not load notifications',
        subtitle: c.errorMessage!,
        action: SLOutlineButton('Try again', onTap: c.load),
      );
    }
    if (c.items.isEmpty) {
      return const SLEmptyState(
        icon: Icons.notifications_none_rounded,
        title: 'Nothing yet',
        subtitle: 'Booking updates and messages will show up here.',
      );
    }
    return RefreshIndicator(
      onRefresh: c.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(SL.rCardLg),
              boxShadow: SL.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < c.items.length; i++)
                  _NotifRow(item: c.items[i], divider: i != c.items.length - 1, onTap: () => _open(c, c.items[i])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _iconFor(String type) {
  if (type == 'new_message') return Icons.chat_bubble_outline_rounded;
  if (type.endsWith('declined') || type.endsWith('cancelled')) return Icons.event_busy_outlined;
  if (type.endsWith('accepted') || type == 'booking_completed') return Icons.check_circle_outline_rounded;
  if (type.startsWith('booking')) return Icons.event_note_outlined;
  return Icons.notifications_none_rounded;
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  if (d.inDays < 7) return '${d.inDays}d ago';
  return '${t.month}/${t.day}/${t.year}';
}

class _NotifRow extends StatelessWidget {
  const _NotifRow({required this.item, required this.divider, required this.onTap});
  final AppNotification item;
  final bool divider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: item.read ? Colors.transparent : const Color(0x180097A7),
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: SL.teal.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(_iconFor(item.type), size: 17, color: SL.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(item.title,
                          style: SL.manrope(13, weight: FontWeight.w800, height: 1.4)),
                    ),
                    const SizedBox(width: 8),
                    Text(_ago(item.createdAt), style: SL.manrope(10.5, color: SL.hint)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(item.body, style: SL.manrope(12, color: SL.muted, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}
