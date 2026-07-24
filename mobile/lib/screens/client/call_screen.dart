import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Mock in-app voice call (chat's call icon). There's no real telephony
/// backend, so this simulates the UX: ringing → auto-answer → a live timer,
/// with cosmetic mute/speaker toggles and a real End Call that returns to chat.
class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  bool _connected = false;
  bool _muted = false;
  bool _speaker = false;
  int _seconds = 0;
  Timer? _ticker;
  Timer? _ringTimer;

  @override
  void initState() {
    super.initState();
    _ringTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() => _connected = true);
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
    });
  }

  @override
  void dispose() {
    _ringTimer?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  String get _elapsed {
    final m = (_seconds ~/ 60).toString().padLeft(2, '0');
    final s = (_seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isPro = context.watch<SessionState>().isPro;
    final name = isPro ? 'Jenna Torres' : 'Marcus Johnson';
    final initials = isPro ? 'JT' : 'MJ';
    final gradient = isPro ? SL.avatarOrange : SL.avatarTeal;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.navy,
        body: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 48),
              SLAvatar(initials, gradient: gradient, size: 108, fontSize: 34),
              const SizedBox(height: 22),
              Text(name, style: SL.sora(22, color: Colors.white)),
              const SizedBox(height: 8),
              Text(
                _connected ? _elapsed : 'Calling…',
                style: SL.manrope(14, color: Colors.white.withValues(alpha: .75)),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _roundButton(
                      icon: _muted ? Icons.mic_off_rounded : Icons.mic_none_rounded,
                      active: _muted,
                      onTap: () {
                        setState(() => _muted = !_muted);
                        slSnack(context, _muted ? 'Microphone muted' : 'Microphone unmuted',
                            icon: Icons.mic_none_rounded);
                      },
                    ),
                    _roundButton(
                      icon: Icons.volume_up_rounded,
                      active: _speaker,
                      onTap: () {
                        setState(() => _speaker = !_speaker);
                        slSnack(context, _speaker ? 'Speaker on' : 'Speaker off',
                            icon: Icons.volume_up_rounded);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 34),
              GestureDetector(
                onTap: () => Navigator.maybePop(context),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: SL.red, shape: BoxShape.circle),
                  child: const Icon(Icons.call_end_rounded, size: 28, color: Colors.white),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundButton({required IconData icon, required bool active, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.white.withValues(alpha: .14),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 24, color: active ? SL.navy : Colors.white),
      ),
    );
  }
}
