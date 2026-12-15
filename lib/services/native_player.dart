import 'dart:async';

import 'package:flutter/services.dart';

import '../models/song.dart';

enum LoopMode { off, one, all }

class PlayerState {
  final bool playing;
  const PlayerState(this.playing);
}

/// Talks to the Media3 player running in Android's PlaybackService (see PlayerBridge.kt).
/// It offers the small part of just_audio's AudioPlayer that the app used, so the screens
/// barely changed.
class NativePlayer {
  NativePlayer() {
    _channel.setMethodCallHandler(_onCall);
    _channel.invokeMethod('refresh').catchError((_) => null);
  }

  static const _channel = MethodChannel('whisper/player');

  /// The heart in the notification / lock screen was tapped.
  void Function()? onLikeTapped;

  bool _playing = false;
  int? _index;
  int? _next;
  bool _hasPrevious = false;
  Duration? _duration;
  Duration _position = Duration.zero;
  DateTime _positionAt = DateTime.now();
  double _speed = 1;
  bool _shuffle = false;
  LoopMode _loop = LoopMode.off;
  bool _ended = false;
  int _count = 0;
  List<int>? _order;

  // After a seek, Android can briefly report the old position before it has jumped.
  // Until it reports the new one (or ~1.5 s pass), the seek target wins.
  Duration? _seekTarget;
  DateTime _seekAt = DateTime.fromMillisecondsSinceEpoch(0);
  int? _seekIndex;

  final _indexCtl = StreamController<int?>.broadcast();
  final _stateCtl = StreamController<PlayerState>.broadcast();
  final _playingCtl = StreamController<bool>.broadcast();
  final _shuffleCtl = StreamController<bool>.broadcast();
  final _loopCtl = StreamController<LoopMode>.broadcast();

  bool get playing => _playing;
  int? get currentIndex => _index;
  int? get nextIndex => _next;
  bool get hasNext => _next != null;
  bool get hasPrevious => _hasPrevious;
  Duration? get duration => _duration;
  bool get shuffleModeEnabled => _shuffle;
  LoopMode get loopMode => _loop;
  List<int>? get effectiveIndices => _order;

  /// Current position, moved forward smoothly between updates from Android.
  Duration get position {
    if (!_playing || _ended) return _position;
    final ms = _position.inMilliseconds + DateTime.now().difference(_positionAt).inMilliseconds * _speed;
    final max = _duration?.inMilliseconds;
    return Duration(milliseconds: (max != null && ms > max ? max : ms).round());
  }

  Stream<int?> get currentIndexStream => _indexCtl.stream;
  Stream<PlayerState> get playerStateStream => _stateCtl.stream;
  Stream<bool> get playingStream => _playingCtl.stream;
  Stream<bool> get shuffleModeEnabledStream => _shuffleCtl.stream;
  Stream<LoopMode> get loopModeStream => _loopCtl.stream;
  /// One shared ticker for every listener, running only while music plays and someone listens.
  late final StreamController<Duration> _positionCtl = StreamController<Duration>.broadcast(
    onListen: _syncTicker,
    onCancel: _syncTicker,
  );
  Timer? _ticker;

  void _syncTicker() {
    final want = _playing && !_ended && _positionCtl.hasListener;
    if (want && _ticker == null) {
      _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _positionCtl.add(position));
    } else if (!want && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  /// The position now and then every 250 ms while playing (once on pause, seek or song change).
  Stream<Duration> get positionStream async* {
    yield position;
    yield* _positionCtl.stream;
  }

  Future<dynamic> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'like':
        onLikeTapped?.call();
      case 'state':
        _apply(Map<String, dynamic>.from(call.arguments as Map));
    }
    return null;
  }

  void _apply(Map<String, dynamic> m) {
    final index = (m['index'] as num?)?.toInt();
    final playing = m['playing'] == true;
    final shuffle = m['shuffle'] == true;
    final loop = switch ((m['repeat'] as num?)?.toInt()) {
      1 => LoopMode.one,
      2 => LoopMode.all,
      _ => LoopMode.off,
    };
    final indexChanged = index != _index;
    final playingChanged = playing != _playing;
    final shuffleChanged = shuffle != _shuffle;
    final loopChanged = loop != _loop;

    _index = index;
    _playing = playing;
    _shuffle = shuffle;
    _loop = loop;
    _next = (m['next'] as num?)?.toInt();
    _hasPrevious = m['hasPrevious'] == true;
    final d = (m['durationMs'] as num?)?.toInt();
    _duration = d == null ? null : Duration(milliseconds: d);
    final reported = Duration(milliseconds: (m['positionMs'] as num?)?.toInt() ?? 0);
    final target = _seekTarget;
    if (target != null) {
      final sameSong = _seekIndex == null || _seekIndex == index;
      final settled = (reported - target).abs() < const Duration(milliseconds: 1200);
      final expired = DateTime.now().difference(_seekAt) > const Duration(milliseconds: 1500);
      if (!sameSong || settled || expired) _seekTarget = null;
    }
    if (_seekTarget == null) {
      _position = reported;
      _positionAt = DateTime.now();
    }
    _speed = (m['speed'] as num?)?.toDouble() ?? 1;
    _ended = m['ended'] == true;
    _count = (m['count'] as num?)?.toInt() ?? 0;
    if (m.containsKey('order')) {
      _order = [for (final i in (m['order'] as List? ?? const [])) (i as num).toInt()];
    }
    if (_count == 0) _order = const [];

    if (indexChanged) _indexCtl.add(_index);
    if (playingChanged) _playingCtl.add(_playing);
    if (shuffleChanged) _shuffleCtl.add(_shuffle);
    if (loopChanged) _loopCtl.add(_loop);
    // Only real changes: every listener (and every screen behind it) rebuilds on these.
    if (playingChanged) _stateCtl.add(PlayerState(_playing));
    _syncTicker();
    if (indexChanged || playingChanged) _positionCtl.add(position);
  }

  Future<void> _call(String method, [Map<String, Object?>? args]) async {
    try {
      await _channel.invokeMethod(method, args);
    } catch (_) {}
  }

  /// Replaces the queue and gets ready to play at [start].
  Future<void> setSongs(List<Song> songs, int start) => _call('setQueue', {
        'start': start,
        'items': [
          for (final s in songs)
            {
              'id': s.id,
              'uri': s.uri,
              'title': s.title,
              'artist': s.artist,
              'album': s.album,
              'albumId': s.albumId,
            }
        ],
      });

  Future<void> play() => _call('play');
  Future<void> pause() => _call('pause');

  Future<void> seek(Duration position, {int? index}) {
    // Show the new position right away and hold it until Android has caught up.
    _position = position;
    _positionAt = DateTime.now();
    _seekTarget = position;
    _seekAt = _positionAt;
    _seekIndex = index;
    if (_positionCtl.hasListener) _positionCtl.add(position);
    return _call('seek', {'positionMs': position.inMilliseconds, 'index': index});
  }

  Future<void> seekToNext() => _call('next');
  Future<void> seekToPrevious() => _call('previousItem');
  Future<void> setShuffleModeEnabled(bool on) => _call('setShuffle', {'on': on});
  Future<void> setLoopMode(LoopMode mode) =>
      _call('setRepeat', {'mode': mode == LoopMode.one ? 1 : (mode == LoopMode.all ? 2 : 0)});

  /// Fills or empties the heart in the notification.
  Future<void> setLiked(bool liked) => _call('setLiked', {'liked': liked});
}
