import 'dart:developer';
import 'dart:math' hide log;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/call_provider_simple.dart';
import '../models/call_state.dart';

class CallScreen extends ConsumerWidget {
  const CallScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final callStateAsync = ref.watch(callStateProvider);
    final isMuted = ref.watch(isMutedProvider);
    final isSpeakerOn = ref.watch(isSpeakerOnProvider);
    final durationAsync = ref.watch(callDurationProvider);
    final targetUserId = ref.watch(targetUserIdProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF546E7A),
      body: SafeArea(
        child: callStateAsync.when(
          loading:
              () => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
          error:
              (err, _) => Center(
                child: Text(
                  'Error: $err',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          data: (state) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.screen_share_outlined,
                          color: Colors.white,
                        ),
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.chat_bubble_outline,
                          color: Colors.white,
                        ),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFB3E5FC),
                  ),
                  child: const Icon(
                    Icons.person,
                    size: 90,
                    color: Colors.white,
                  ),
                ),

                const SizedBox(height: 32),

                Text(
                  _getTitle(state, targetUserId),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w500,
                  ),
                ),

                if (state == CallState.incoming && (targetUserId?.isNotEmpty ?? false)) ...[
                  const SizedBox(height: 6),
                  Text(
                    targetUserId!,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 18,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const SizedBox(height: 12),

                durationAsync.when(
                  data:
                      (duration) => Text(
                        duration != null
                            ? _formatDuration(duration)
                            : _getStateText(state),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      ),
                  loading:
                      () => Text(
                        _getStateText(state),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      ),
                  error: (_, __) => const SizedBox(),
                ),

                const SizedBox(height: 32),

                if (state == CallState.connected) const AudioWaveform(),

                const Spacer(),

                if (state == CallState.incoming) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildRoundButton(
                          icon: Icons.close,
                          color: const Color(0xFFEF5350),
                          size: 70,
                          onPressed: () => _hangup(ref),
                        ),
                        _buildRoundButton(
                          icon: Icons.call,
                          color: const Color(0xFF66BB6A),
                          size: 70,
                          onPressed: () => _answer(ref),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildIconButton(
                          icon: isMuted ? Icons.mic_off : Icons.mic,
                          label: 'Mute\nmic',
                          onPressed: () => _toggleMute(ref),
                        ),
                        _buildIconButton(
                          icon: Icons.videocam,
                          label: 'Start video\ncall',
                          onPressed: () {},
                        ),
                        _buildIconButton(
                          icon:
                              isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                          label: 'Turn on\nspeaker',
                          onPressed: () => _toggleSpeaker(ref),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 40),

                  _buildRoundButton(
                    icon: Icons.close,
                    color: const Color(0xFFEF5350),
                    size: 80,
                    onPressed: () => _hangup(ref),
                  ),
                ],

                const SizedBox(height: 40),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(icon, color: Colors.white, size: 32),
          onPressed: onPressed,
          padding: EdgeInsets.zero,
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildRoundButton({
    required IconData icon,
    required Color color,
    required double size,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: color,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, color: Colors.white, size: size * 0.5),
        ),
      ),
    );
  }

  String _getTitle(CallState state, String? targetId) {
    if (state == CallState.incoming) {
      return 'Incoming Call';
    }
    if (targetId != null && targetId.isNotEmpty) {
      return targetId;
    }
    return 'Voice Call';
  }

  String _getStateText(CallState state) {
    switch (state) {
      case CallState.calling:
        return 'Calling...';
      case CallState.incoming:
        return 'Incoming...';
      case CallState.connecting:
        return 'Connecting...';
      case CallState.connected:
        return '';
      case CallState.idle:
        return 'Call Ended';
      case CallState.error:
        return 'Error';
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  void _answer(WidgetRef ref) {
    log('[CallScreen] Answering call');
    final service = ref.read(agoraServiceProvider);
    service.answerCall();
  }

  void _hangup(WidgetRef ref) {
    log('[CallScreen] Hanging up call');
    final service = ref.read(agoraServiceProvider);
    service.hangup();
  }

  void _toggleMute(WidgetRef ref) {
    log('[CallScreen] Toggling mute');
    final service = ref.read(agoraServiceProvider);
    service.toggleMute();
  }

  void _toggleSpeaker(WidgetRef ref) {
    log('[CallScreen] Toggling speaker');
    final service = ref.read(agoraServiceProvider);
    service.toggleSpeaker();
  }
}

class AudioWaveform extends StatefulWidget {
  const AudioWaveform({super.key});

  @override
  State<AudioWaveform> createState() => _AudioWaveformState();
}

class _AudioWaveformState extends State<AudioWaveform>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(7, (index) {
            final phase = (index - 3).abs() / 3.0;
            final animValue = sin((_controller.value * 2 * pi) - (phase * pi));
            final height = 4 + (animValue.abs() * 20);

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: 4,
              height: height,
              decoration: BoxDecoration(
                color: const Color(0xFF4DD0E1),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}
