import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/song.dart';

/// Everything Whisper remembers: playlists, liked songs, every play, and settings.
/// Saved as one JSON file in the app's private folder.
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const wallpapers = ['webs', 'roses', 'angels', 'crosses'];
  static const wallpaperNames = {
    'webs': 'Webs',
    'roses': 'Roses & Cross',
    'angels': 'Fallen Angels',
    'crosses': 'Crosses',
  };

  final List<Playlist> playlists = [];
  final List<int> liked = []; // newest last
  final List<(int, int)> plays = []; // (songId, epoch seconds)

  String wallpaper = 'random';
  double darkness = 0.6;
  bool followClock = true;

  /// The wallpaper picked for this session when the setting is Random.
  late String sessionWallpaper = wallpapers[Random().nextInt(wallpapers.length)];

  File? _file;
  Timer? _saveTimer;
  bool loaded = false;

  String get currentWallpaper => wallpaper == 'random' ? sessionWallpaper : wallpaper;
  String wallpaperAsset(String id) => 'assets/images/wall_$id.jpg';

  Future<void> load() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      _file = File('${dir.path}/vespers.json');
      if (await _file!.exists()) {
        final m = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
        playlists
          ..clear()
          ..addAll(((m['playlists'] as List?) ?? const [])
              .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map))));
        liked
          ..clear()
          ..addAll(((m['liked'] as List?) ?? const []).map((e) => (e as num).toInt()));
        plays
          ..clear()
          ..addAll(((m['plays'] as List?) ?? const []).map((e) {
            final l = e as List;
            return ((l[0] as num).toInt(), (l[1] as num).toInt());
          }));
        final s = Map<String, dynamic>.from((m['settings'] as Map?) ?? const {});
        wallpaper = s['wallpaper'] as String? ?? 'random';
        darkness = (s['darkness'] as num? ?? 0.6).toDouble();
        followClock = s['followClock'] as bool? ?? true;
      }
    } catch (e) {
      debugPrint('Store load failed: $e');
    }
    loaded = true;
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    final m = {
      'playlists': playlists.map((p) => p.toJson()).toList(),
      'liked': liked,
      'plays': plays.map((p) => [p.$1, p.$2]).toList(),
      'settings': {'wallpaper': wallpaper, 'darkness': darkness, 'followClock': followClock},
    };
    try {
      await f.writeAsString(jsonEncode(m));
    } catch (e) {
      debugPrint('Store save failed: $e');
    }
  }

  // ---------------------------------------------------------------- settings
  void setWallpaper(String id) {
    wallpaper = id;
    _changed();
  }

  void setDarkness(double v) {
    darkness = v;
    _changed();
  }

  void setFollowClock(bool v) {
    followClock = v;
    _changed();
  }

  // ---------------------------------------------------------------- liked
  bool isLiked(int id) => liked.contains(id);

  void toggleLike(int id) {
    if (!liked.remove(id)) liked.add(id);
    _changed();
  }

  // ---------------------------------------------------------------- plays
  void logPlay(int songId) {
    plays.add((songId, DateTime.now().millisecondsSinceEpoch ~/ 1000));
    _changed();
  }

  /// Song ids with play counts since [since] (null = all time), most played first.
  List<(int, int)> mostPlayed({DateTime? since, int limit = 25}) {
    final from = since == null ? 0 : since.millisecondsSinceEpoch ~/ 1000;
    final counts = <int, int>{};
    for (final (id, t) in plays) {
      if (t >= from) counts[id] = (counts[id] ?? 0) + 1;
    }
    final list = counts.entries.map((e) => (e.key, e.value)).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return list.take(limit).toList();
  }

  /// Most recent plays first: (songId, time).
  List<(int, DateTime)> recentPlays({int limit = 60}) {
    final out = <(int, DateTime)>[];
    for (var i = plays.length - 1; i >= 0 && out.length < limit; i--) {
      out.add((plays[i].$1, DateTime.fromMillisecondsSinceEpoch(plays[i].$2 * 1000)));
    }
    return out;
  }

  /// Distinct recently played song ids, newest first.
  List<int> recentSongIds({int limit = 12}) {
    final seen = <int>{};
    final out = <int>[];
    for (var i = plays.length - 1; i >= 0 && out.length < limit; i--) {
      if (seen.add(plays[i].$1)) out.add(plays[i].$1);
    }
    return out;
  }

  // ---------------------------------------------------------------- playlists
  Playlist createPlaylist(String name, {String description = ''}) {
    final p = Playlist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.trim().isEmpty ? 'Untitled' : name.trim(),
      description: description.trim(),
    );
    playlists.insert(0, p);
    _changed();
    return p;
  }

  Playlist? playlistById(String id) {
    for (final p in playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  void addToPlaylist(Playlist p, Iterable<int> songIds) {
    for (final id in songIds) {
      if (!p.songIds.contains(id)) p.songIds.add(id);
    }
    _changed();
  }

  void removeFromPlaylist(Playlist p, int songId) {
    p.songIds.remove(songId);
    _changed();
  }

  void reorderPlaylist(Playlist p, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final id = p.songIds.removeAt(oldIndex);
    p.songIds.insert(newIndex, id);
    _changed();
  }

  void renamePlaylist(Playlist p, String name, String description) {
    p.name = name.trim().isEmpty ? p.name : name.trim();
    p.description = description.trim();
    _changed();
  }

  void deletePlaylist(Playlist p) {
    playlists.remove(p);
    _changed();
  }
}
