import 'package:flutter/widgets.dart';

/// Rebuilds only when the value it picks changes, instead of on every notification.
/// While its tab is hidden it waits, and catches up when the tab is shown again.
class Select<T> extends StatefulWidget {
  final Listenable on;
  final T Function() pick;
  final Widget Function(BuildContext context, T value) builder;

  const Select({super.key, required this.on, required this.pick, required this.builder});

  @override
  State<Select<T>> createState() => _SelectState<T>();
}

class _SelectState<T> extends State<Select<T>> {
  late T _value;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    widget.on.addListener(_check);
  }

  @override
  void didUpdateWidget(Select<T> old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) {
      old.on.removeListener(_check);
      widget.on.addListener(_check);
    }
  }

  @override
  void dispose() {
    widget.on.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (_visible && widget.pick() != _value) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Depending on TickerMode also rebuilds this when its tab comes back into view.
    _visible = TickerMode.valuesOf(context).enabled;
    return widget.builder(context, _value = widget.pick());
  }
}
