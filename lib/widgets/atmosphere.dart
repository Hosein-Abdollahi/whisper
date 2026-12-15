import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Quiet motion for the home photo. All positions are given for a 390 x 440 photo
/// and scaled to the real width.

/// The light beam from the window, as a path (390 x 440 space).
Path _beam(double s) => Path()
  ..moveTo(115 * s, 60 * s)
  ..lineTo(255 * s, 60 * s)
  ..lineTo(415 * s, 440 * s)
  ..lineTo(275 * s, 440 * s)
  ..close();

class _Mote {
  final double x, y, size, speed, phase;
  const _Mote(this.x, this.y, this.size, this.speed, this.phase);
}

/// Dust drifting slowly up through the beam of light.
class DustMotes extends StatefulWidget {
  final Color color;
  final int count;
  final double slowness;
  final double opacity;
  const DustMotes({super.key, required this.color, this.count = 16, this.slowness = 1, this.opacity = 1});

  @override
  State<DustMotes> createState() => _DustMotesState();
}

class _DustMotesState extends State<DustMotes> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
  late final List<_Mote> _motes;

  @override
  void initState() {
    super.initState();
    final r = math.Random(4);
    _motes = List.generate(widget.count, (_) {
      final y = 70 + r.nextDouble() * 360;
      final x = 115 + 0.42 * (y - 60) + r.nextDouble() * 140;
      return _Mote(x, y, 1.0 + r.nextDouble() * 0.8, (10 + r.nextDouble() * 7) * widget.slowness, r.nextDouble());
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _DustPainter(_c, _motes, widget.color, widget.opacity),
        size: Size.infinite,
      ),
    );
  }
}

class _DustPainter extends CustomPainter {
  final Animation<double> t;
  final List<_Mote> motes;
  final Color color;
  final double opacity;
  _DustPainter(this.t, this.motes, this.color, this.opacity) : super(repaint: t);

  // The soft glow around each mote is blurred once into a small picture and reused,
  // instead of blurring every mote on every frame.
  static final Map<String, ui.Image> _sprites = {};
  static const double _refSize = 1.4; // a middle-sized mote
  static const double _sigma = 3;

  static ui.Image _sprite(Color color, double s) {
    final key = '${color.value}/${s.toStringAsFixed(3)}';
    return _sprites.putIfAbsent(key, () {
      final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
      final r = _refSize * 2.2 * s;
      final half = r + _sigma * 3;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.scale(dpr);
      c.drawCircle(
        Offset(half, half),
        r,
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _sigma),
      );
      final px = (half * 2 * dpr).ceil();
      return rec.endRecording().toImageSync(px, px);
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final s = size.width / 390;
    final sprite = _sprite(color, s);
    final src = Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble());
    final half = _refSize * 2.2 * s + _sigma * 3;
    canvas.save();
    canvas.clipPath(_beam(s));
    final seconds = t.value * 60;
    final glow = Paint()..filterQuality = FilterQuality.low;
    final dot = Paint()..color = color;
    for (final m in motes) {
      final life = ((seconds / m.speed) + m.phase) % 1.0; // 0..1 through one drift
      final fade = (life < 0.15 ? life / 0.15 : (life > 0.85 ? (1 - life) / 0.15 : 1.0)) * opacity;
      final dx = math.sin(life * math.pi * 2) * 8 - life * 4;
      final dy = -life * 58;
      final p = Offset((m.x + dx) * s, (m.y + dy) * s);
      final k = m.size / _refSize;
      glow.color = Color.fromRGBO(255, 255, 255, (0.45 * fade).clamp(0.0, 1.0));
      canvas.drawImageRect(sprite, src, Rect.fromCenter(center: p, width: half * 2 * k, height: half * 2 * k), glow);
      dot.color = color.withOpacity((0.85 * fade).clamp(0.0, 1.0));
      canvas.drawCircle(p, m.size * s, dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.opacity != opacity || old.color != color;
}

/// Every half minute or so, a cloud passes outside and the room dims for a few seconds.
class PassingCloud extends StatefulWidget {
  final double opacity;
  const PassingCloud({super.key, this.opacity = 1});

  @override
  State<PassingCloud> createState() => _PassingCloudState();
}

class _PassingCloudState extends State<PassingCloud> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 28))..repeat();

  double _value(double t) {
    if (t < 0.38 || t > 0.72) return 0;
    if (t < 0.52) return 0.17 * (t - 0.38) / 0.14;
    if (t < 0.60) return 0.17 - 0.05 * (t - 0.52) / 0.08;
    return 0.12 * (1 - (t - 0.60) / 0.12);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _value(_c.value) * widget.opacity;
          // Nothing to draw for most of the cycle.
          return v <= 0 ? const SizedBox.expand() : ColoredBox(color: const Color(0xFF0A080C).withOpacity(v));
        },
      ),
    );
  }
}

/// A soft, blurred branch shadow swaying across the window.
class SwayingBranch extends StatefulWidget {
  final double opacity;
  const SwayingBranch({super.key, this.opacity = 1});

  @override
  State<SwayingBranch> createState() => _SwayingBranchState();
}

class _SwayingBranchState extends State<SwayingBranch> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 6500))..repeat(reverse: true);

  // The blurred leaves are drawn once per size; each frame only moves and turns that picture.
  ui.Image? _image;
  Size _imageSize = Size.zero;

  ui.Image _branch(Size size) {
    if (_image != null && _imageSize == size) return _image!;
    _image?.dispose();
    final s = size.width / 390;
    final dpr = ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    c.scale(dpr);
    c.saveLayer(Offset.zero & size, Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: 9 * s, sigmaY: 9 * s));
    void leaf(double l, double t, double w, double h, double a, double angle) {
      c.save();
      c.translate((l + w / 2) * s, (t + h / 2) * s);
      c.rotate(angle);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * s, height: h * s), Paint()..color = Color.fromRGBO(20, 6, 8, a));
      c.restore();
    }

    leaf(105, 50, 120, 46, 0.55, -0.42);
    leaf(165, 90, 100, 38, 0.45, -0.21);
    leaf(125, 140, 90, 30, 0.35, -0.52);
    c.restore();
    _image = rec.endRecording().toImageSync((size.width * dpr).ceil(), (size.height * dpr).ceil());
    _imageSize = size;
    return _image!;
  }

  @override
  void dispose() {
    _c.dispose();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        if (size.isEmpty || widget.opacity <= 0) return const SizedBox.expand();
        return CustomPaint(
          size: size,
          painter: _BranchPainter(_c, _branch(size), widget.opacity),
        );
      }),
    );
  }
}

class _BranchPainter extends CustomPainter {
  final Animation<double> t;
  final ui.Image image;
  final double opacity;
  _BranchPainter(this.t, this.image, this.opacity) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 390;
    final v = Curves.easeInOut.transform(t.value);
    final angle = (-4 + 7 * v) * math.pi / 180;
    canvas.save();
    canvas.translate((-30 + 48 * v) * s, (6 - 10 * v) * s);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angle);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BranchPainter old) => old.image != image || old.opacity != opacity;
}

/// The red glow around the sunset window slowly brightens and fades.
class EmberGlow extends StatefulWidget {
  final double opacity;
  const EmberGlow({super.key, this.opacity = 1});

  @override
  State<EmberGlow> createState() => _EmberGlowState();
}

class _EmberGlowState extends State<EmberGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4500))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final o = (0.55 + 0.45 * Curves.easeInOut.transform(_c.value)) * widget.opacity;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.08, -0.4),
                radius: 0.55,
                colors: [const Color(0xFFD21423).withOpacity((0x38 / 255) * o), const Color(0x00D21423)],
              ),
            ),
          );
        },
      ),
    );
  }
}
