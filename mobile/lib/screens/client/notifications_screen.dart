import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// K — Notifications. "Mark all read" clears the unread highlighting.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _allRead = false;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Notifications',
              trailing: GestureDetector(
                onTap: _allRead
                    ? null
                    : () {
                        setState(() => _allRead = true);
                        slSnack(context, 'All notifications marked as read');
                      },
                child: Text(_allRead ? 'All read' : 'Mark all read',
                    style: SL.manrope(12,
                        weight: FontWeight.w800, color: Colors.white.withValues(alpha: .85))),
              ),
            ),
            Expanded(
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
                        for (var i = 0; i < MockData.notifications.length; i++)
                          _NotifRow(
                            item: MockData.notifications[i],
                            unread: !_allRead && MockData.notifications[i].unread,
                            divider: i != MockData.notifications.length - 1,
                          ),
                      ],
                    ),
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

class _NotifRow extends StatelessWidget {
  const _NotifRow({required this.item, required this.unread, required this.divider});
  final NotificationItem item;
  final bool unread;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: unread ? const Color(0x0A0097A7) : Colors.transparent,
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: item.tint, borderRadius: BorderRadius.circular(11)),
            child: Icon(item.icon, size: 17, color: item.iconColor),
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
                    Text(item.when, style: SL.manrope(10.5, color: SL.hint)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(item.body, style: SL.manrope(12, color: SL.muted, height: 1.45)),
                if (item.action != null) ...[
                  const SizedBox(height: 5),
                  Text(item.action!,
                      style: SL.manrope(12, weight: FontWeight.w700, color: SL.teal)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
