import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/song.dart';
import 'native_player.dart';
import 'store.dart';

export 'native_player.dart' show LoopMode, PlayerState;

/// Plays songs and keeps the queue. A song counts as "played" after 30 seconds
/// of real listening (or half the song, if it is shorter than a minute).
class Player extends ChangeNotifier {
  Player._() {
    _init();
  }
  static final Player instance = Player._();

  /// The Media3 player in Android's playback service.
  final NativePlayer audio = NativePlayer();

  List<Song> queue = [];

  bool _counted = false;
  int _listenedMs = 0;
  Duration _lastPos = Duration.zero;
  DateTime _lastAt = DateTime.now();
  Timer? _countTimer;

  Song? get current {
    final i = audio.currentIndex;
    if (i == null || i < 0 || i >= queue.length) return null;
    return queue[i];
  }

  Song? get upNext {
    final i = audio.nextIndex;
    if (i == null || i < 0 || i >= queue.length) return null;
    return queue[i];
  }

  bool get playing => audio.playing;
  bool get shuffle => audio.shuffleModeEnabled;
  LoopMode get loop => audio.loopMode;

  void _init() {
    audio.currentIndexStream.listen((_) {
      _resetListening();
      notifyListeners();
    });
    audio.playerStateStream.listen((state) {
      _count();
      _countTimer?.cancel();
      // Every 2 seconds is plenty for "30 seconds of listening", also with the screen off.
      _countTimer = state.playing ? Timer.periodic(const Duration(seconds: 2), (_) => _count()) : null;
      notifyListeners();
    });
    audio.shuffleModeEnabledStream.listen((_) => notifyListeners());
    audio.loopModeStream.listen((_) => notifyListeners());
    audio.nextIndexStream.listen((_) => notifyListeners());
    AppLifecycleListener(
      onHide: () => audio.uiVisible = false,
      onShow: () => audio.uiVisible = true,
    );
    // Keep the heart in the notification in step with the song and the like list.
    audio.onLikeTapped = () {
      final s = current;
      if (s != null) Store.instance.toggleLike(s.id);
    };
    audio.currentIndexStream.listen((_) => _syncHeart());
    Store.instance.addListener(_syncHeart);
  }

  bool? _heart;
  void _syncHeart() {
    final s = current;
    final liked = s != null && Store.instance.isLiked(s.id);
    if (liked == _heart) return;
    _heart = liked;
    audio.setLiked(liked);
  }

  void _resetListening() {
    _listenedMs = 0;
    _counted = false;
    _lastPos = audio.position;
    _lastAt = DateTime.now();
  }

  /// Adds the time since the last look, if the song simply played on (a seek doesn't count).
  void _count() {
    final s = current;
    if (s == null) return;
    final now = DateTime.now(), pos = audio.position;
    final moved = pos - _lastPos, passed = now.difference(_lastAt);
    _lastPos = pos;
    _lastAt = now;
    // Back at the start after a counted play (repeat one) begins a new listen.
    if (_counted && moved < const Duration(seconds: -5) && pos < const Duration(seconds: 5)) {
      _resetListening();
      return;
    }
    if (moved > Duration.zero && (moved - passed).abs() < const Duration(milliseconds: 800)) {
      _listenedMs += moved.inMilliseconds;
    }
    final need = s.duration.inMilliseconds > 60000 ? 30000 : (s.duration.inMilliseconds / 2).round();
    if (!_counted && _listenedMs >= need) {
      _counted = true;
      Store.instance.logPlay(s.id);
    }
  }

  /// Plays [songs] starting at [index]. With [shuffled] the order is mixed first.
  Future<void> playList(List<Song> songs, {int index = 0, bool shuffled = false}) async {
    if (songs.isEmpty) return;
    final list = List.of(songs);
    var start = index;
    if (shuffled) {
      list.shuffle();
      start = 0;
    }
    queue = list;
    final sent = audio.setSongs(list, start);
    _resetListening();
    _heart = null;
    _syncHeart();
    notifyListeners();
    await sent;
    unawaited(audio.play());
  }

  void togglePlay() {
    if (audio.playing) {
      audio.pause();
    } else {
      audio.play();
    }
  }

  Future<void> next() async {
    await audio.seekToNext();
  }

  Future<void> previous() async {
    if (audio.position > const Duration(seconds: 3) || !audio.hasPrevious) {
      await audio.seek(Duration.zero);
    } else {
      await audio.seekToPrevious();
    }
  }

  /// Jump to a song in the queue (by its position in [queue]) and play it.
  Future<void> skipTo(int index) async {
    if (index < 0 || index >= queue.length) return;
    await audio.seek(Duration.zero, index: index);
    if (!audio.playing) await audio.play();
  }

  Future<void> toggleShuffle() => audio.setShuffleModeEnabled(!audio.shuffleModeEnabled);

  Future<void> cycleLoop() {
    switch (audio.loopMode) {
      case LoopMode.off:
        return audio.setLoopMode(LoopMode.all);
      case LoopMode.all:
        return audio.setLoopMode(LoopMode.one);
      case LoopMode.one:
        return audio.setLoopMode(LoopMode.off);
    }
  }
}
