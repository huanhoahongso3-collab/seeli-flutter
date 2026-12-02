import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import 'components.dart';
import 'theme.dart';

class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.motion_photos_on_rounded, size: 12, color: Colors.white),
          SizedBox(width: 4),
          Text(
            'LIVE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class LivePhotoPlayer extends StatefulWidget {
  final Widget stillChild;
  final String? liveUrl;
  final String? liveFilePath;
  final bool autoPlay;

  const LivePhotoPlayer({
    super.key,
    required this.stillChild,
    this.liveUrl,
    this.liveFilePath,
    this.autoPlay = false,
  });

  @override
  State<LivePhotoPlayer> createState() => _LivePhotoPlayerState();
}

class _LivePhotoPlayerState extends State<LivePhotoPlayer> {
  VideoPlayerController? _controller;
  bool _playing = false;
  bool _ready = false;

  bool get _hasLive =>
      (widget.liveFilePath != null && widget.liveFilePath!.isNotEmpty) ||
      (widget.liveUrl != null && widget.liveUrl!.isNotEmpty);

  @override
  void initState() {
    super.initState();
    if (_hasLive) {
      _initVideo();
    }
  }

  Future<void> _initVideo() async {
    try {
      final ctrl = widget.liveFilePath != null
          ? VideoPlayerController.file(File(widget.liveFilePath!))
          : VideoPlayerController.networkUrl(Uri.parse(widget.liveUrl!));
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.setLooping(true);
      if (!mounted) return;
      setState(() => _ready = true);
      if (widget.autoPlay) {
        await ctrl.play();
        if (mounted) setState(() => _playing = true);
      }
    } catch (_) {}
  }

  Future<void> _startHold() async {
    if (!_ready || _controller == null) return;
    HapticFeedback.lightImpact();
    await _controller!.seekTo(Duration.zero);
    await _controller!.play();
    if (mounted) setState(() => _playing = true);
  }

  Future<void> _stopHold() async {
    if (_controller == null || widget.autoPlay) return;
    await _controller!.pause();
    await _controller!.seekTo(Duration.zero);
    if (mounted) setState(() => _playing = false);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_hasLive) return widget.stillChild;

    return GestureDetector(
      onLongPressStart: (_) => _startHold(),
      onLongPressEnd: (_) => _stopHold(),
      onLongPressCancel: _stopHold,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.stillChild,
          if (_ready && _playing && _controller != null)
            Positioned.fill(
              child: FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: _controller!.value.size.width,
                  height: _controller!.value.size.height,
                  child: VideoPlayer(_controller!),
                ),
              ),
            ),
          const Positioned(top: 10, left: 10, child: LiveBadge()),
        ],
      ),
    );
  }
}

class ShareTag extends StatelessWidget {
  final Audience? audience;
  const ShareTag({super.key, this.audience});

  @override
  Widget build(BuildContext context) {
    if (audience == null) return const SizedBox.shrink();
    final c = SeeliColors.of(context);
    final label = switch (audience!) {
      Audience.onlyMe => l10n('audience.onlyMe'),
      Audience.closeFriends => l10n('audience.close'),
      Audience.selected => l10n('audience.selected'),
      Audience.circle => l10n('audience.circle'),
      Audience.everyone => l10n('audience.public'),
    };
    return Capsule(
      text: label,
      background: c.greenPale,
      foreground: c.ink,
    );
  }
}
