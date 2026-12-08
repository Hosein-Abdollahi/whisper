import 'dart:async';

import 'package:flutter/foundation.dart';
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

  int? _countedIndexKey;
  int _listenedMs = 0;
  Duration _lastPos = Duration.zero;
  int? _trackKey;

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
    audio.playerStateStream.listen((_) => notifyListeners());
    audio.shuffleModeEnabledStream.listen((_) => notifyListeners());
    audio.loopModeStream.listen((_) => notifyListeners());
    audio.positionStream.listen(_onPosition);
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
    _lastPos = audio.position;
    _trackKey = DateTime.now().microsecondsSinceEpoch;
  }

  void _onPosition(Duration pos) {
    final s = current;
    if (s == null) return;
    final delta = pos - _lastPos;
    _lastPos = pos;
    // Only count normal forward playback, not seeks.
    if (audio.playing && delta > Duration.zero && delta < const Duration(milliseconds: 1500)) {
      _listenedMs += delta.inMilliseconds;
    }
    // A repeat of the same song (loop one) starts a new listen.
    if (pos < const Duration(seconds: 1) && _listenedMs > 5000 && _countedIndexKey == _trackKey) {
      _resetListening();
    }
    final need = s.duration.inMilliseconds > 60000 ? 30000 : (s.duration.inMilliseconds / 2).round();
    if (_listenedMs >= need && _countedIndexKey != _trackKey) {
      _countedIndexKey = _trackKey;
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
    await audio.setSongs(list, start);
    _resetListening();
    _heart = null;
    _syncHeart();
    notifyListeners();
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
    if (audio.hasNext) await audio.seekToNext();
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
