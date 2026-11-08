import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/nav_bars.dart';

/// G — Messages Inbox (interactive tabs + live search). Role-aware: clients
/// see their pro conversations, pros (workers) see their client conversations
/// — same screen, different source list and bottom nav.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  int _tab = 0;
  bool _searching = false;
  final _query = TextEditingController();

  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ChatController>().loadInbox();
    });
    // REST-only chat: keep the inbox (and its unread badges) fresh while it is on screen.
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted) context.read<ChatController>().loadInbox();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    _query.dispose();
    super.dispose();
  }

  List<ChatThread> _filtered(List<ChatThread> all) {
    var list = switch (_tab) {
      1 => all.where((t) => t.unread > 0).toList(),
      2 => all.where((t) => t.isBooking).toList(),
      _ => all,
    };
    final q = _query.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((t) =>
              t.name.toLowerCase().contains(q) ||
              t.trade.toLowerCase().contains(q) ||
              t.preview.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _query.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final chat = context.watch<ChatController>();
    final all = chat.threads;
    final shown = _filtered(all);
    final unreadCount = all.where((t) => t.unread > 0).length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: SL.inkHeaderGradient,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
                    child: CustomPaint(
                      painter: const SLDottedTexturePainter(),
                      child: Padding(
                        padding:
                            EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('Messages',
                                      style: SL.sora(21, color: Colors.white, spacing: -.4)),
                                ),
                                Semantics(
                                  button: true,
                                  label: _searching ? 'Close search' : 'Search conversations',
                                  child: GestureDetector(
                                    onTap: _toggleSearch,
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.white.withValues(alpha: _searching ? .26 : .14),
                                      ),
                                      child: Icon(_searching ? Icons.close_rounded : Icons.search_rounded,
                                          size: 17, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            if (_searching)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .16),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.search_rounded, size: 16, color: Colors.white70),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _query,
                                        autofocus: true,
                                        onChanged: (_) => setState(() {}),
                                        cursorColor: Colors.white,
                                        style:
                                            SL.manrope(13.5, weight: FontWeight.w600, color: Colors.white),
                                        decoration: InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          hintText: isPro ? 'Search clients…' : 'Search pros…',
                                          hintStyle:
                                              SL.manrope(13.5, color: Colors.white.withValues(alpha: .65)),
                                          contentPadding: const EdgeInsets.symmetric(vertical: 11),
                                        ),
                                      ),
                                    ),
                                    if (_query.text.isNotEmpty)
                                      GestureDetector(
                                        onTap: () => setState(() => _query.clear()),
                                        child:
                                            const Icon(Icons.cancel_rounded, size: 16, color: Colors.white70),
                                      ),
                                  ],
                                ),
                              )
                            else
                              Row(
                                children: [
                                  SLHeaderPill('All',
                                      selected: _tab == 0, onTap: () => setState(() => _tab = 0)),
                                  const SizedBox(width: 8),
                                  SLHeaderPill('Unread $unreadCount',
                                      selected: _tab == 1, onTap: () => setState(() => _tab = 1)),
                                  const SizedBox(width: 8),
                                  SLHeaderPill('Bookings',
                                      selected: _tab == 2, onTap: () => setState(() => _tab = 2)),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: _body(context, chat, shown)),
              ],
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: isPro
                  ? const WorkerNavBar(active: WorkerTab.chats)
                  : const ClientNavBar(active: ClientTab.chats),
            ),
          ],
        ),
      ),
    );
  }

  /// Inbox body: a first-load spinner, a load-failure notice, the filtered /
  /// searched thread list, or a "nothing here" empty state. The populated list
  /// pulls to refresh — there is no polling.
  Widget _body(BuildContext context, ChatController chat, List<ChatThread> shown) {
    if (chat.isLoadingInbox && chat.threads.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: SL.teal));
    }
    if (chat.inboxError != null && chat.threads.isEmpty) {
      return SLEmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load messages",
        subtitle: chat.inboxError,
      );
    }
    if (shown.isEmpty) {
      return SLEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No conversations found',
        subtitle: _query.text.trim().isEmpty
            ? 'New messages will show up here.'
            : 'Try a different name or keyword.',
      );
    }
    return RefreshIndicator(
      color: SL.teal,
      onRefresh: () => context.read<ChatController>().loadInbox(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 110),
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
                for (var i = 0; i < shown.length; i++)
                  _ThreadRow(thread: shown[i], divider: i != shown.length - 1),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThreadRow extends StatelessWidget {
  const _ThreadRow({required this.thread, required this.divider});
  final ChatThread thread;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.pushNamed(
        context,
        Routes.chat,
        arguments: {
          'otherUserId': thread.otherUserId,
          'partnerName': thread.name,
          'partnerTrade': thread.trade,
        },
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
        ),
        child: Row(
          children: [
            Stack(
              children: [
                SLAvatar(thread.initials, gradient: thread.gradient, size: 48),
                // Presence is not tracked by the backend yet; never show a status dot that cannot be true.
                if (thread.online)
                  Positioned(
                    bottom: 1,
                    right: 1,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: SL.greenDot,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(thread.name,
                            style: SL.manrope(14, weight: FontWeight.w800),
                            overflow: TextOverflow.ellipsis),
                      ),
                      Text(thread.when, style: SL.manrope(11, color: SL.hint)),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(thread.trade,
                      style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                  const SizedBox(height: 2),
                  Text(
                    thread.preview,
                    overflow: TextOverflow.ellipsis,
                    style: SL.manrope(12.5,
                        weight: thread.unread > 0 ? FontWeight.w700 : FontWeight.w500,
                        color: thread.unread > 0 ? SL.ink : SL.hint),
                  ),
                ],
              ),
            ),
            if (thread.unread > 0) ...[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
                child: Text('${thread.unread}',
                    style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
