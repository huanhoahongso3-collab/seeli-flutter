import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/app_store.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../../core/services.dart';
import '../components.dart';
import '../theme.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  bool _ready = false;
  bool _capturing = false;
  bool _flash = false;
  bool _released = false;
  bool _cameraUnavailable = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() => _cameraUnavailable = true);
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final ctrl = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      _controller = ctrl;
      setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _cameraUnavailable = true);
    }
  }

  Future<void> _shoot() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    HapticFeedback.mediumImpact();

    // Shutter flash
    setState(() => _flash = true);
    await Future.delayed(const Duration(milliseconds: 90));
    if (!mounted) return;
    setState(() => _flash = false);

    Uint8List bytes;
    try {
      if (_ready && _controller != null && _controller!.value.isInitialized) {
        final file = await _controller!.takePicture();
        bytes = await file.readAsBytes();
      } else {
        bytes = PlaceholderPhoto.make();
      }
    } catch (_) {
      bytes = PlaceholderPhoto.make();
    }

    if (!mounted) return;
    AppStore.shared.startDraft(bytes);

    // Blind camera: no photo preview, show "Let go." for 1.2s then navigate to Post
    setState(() => _released = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    AppStore.shared.pop();
    AppStore.shared.push(const PostRoute());
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    final previewSize = _controller?.value.previewSize;
    return Scaffold(
      backgroundColor: c.night,
      body: SafeArea(
        child: Stack(
          children: [
            // Preview or simulator fallback
            if (_ready && _controller != null)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: previewSize != null
                      ? FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: previewSize.height,
                            height: previewSize.width,
                            child: CameraPreview(_controller!),
                          ),
                        )
                      : CameraPreview(_controller!),
                ),
              )
            else
              Positioned.fill(
                child: Center(
                  child: Text(
                    _cameraUnavailable
                        ? l10n('camera.simulator')
                        : l10n('camera.preparing'),
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ),
              ),

            // Viewfinder corners
            Positioned.fill(
              child: IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: CustomPaint(painter: _ViewfinderCornersPainter()),
                ),
              ),
            ),

            // Top bar
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  IconButton(
                    onPressed: _capturing ? null : () => AppStore.shared.pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const Spacer(),
                  Text(
                    l10n('camera.blind_hint'),
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const Spacer(),
                  const SizedBox(width: 48),
                ],
              ),
            ),

            // Bottom shutter button
            Positioned(
              bottom: 32,
              left: 0,
              right: 0,
              child: Center(
                child: GestureDetector(
                  onTap: _shoot,
                  child: Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3.5),
                    ),
                    padding: const EdgeInsets.all(5),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Shutter flash
            if (_flash)
              Positioned.fill(
                child: Container(color: Colors.white.withValues(alpha: 0.85)),
              ),

            // "Let go." blind release overlay
            AnimatedOpacity(
              opacity: _released ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: IgnorePointer(
                ignoring: !_released,
                child: Container(
                  color: c.night,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const EyeLogo(size: 44, color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        l10n('camera.let_go'),
                        style: SeeliTheme.mincho(
                          context,
                          size: 22,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewfinderCornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    const len = 20.0;
    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, 0)
        ..lineTo(len, 0),
      p,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, len),
      p,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height)
        ..lineTo(len, size.height),
      p,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width, size.height - len),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
