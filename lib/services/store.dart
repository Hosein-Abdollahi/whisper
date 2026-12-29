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

  /// These go up when that part changes, so a screen can redraw only for what it shows.
  int playsVersion = 0;
  int likedVersion = 0;
  int playlistsVersion = 0;

  File? _playsLog;

  Future<void> load() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      _playsLog = File('${dir.path}/plays.log');
      final file = File('${dir.path}/vespers.json');
      Map<String, dynamic> m = const {};
      if (await file.exists()) {
        try {
          m = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        } catch (e) {
          // Keep the unreadable file aside instead of writing over it.
          await file.rename('${file.path}.broken');
        }
      }
      playlists
        ..clear()
        ..addAll(((m['playlists'] as List?) ?? const [])
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map))));
      liked
        ..clear()
        ..addAll(((m['liked'] as List?) ?? const []).map((e) => (e as num).toInt()));
      _likedSet
        ..clear()
        ..addAll(liked);
      final s = Map<String, dynamic>.from((m['settings'] as Map?) ?? const {});
      wallpaper = s['wallpaper'] as String? ?? 'random';
      darkness = (s['darkness'] as num? ?? 0.6).toDouble();
      followClock = s['followClock'] as bool? ?? true;
      await _loadPlays(m['plays'] as List?);
      // Only now, with everything read, is it safe to save over the file.
      _file = file;
    } catch (e) {
      debugPrint('Store load failed: $e');
    }
    loaded = true;
    notifyListeners();
  }

  /// Plays live in their own file, one line each ("songId,seconds"), so counting a play adds
  /// a line instead of rewriting the whole history. [old] is the list from versions before
  /// 1.0.2, which is moved over once.
  Future<void> _loadPlays(List? old) async {
    final log = _playsLog!;
    plays.clear();
    if (await log.exists()) {
      plays.addAll(parsePlays(await log.readAsString()));
      return;
    }
    if (old == null || old.isEmpty) return;
    plays.addAll([
      for (final e in old) (((e as List)[0] as num).toInt(), (e[1] as num).toInt()),
    ]);
    // Written whole and then renamed, so a crash halfway can't lose anything.
    try {
      final tmp = File('${log.path}.tmp');
      await tmp.writeAsString([for (final p in plays) '${p.$1},${p.$2}\n'].join(), flush: true);
      await tmp.rename(log.path);
    } catch (_) {
      _playsLog = null; // don't start a new log beside the old history; try again next time
      rethrow;
    }
  }

  static List<(int, int)> parsePlays(String text) {
    final out = <(int, int)>[];
    for (final line in text.split('\n')) {
      final c = line.indexOf(',');
      if (c < 1) continue;
      final id = int.tryParse(line.substring(0, c)), t = int.tryParse(line.substring(c + 1));
      if (id != null && t != null) out.add((id, t));
    }
    return out;
  }

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _writing = Future.value();

  void _save() => _writing = _writing.then((_) async {
        final f = _file;
        if (f == null) return;
        try {
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsString(jsonEncode({
            'playlists': [for (final p in playlists) p.toJson()],
            'liked': liked,
            'settings': {'wallpaper': wallpaper, 'darkness': darkness, 'followClock': followClock},
          }));
          await tmp.rename(f.path);
        } catch (e) {
          debugPrint('Store save failed: $e');
        }
      });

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
  final Set<int> _likedSet = {};
  bool isLiked(int id) => _likedSet.contains(id);

  void toggleLike(int id) {
    if (_likedSet.remove(id)) {
      liked.remove(id);
    } else {
      _likedSet.add(id);
      liked.add(id);
    }
    likedVersion++;
    _changed();
  }

  // ---------------------------------------------------------------- plays
  void logPlay(int songId) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    plays.add((songId, now));
    playsVersion++;
    notifyListeners();
    _writing = _writing.then((_) async {
      try {
        await _playsLog?.writeAsString('$songId,$now\n', mode: FileMode.append);
      } catch (e) {
        debugPrint('Could not save a play: $e');
      }
    });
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
    playlistsVersion++;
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
    playlistsVersion++;
    _changed();
  }

  void removeFromPlaylist(Playlist p, int songId) {
    p.songIds.remove(songId);
    playlistsVersion++;
    _changed();
  }

  void reorderPlaylist(Playlist p, int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final id = p.songIds.removeAt(oldIndex);
    p.songIds.insert(newIndex, id);
    playlistsVersion++;
    _changed();
  }

  void renamePlaylist(Playlist p, String name, String description) {
    p.name = name.trim().isEmpty ? p.name : name.trim();
    p.description = description.trim();
    playlistsVersion++;
    _changed();
  }

  void deletePlaylist(Playlist p) {
    playlists.remove(p);
    playlistsVersion++;
    _changed();
  }
}
