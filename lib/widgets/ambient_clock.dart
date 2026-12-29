import 'dart:async';

import 'package:flutter/widgets.dart';

/// One slow clock for all the quiet motion on the home screen.
///
/// Dust, light and shadow move so slowly that 30 steps a second look the same as 120, and
/// because they share one clock they are all redrawn together. It runs only while something
/// on screen listens to it and the app is in front.
class AmbientClock extends ChangeNotifier with WidgetsBindingObserver {
  AmbientClock._() {
    WidgetsBinding.instance.addObserver(this);
  }
  static final AmbientClock instance = AmbientClock._();

  final Stopwatch _watch = Stopwatch();
  Timer? _timer;
  bool _front = true;

  /// Seconds the clock has been running.
  double get seconds => _watch.elapsedMicroseconds / 1e6;

  /// 0 to 1, over and over, once every [period] seconds.
  double loop(double period) => (seconds / period) % 1.0;

  /// 0 to 1 and back again, each way taking [period] seconds.
  double swing(double period) {
    final v = (seconds / period) % 2.0;
    return v <= 1 ? v : 2 - v;
  }

  void _sync() {
    final run = _front && hasListeners;
    if (run && _timer == null) {
      _watch.start();
      _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => notifyListeners());
    } else if (!run && _timer != null) {
      _watch.stop();
      _timer!.cancel();
      _timer = null;
    }
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _sync();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _sync();
  }

  /// The clock if [context] is on screen, or null, which leaves the picture standing still.
  static AmbientClock? of(BuildContext context) =>
      TickerMode.valuesOf(context).enabled ? instance : null;
}
