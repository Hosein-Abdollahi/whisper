import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'player.dart';
import 'store.dart';

/// Keeps the home-screen widget in step with the player, and runs the widget's buttons.
///
/// [onOpen] is called when the widget asks for a screen in the app ("nowPlaying" or
/// "addToPlaylist").
class WidgetSync {
  WidgetSync._();
  static final WidgetSync instance = WidgetSync._();

  static const _channel = MethodChannel('vespers/widget');

  /// How many songs before / after the current one the widget's list gets.
  static const _before = 3;
  static const _after = 60;

  void Function(String screen)? onOpen;

  Timer? _debounce;
  String? _last;

  void start() {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler(_onCall);
    Player.instance.addListener(_schedule);
    Store.instance.addListener(_schedule);
    _schedule();
  }

  Future<dynamic> _onCall(MethodCall call) async {
    if (call.method != 'action') return null;
    final args = Map<String, dynamic>.from(call.arguments as Map);
    final p = Player.instance;
    switch (args['action']) {
      case 'playPause':
        if (p.current != null) p.togglePlay();
      case 'next':
        await p.next();
      case 'previous':
        await p.previous();
      case 'like':
        final s = p.current;
        if (s != null) Store.instance.toggleLike(s.id);
      case 'skipTo':
        final i = (args['index'] as num?)?.toInt() ?? -1;
        await p.skipTo(i);
      case 'nowPlaying':
      case 'addToPlaylist':
        if (p.current != null) onOpen?.call(args['action'] as String);
    }
    return null;
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), _push);
  }

  void _push() {
    final p = Player.instance;
    final audio = p.audio;
    final s = p.current;
    final Map<String, Object?> state;
    if (s == null) {
      state = {'title': '', 'artist': '', 'queue': const []};
    } else {
      // Songs in the order they will play (this follows shuffle).
      List<int> order = audio.effectiveIndices ?? const <int>[];
      if (order.length != p.queue.length) order = List.generate(p.queue.length, (i) => i);
      final at = order.indexOf(audio.currentIndex ?? 0).clamp(0, order.length - 1);
      final from = (at - _before).clamp(0, order.length);
      final to = (at + _after + 1).clamp(0, order.length);
      final rows = <Map<String, Object>>[];
      for (var k = from; k < to; k++) {
        final song = p.queue[order[k]];
        rows.add({
          't': song.title,
          'a': song.artist,
          'd': song.duration.inMilliseconds,
          'i': order[k],
          'n': k + 1,
        });
      }
      state = {
        'title': s.title,
        'artist': s.artist,
        'albumId': s.albumId,
        'liked': Store.instance.isLiked(s.id),
        'playing': audio.playing,
        'number': at + 1,
        'total': order.length,
        'current': at - from,
        'queue': rows,
      };
    }
    final json = jsonEncode(state);
    if (json == _last) return;
    _last = json;
    _channel.invokeMethod('update', json).catchError((_) => null);
  }
}

/// Used by main.dart to show screens the widget asks for.
final GlobalKey<NavigatorState> appNavigator = GlobalKey<NavigatorState>();
