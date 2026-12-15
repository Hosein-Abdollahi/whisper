import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/song.dart';

/// Reads the songs on the phone (through MainActivity.kt) and caches album art.
class Library extends ChangeNotifier {
  Library._();
  static final Library instance = Library._();

  static const _channel = MethodChannel('vespers/media');

  List<Song> songs = [];
  bool loading = false;
  bool loaded = false;
  bool permissionDenied = false;
  String? error;

  final Map<int, Uint8List?> _art = {};
  final Map<int, Future<Uint8List?>> _pendingArt = {};

  Future<void> load() async {
    if (loading) return;
    loading = true;
    notifyListeners();

    final granted = await _askPermission();
    if (!granted) {
      permissionDenied = true;
      loading = false;
      loaded = true;
      notifyListeners();
      return;
    }
    permissionDenied = false;

    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('songs') ?? const [];
      songs = raw.map((e) => Song.fromMap(Map<String, dynamic>.from(e as Map))).toList();
      _albums = null;
      _artists = null;
      _byId = {for (final s in songs) s.id: s};
      error = null;
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    loaded = true;
    notifyListeners();
  }

  Future<bool> _askPermission() async {
    // Android 13+ uses READ_MEDIA_AUDIO ("audio"), older phones use storage.
    final results = await [Permission.audio, Permission.storage].request();
    return results.values.any((s) => s.isGranted || s.isLimited);
  }

  Future<bool> get isPermanentlyDenied async =>
      await Permission.audio.isPermanentlyDenied && await Permission.storage.isPermanentlyDenied;

  List<Album>? _albums;
  List<Artist>? _artists;

  /// Albums, A–Z. Tracks inside each album follow the track number.
  List<Album> get albums {
    if (_albums != null) return _albums!;
    final byId = <int, List<Song>>{};
    for (final s in songs) {
      byId.putIfAbsent(s.albumId, () => []).add(s);
    }
    final list = byId.entries.map((e) {
      final tracks = List.of(e.value)
        ..sort((a, b) => a.track != b.track ? a.track.compareTo(b.track) : a.title.compareTo(b.title));
      final artists = tracks.map((t) => t.artist).toSet();
      return Album(
        id: e.key,
        name: tracks.first.album,
        artist: artists.length == 1 ? artists.first : 'Various artists',
        year: tracks.map((t) => t.year).fold(0, (a, b) => a > b ? a : b),
        songs: tracks,
      );
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _albums = list;
  }

  /// Artists, A–Z.
  List<Artist> get artists {
    if (_artists != null) return _artists!;
    final byName = <String, List<Song>>{};
    for (final s in songs) {
      byName.putIfAbsent(s.artist, () => []).add(s);
    }
    final albumList = albums;
    final list = byName.entries.map((e) {
      final ids = e.value.map((s) => s.albumId).toSet();
      return Artist(name: e.key, songs: e.value, albums: albumList.where((a) => ids.contains(a.id)).toList());
    }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _artists = list;
  }

  Album? albumById(int id) {
    for (final a in albums) {
      if (a.id == id) return a;
    }
    return null;
  }

  Artist? artistByName(String name) {
    for (final a in artists) {
      if (a.name == name) return a;
    }
    return null;
  }

  /// Newest songs first (sorted once, then reused until the library reloads).
  List<Song>? _newest;
  List<Song>? _newestOf;
  List<Song> get newest {
    if (_newest == null || !identical(_newestOf, songs)) {
      final list = List.of(songs);
      list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
      _newest = list;
      _newestOf = songs;
    }
    return _newest!;
  }

  Map<int, Song> _byId = {};
  Song? byId(int id) => _byId[id];

  bool hasArt(int albumId) => _art.containsKey(albumId);
  Uint8List? cachedArt(int albumId) => _art[albumId];

  Future<Uint8List?> art(int albumId) {
    if (_art.containsKey(albumId)) return Future.value(_art[albumId]);
    return _pendingArt.putIfAbsent(albumId, () async {
      Uint8List? bytes;
      try {
        bytes = await _channel.invokeMethod<Uint8List>('art', {'albumId': albumId, 'size': 512});
      } catch (_) {
        bytes = null;
      }
      _art[albumId] = bytes;
      _pendingArt.remove(albumId);
      return bytes;
    });
  }
}
