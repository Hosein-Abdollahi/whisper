import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Opening screen: the dark church at night, then light spreads out from the window,
/// then the name and the Enter button appear.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 7000))..forward();

  late final Animation<double> _dark =
      CurvedAnimation(parent: _c, curve: const Interval(0.0, 0.18, curve: Curves.easeOut));
  late final Animation<double> _light =
      CurvedAnimation(parent: _c, curve: const Interval(0.26, 0.78, curve: Curves.easeInOutSine));
  late final Animation<double> _title =
      CurvedAnimation(parent: _c, curve: const Interval(0.62, 0.86, curve: Curves.easeOut));
  late final Animation<double> _button =
      CurvedAnimation(parent: _c, curve: const Interval(0.82, 1.0, curve: Curves.easeOut));

  // Where the window sits in the welcome photos (780 x 1170 px).
  static const _imgW = 780.0, _imgH = 1170.0, _winX = 372.0, _winY = 312.0;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// The window's position on screen, as an Alignment, for a BoxFit.cover image.
  Alignment _windowAlignment(Size box) {
    final scale = (box.width / box.height < _imgW / _imgH) ? box.height / _imgH : box.width / _imgW;
    final dx = (_imgW * scale - box.width) / 2;
    final dy = (_imgH * scale - box.height) / 2;
    final px = _winX * scale - dx;
    final py = _winY * scale - dy;
    return Alignment(px / box.width * 2 - 1, py / box.height * 2 - 1);
  }

  void _enter() {
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 900),
      pageBuilder: (_, __, ___) => const Shell(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  void _skip() {
    if (_c.value < 0.82) {
      _c.value = 0.82;
      _c.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: V.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: LayoutBuilder(builder: (context, box) {
          final center = _windowAlignment(box.biggest);
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final light = _light.value;
              return Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: _dark.value,
                    child: Image.asset('assets/images/welcome_dark.jpg', fit: BoxFit.cover),
                  ),
                  // The lit church, revealed in a circle that grows out from the window.
                  Opacity(
                    opacity: (light * 4).clamp(0.0, 1.0),
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (rect) => RadialGradient(
                        center: center,
                        radius: 0.08 + light * 3.4,
                        colors: const [Colors.white, Colors.white, Colors.transparent],
                        stops: const [0, 0.45, 1],
                      ).createShader(rect),
                      child: Image.asset('assets/images/welcome_lit.jpg', fit: BoxFit.cover),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x66050304), Color(0x00050304), Color(0x00050304), Color(0xF2050304)],
                        stops: [0, 0.18, 0.5, 0.92],
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Opacity(
                            opacity: _title.value,
                            child: Transform.translate(
                              offset: Offset(0, 16 * (1 - _title.value)),
                              child: Column(
                                children: [
                                  Text('Whisper', style: V.blackletter(68)),
                                  const SizedBox(height: 10),
                                  Text('MUSIC FOR THE SMALL HOURS', style: V.label(11, color: V.soft)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 40),
                          Opacity(
                            opacity: _button.value,
                            child: IgnorePointer(
                              ignoring: _button.value < 0.5,
                              child: GothicButton(text: 'ENTER', onTap: _enter),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}
