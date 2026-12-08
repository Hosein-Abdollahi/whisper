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
  const DustMotes({super.key, required this.color, this.count = 16, this.slowness = 1});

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
        painter: _DustPainter(_c, _motes, widget.color),
        size: Size.infinite,
      ),
    );
  }
}

class _DustPainter extends CustomPainter {
  final Animation<double> t;
  final List<_Mote> motes;
  final Color color;
  _DustPainter(this.t, this.motes, this.color) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 390;
    canvas.save();
    canvas.clipPath(_beam(s));
    final seconds = t.value * 60;
    final glow = Paint()
      ..color = color.withOpacity(0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final dot = Paint()..color = color;
    for (final m in motes) {
      final life = ((seconds / m.speed) + m.phase) % 1.0; // 0..1 through one drift
      final fade = life < 0.15 ? life / 0.15 : (life > 0.85 ? (1 - life) / 0.15 : 1.0);
      final dx = math.sin(life * math.pi * 2) * 8 - life * 4;
      final dy = -life * 58;
      final p = Offset((m.x + dx) * s, (m.y + dy) * s);
      glow.color = color.withOpacity(0.45 * fade);
      dot.color = color.withOpacity(0.85 * fade);
      canvas.drawCircle(p, m.size * 2.2 * s, glow);
      canvas.drawCircle(p, m.size * s, dot);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DustPainter old) => false;
}

/// Every half minute or so, a cloud passes outside and the room dims for a few seconds.
class PassingCloud extends StatefulWidget {
  const PassingCloud({super.key});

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
        builder: (context, _) => ColoredBox(color: const Color(0xFF0A080C).withOpacity(_value(_c.value))),
      ),
    );
  }
}

/// A soft, blurred branch shadow swaying across the window.
class SwayingBranch extends StatefulWidget {
  const SwayingBranch({super.key});

  @override
  State<SwayingBranch> createState() => _SwayingBranchState();
}

class _SwayingBranchState extends State<SwayingBranch> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 6500))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final s = box.maxWidth / 390;
        Widget leaf(double l, double t, double w, double h, double a, double angle) => Positioned(
              left: l * s,
              top: t * s,
              child: Transform.rotate(
                angle: angle,
                child: Container(
                  width: w * s,
                  height: h * s,
                  decoration: BoxDecoration(
                    color: Color.fromRGBO(20, 6, 8, a),
                    borderRadius: BorderRadius.all(Radius.elliptical(w * s / 2, h * s / 2)),
                  ),
                ),
              ),
            );
        return AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = Curves.easeInOut.transform(_c.value);
            return Transform.translate(
              offset: Offset((-30 + 48 * v) * s, (6 - 10 * v) * s),
              child: Transform.rotate(angle: (-4 + 7 * v) * math.pi / 180, child: child),
            );
          },
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 9 * s, sigmaY: 9 * s),
            child: SizedBox(
              width: box.maxWidth,
              height: box.maxHeight,
              child: Stack(
                children: [
                  leaf(105, 50, 120, 46, 0.55, -0.42),
                  leaf(165, 90, 100, 38, 0.45, -0.21),
                  leaf(125, 140, 90, 30, 0.35, -0.52),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// The red glow around the sunset window slowly brightens and fades.
class EmberGlow extends StatefulWidget {
  const EmberGlow({super.key});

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
        builder: (context, _) => Opacity(
          opacity: 0.55 + 0.45 * Curves.easeInOut.transform(_c.value),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.08, -0.4),
                radius: 0.55,
                colors: [Color(0x38D21423), Color(0x00D21423)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
