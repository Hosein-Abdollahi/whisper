import 'dart:async';
import 'dart:typed_data';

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
  List<int>? _order;

  // A new queue goes to Android in two steps: the tapped song first, so it starts at once,
  // then all the others. Until they arrive, Android counts from the tapped song, so its
  // positions are moved by [_start].
  int _generation = 0; // which queue this is; reports about an older one are ignored
  int _full = 0;
  int _start = 0;
  Timer? _fillTimer;
  Future<void> Function()? _fill;
  Future<void> _filling = Future.value();

  bool _uiVisible = true;

  /// False while the app is in the background: the progress bars don't need updates then.
  set uiVisible(bool v) {
    _uiVisible = v;
    _syncTicker();
    if (v && _positionCtl.hasListener) _positionCtl.add(position);
  }

  // After a seek, Android can briefly report the old position before it has jumped.
  // Until it reports the new one (or ~1.5 s pass), the seek target wins.
  Duration? _seekTarget;
  DateTime _seekAt = DateTime.fromMillisecondsSinceEpoch(0);
  int? _seekIndex;

  final _indexCtl = StreamController<int?>.broadcast();
  final _stateCtl = StreamController<PlayerState>.broadcast();
  final _shuffleCtl = StreamController<bool>.broadcast();
  final _loopCtl = StreamController<LoopMode>.broadcast();
  final _nextCtl = StreamController<int?>.broadcast();

  bool get playing => _playing;
  int? get currentIndex => _index;
  int? get nextIndex => _next;
  bool get hasPrevious => _hasPrevious;
  Duration? get duration => _duration;
  bool get shuffleModeEnabled => _shuffle;
  LoopMode get loopMode => _loop;

  /// The order songs play in while shuffled; null when it is simply the queue's order.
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
  Stream<bool> get shuffleModeEnabledStream => _shuffleCtl.stream;
  Stream<LoopMode> get loopModeStream => _loopCtl.stream;
  Stream<int?> get nextIndexStream => _nextCtl.stream;

  /// One shared ticker for every listener, running only while music plays and someone listens.
  late final StreamController<Duration> _positionCtl = StreamController<Duration>.broadcast(
    onListen: _syncTicker,
    onCancel: _syncTicker,
  );
  Timer? _ticker;

  void _syncTicker() {
    final want = _playing && !_ended && _uiVisible && _positionCtl.hasListener;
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
    if (((m['generation'] as num?)?.toInt() ?? 0) != _generation) return;
    final count = (m['count'] as num?)?.toInt() ?? 0;
    final partial = count > 0 && count < _full;
    int? place(Object? i) => i == null ? null : (i as num).toInt() + (partial ? _start : 0);

    final index = place(m['index']);
    final playing = m['playing'] == true;
    final shuffle = m['shuffle'] == true;
    final loop = switch ((m['repeat'] as num?)?.toInt()) {
      1 => LoopMode.one,
      2 => LoopMode.all,
      _ => LoopMode.off,
    };
    var next = place(m['next']);
    var hasPrevious = m['hasPrevious'] == true;
    if (partial && index == _start) {
      if (!shuffle) next ??= _start + 1 < _full ? _start + 1 : null;
      hasPrevious = _start > 0;
    }
    final indexChanged = index != _index;
    final nextChanged = next != _next;
    final playingChanged = playing != _playing;
    final shuffleChanged = shuffle != _shuffle;
    final loopChanged = loop != _loop;

    _index = index;
    _playing = playing;
    _shuffle = shuffle;
    _loop = loop;
    _next = next;
    _hasPrevious = hasPrevious;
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
    if (m.containsKey('order')) {
      final order = m['order'] as List?;
      _order = order == null || partial ? null : [for (final i in order) (i as num).toInt()];
    }

    if (indexChanged) _indexCtl.add(_index);
    if (shuffleChanged) _shuffleCtl.add(_shuffle);
    if (loopChanged) _loopCtl.add(_loop);
    if (nextChanged) _nextCtl.add(_next);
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
  Future<void> setSongs(List<Song> songs, int start) async {
    _fillTimer?.cancel();
    _fill = null;
    final generation = ++_generation;
    _full = songs.length;
    _start = start;
    // Show the new song right away instead of waiting for Android.
    _index = start;
    _next = !_shuffle && start + 1 < songs.length ? start + 1 : null;
    _hasPrevious = start > 0;
    _order = null;
    _duration = songs[start].duration;
    _position = Duration.zero;
    _positionAt = DateTime.now();
    _ended = false;
    _seekTarget = null;
    if (_positionCtl.hasListener) _positionCtl.add(Duration.zero);

    if (songs.length > 1) {
      _fill = () => _call('fillQueue', {
            'generation': generation,
            'before': start,
            ..._columns([...songs.take(start), ...songs.skip(start + 1)]),
          });
      // Late enough not to disturb the Now Playing screen sliding up.
      _fillTimer = Timer(const Duration(milliseconds: 450), _sendRest);
    }
    await _call('setQueue', {'generation': generation, ..._columns([songs[start]])});
  }

  /// Sends the rest of the queue now, if it hasn't gone yet.
  Future<void> _sendRest() {
    _fillTimer?.cancel();
    final fill = _fill;
    _fill = null;
    if (fill != null) _filling = fill();
    return _filling;
  }

  /// Songs as one list per field, which is much quicker to hand over than one map per song.
  static Map<String, Object> _columns(List<Song> songs) => {
        'ids': Int64List.fromList([for (final s in songs) s.id]),
        'albumIds': Int64List.fromList([for (final s in songs) s.albumId]),
        'titles': [for (final s in songs) s.title],
        'artists': [for (final s in songs) s.artist],
        'albums': [for (final s in songs) s.album],
      };

  Future<void> play() => _call('play');
  Future<void> pause() => _call('pause');

  Future<void> seek(Duration position, {int? index}) async {
    if (index != null) await _sendRest();
    // Show the new position right away and hold it until Android has caught up.
    _position = position;
    _positionAt = DateTime.now();
    _seekTarget = position;
    _seekAt = _positionAt;
    _seekIndex = index;
    if (_positionCtl.hasListener) _positionCtl.add(position);
    await _call('seek', {'positionMs': position.inMilliseconds, 'index': index});
  }

  Future<void> seekToNext() async {
    await _sendRest();
    await _call('next');
  }

  Future<void> seekToPrevious() async {
    await _sendRest();
    await _call('previousItem');
  }

  Future<void> setShuffleModeEnabled(bool on) => _call('setShuffle', {'on': on});
  Future<void> setLoopMode(LoopMode mode) =>
      _call('setRepeat', {'mode': mode == LoopMode.one ? 1 : (mode == LoopMode.all ? 2 : 0)});

  /// Fills or empties the heart in the notification.
  Future<void> setLiked(bool liked) => _call('setLiked', {'liked': liked});
}
