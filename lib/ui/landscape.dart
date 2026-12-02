import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/date_text.dart';
import 'theme.dart';

/// Procedural 3-palette landscape illustration for unviewed/protected friend posts.
class Landscape extends StatelessWidget {
  final int scene;
  final double height;
  final BorderRadius? borderRadius;

  const Landscape({
    super.key,
    required this.scene,
    this.height = 200,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(18),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: CustomPaint(
          painter: _LandscapePainter(scene: scene, dark: dark),
        ),
      ),
    );
  }
}

class _LandscapePainter extends CustomPainter {
  final int scene;
  final bool dark;

  _LandscapePainter({required this.scene, required this.dark});

  @override
  void paint(Canvas canvas, Size size) {
    final palette = scene.abs() % 3;
    final skyTop = switch (palette) {
      0 => dark ? const Color(0xFF282C22) : const Color(0xFFF3EBD8),
      1 => dark ? const Color(0xFF22282B) : const Color(0xFFE3ECEB),
      _ => dark ? const Color(0xFF2C2623) : const Color(0xFFF5E6DE),
    };
    final skyBottom = switch (palette) {
      0 => dark ? const Color(0xFF33392C) : const Color(0xFFE6DFCB),
      1 => dark ? const Color(0xFF2A3236) : const Color(0xFFD5E1DF),
      _ => dark ? const Color(0xFF38302B) : const Color(0xFFEBD7CB),
    };
    final sunColor = switch (palette) {
      0 => const Color(0xFFF5D38A),
      1 => const Color(0xFFF2E2B8),
      _ => const Color(0xFFEFC196),
    };
    final farHill = switch (palette) {
      0 => dark ? const Color(0xFF434C38) : const Color(0xFFC5CEB8),
      1 => dark ? const Color(0xFF3B484B) : const Color(0xFFB5C7C9),
      _ => dark ? const Color(0xFF4B423B) : const Color(0xFFD1BEB4),
    };
    final nearHill = switch (palette) {
      0 => dark ? const Color(0xFF556145) : const Color(0xFF8C9B77),
      1 => dark ? const Color(0xFF4A5B5E) : const Color(0xFF7B9396),
      _ => dark ? const Color(0xFF60534A) : const Color(0xFF9C8476),
    };

    // Sky gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [skyTop, skyBottom],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, skyPaint);

    // Sun
    final sunX = size.width * (0.25 + (palette * 0.25));
    final sunY = size.height * 0.30;
    canvas.drawCircle(
      Offset(sunX, sunY),
      size.height * 0.11,
      Paint()..color = sunColor.withValues(alpha: dark ? 0.75 : 0.9),
    );

    // Far hill
    final farPath = Path()
      ..moveTo(0, size.height * 0.68)
      ..quadraticBezierTo(
        size.width * 0.3,
        size.height * (0.48 + palette * 0.03),
        size.width * 0.65,
        size.height * 0.62,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.68,
        size.width,
        size.height * 0.56,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(farPath, Paint()..color = farHill);

    // Near hill
    final nearPath = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.42,
        size.height * 0.66,
        size.width,
        size.height * 0.76,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(nearPath, Paint()..color = nearHill);

    // Subtle wind lines
    final windPaint = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.08 : 0.28)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 2; i++) {
      final y = size.height * (0.22 + i * 0.12);
      final x0 = size.width * (0.45 + i * 0.1);
      final p = Path()
        ..moveTo(x0, y)
        ..quadraticBezierTo(x0 + 24, y - 6, x0 + 48, y);
      canvas.drawPath(p, windPaint);
    }

    // Minimal trees
    final treeColor = nearHill.withValues(alpha: 0.9);
    _drawTree(canvas, Offset(size.width * 0.18, size.height * 0.74), 16, treeColor);
    _drawTree(canvas, Offset(size.width * 0.80, size.height * 0.73), 20, treeColor);
  }

  void _drawTree(Canvas canvas, Offset base, double h, Color color) {
    final p = Path()
      ..moveTo(base.dx, base.dy - h)
      ..lineTo(base.dx - h * 0.35, base.dy)
      ..lineTo(base.dx + h * 0.35, base.dy)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LandscapePainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.dark != dark;
}

/// Japanese tategaki (top-to-bottom, right-to-left) vertical text widget
/// with kinsoku punctuation rules and 90-degree rotated glyphs.
class VerticalText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final int maxCharsPerColumn;
  final double columnSpacing;

  const VerticalText({
    super.key,
    required this.text,
    required this.style,
    this.maxCharsPerColumn = 10,
    this.columnSpacing = 6,
  });

  static const _rotatedChars = {
    'ー',
    '―',
    '─',
    '〜',
    '～',
    '（',
    '）',
    '(',
    ')',
    '「',
    '」',
    '『',
    '』',
    '【',
    '】',
    '…',
    '‥',
    '-',
    '–',
    '—',
  };

  static const _offsetPunct = {'、', '。', '，', '．'};
  static const _smallKana = {
    'ぁ', 'ぃ', 'ぅ', 'ぇ', 'ぉ', 'っ', 'ゃ', 'ゅ', 'ょ', 'ゎ',
    'ァ', 'ィ', 'ゥ', 'ェ', 'ォ', 'ッ', 'ャ', 'ュ', 'ョ', 'ヮ',
  };
  static const _kinsokuStart = {'、', '。', '，', '．', '」', '』', '）', ')', '！', '？', '!', '?'};

  List<List<String>> _columns() {
    final cols = <List<String>>[];
    final paragraphs = text.split('\n');
    for (final para in paragraphs) {
      final chars = para.runes.map((r) => String.fromCharCode(r)).toList();
      if (chars.isEmpty) {
        cols.add([]);
        continue;
      }
      var current = <String>[];
      for (final ch in chars) {
        if (current.length >= maxCharsPerColumn && !_kinsokuStart.contains(ch)) {
          cols.add(current);
          current = <String>[];
        }
        current.add(ch);
      }
      if (current.isNotEmpty) cols.add(current);
    }
    return cols;
  }

  @override
  Widget build(BuildContext context) {
    final cols = _columns();
    final fontSize = style.fontSize ?? 16;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Wrap(
        spacing: columnSpacing,
        runSpacing: 8,
        children: cols.map((col) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: col.map((ch) {
              if (_rotatedChars.contains(ch)) {
                return SizedBox(
                  width: fontSize * 1.15,
                  height: fontSize * 1.15,
                  child: Center(
                    child: Transform.rotate(
                      angle: math.pi / 2,
                      child: Text(ch, style: style),
                    ),
                  ),
                );
              }
              if (_offsetPunct.contains(ch)) {
                return SizedBox(
                  width: fontSize * 1.15,
                  height: fontSize * 1.1,
                  child: Transform.translate(
                    offset: Offset(fontSize * 0.28, -fontSize * 0.22),
                    child: Text(ch, style: style),
                  ),
                );
              }
              if (_smallKana.contains(ch)) {
                return SizedBox(
                  width: fontSize * 1.15,
                  height: fontSize * 1.1,
                  child: Transform.translate(
                    offset: Offset(fontSize * 0.08, -fontSize * 0.05),
                    child: Center(child: Text(ch, style: style)),
                  ),
                );
              }
              return SizedBox(
                width: fontSize * 1.15,
                height: fontSize * 1.18,
                child: Center(child: Text(ch, style: style)),
              );
            }).toList(),
          );
        }).toList(),
      ),
    );
  }
}

/// Renders vertical tategaki for predominantly CJK text, and italic serif otherwise.
class NoteText extends StatelessWidget {
  final String text;
  final double size;
  final Color? color;
  final int maxCharsPerColumn;
  final bool forceHorizontal;

  const NoteText({
    super.key,
    required this.text,
    this.size = 17,
    this.color,
    this.maxCharsPerColumn = 10,
    this.forceHorizontal = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    if (!forceHorizontal && text.isMostlyCJK) {
      return VerticalText(
        text: text,
        maxCharsPerColumn: maxCharsPerColumn,
        style: SeeliTheme.mincho(
          context,
          size: size,
          color: color ?? c.ink,
          height: 1.1,
        ),
      );
    }
    return Text(
      text,
      style: SeeliTheme.mincho(
        context,
        size: size,
        style: FontStyle.italic,
        color: color ?? c.ink,
      ),
    );
  }
}

class MetaText extends StatelessWidget {
  final String text;
  final double size;
  final Color? color;

  const MetaText({
    super.key,
    required this.text,
    this.size = 12,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = SeeliColors.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: size,
        color: color ?? c.muted,
        letterSpacing: 0.2,
      ),
    );
  }
}
