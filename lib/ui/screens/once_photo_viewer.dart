import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../../core/services.dart';
import '../landscape.dart';
import '../live_photo.dart';
import '../theme.dart';

class OncePhotoViewer extends StatefulWidget {
  final FriendPost post;
  final Uint8List imageBytes;
  final String? liveFilePath;

  const OncePhotoViewer({
    super.key,
    required this.post,
    required this.imageBytes,
    this.liveFilePath,
  });

  @override
  State<OncePhotoViewer> createState() => _OncePhotoViewerState();
}

class _OncePhotoViewerState extends State<OncePhotoViewer>
    with WidgetsBindingObserver {
  final TransformationController _transformCtrl = TransformationController();
  bool _hiddenForPrivacy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ScreenshotShield.setSecure(true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && mounted) {
      Navigator.of(context).maybePop();
      return;
    }
    final hide = state != AppLifecycleState.resumed;
    if (hide != _hiddenForPrivacy && mounted) {
      setState(() => _hiddenForPrivacy = hide);
    }
  }

  void _onDoubleTap() {
    if (_transformCtrl.value != Matrix4.identity()) {
      _transformCtrl.value = Matrix4.identity();
    } else {
      _transformCtrl.value = Matrix4.diagonal3Values(2.5, 2.5, 1.0);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ScreenshotShield.setSecure(false);
    _transformCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            if (_hiddenForPrivacy)
              Center(
                child: Text(
                  l10n('connect.once_hidden'),
                  style: const TextStyle(color: Colors.white70),
                ),
              )
            else
              Positioned.fill(
                child: GestureDetector(
                  onDoubleTap: _onDoubleTap,
                  child: InteractiveViewer(
                    transformationController: _transformCtrl,
                    minScale: 1.0,
                    maxScale: 5.0,
                    child: Center(
                      child: LivePhotoPlayer(
                        liveFilePath: widget.liveFilePath,
                        stillChild: Image.memory(
                          widget.imageBytes,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      l10n('connect.once_badge'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.post.note.isNotEmpty)
              Positioned(
                bottom: 24,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.night.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: NoteText(
                    text: widget.post.note,
                    color: Colors.white,
                    forceHorizontal: true,
                    size: 15,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
