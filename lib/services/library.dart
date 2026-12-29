import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/album_groups.dart';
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

  /// Goes up each time the songs (or the loading state) change.
  int version = 0;

  void _changed() {
    version++;
    notifyListeners();
  }

  // The list from last time, saved so the app can show your music at once and check for
  // new songs afterwards. [_signature] is Android's fingerprint of that list.
  String? _signature;
  File? _cacheFile;
  Future<void>? _warm;

  /// Shows last time's songs. Called as the app starts, while the welcome screen plays.
  Future<void> warmUp() => _warm ??= _readCache();

  Future<void> _readCache() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final path = '${dir.path}/library.json';
      _cacheFile = File(path);
      final saved = await _parseCache(path);
      if (saved == null || loaded) return;
      _signature = saved.$1;
      _setSongs(saved.$2);
      loaded = true;
      _changed();
    } catch (e) {
      debugPrint('No saved library: $e');
    }
  }

  /// Reads the saved list away from the screen's thread, so the opening animation stays smooth.
  static Future<(String, List<Song>)?> _parseCache(String path) => Isolate.run(() {
        final f = File(path);
        if (!f.existsSync()) return null;
        final m = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        final songs = [for (final r in m['songs'] as List) Song.fromRow(r as List)];
        return songs.isEmpty ? null : (m['signature'] as String, songs);
      });

  Future<void> _writeCache() async {
    final f = _cacheFile;
    if (f == null) return;
    try {
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode({
        'signature': _signature,
        'songs': [for (final s in songs) s.toRow()],
      }));
      await tmp.rename(f.path);
    } catch (e) {
      debugPrint('Could not save the library: $e');
    }
  }

  void _setSongs(List<Song> list) {
    songs = list;
    _groups = null;
    _artists = null;
    _byName = null;
    _byId = {for (final s in list) s.id: s};
  }

  /// Reads the songs from the phone. With [ask] false it never shows a permission question.
  Future<void> load({bool ask = true}) async {
    if (loading) return;
    loading = true;
    if (!loaded) _changed();
    await warmUp();

    final granted = ask ? await _askPermission() : await _hasPermission();
    if (!granted) {
      permissionDenied = true;
      _signature = null;
      _setSongs([]);
      loading = false;
      loaded = true;
      _changed();
      return;
    }

    var changed = permissionDenied || error != null || !loaded;
    permissionDenied = false;
    try {
      // Android answers with no list when nothing has changed since last time.
      final raw = await _channel.invokeMapMethod<String, dynamic>('songs', {'signature': _signature});
      final list = raw?['songs'] as List?;
      if (list != null) {
        _setSongs([for (final e in list) Song.fromMap(Map<String, dynamic>.from(e as Map))]);
        _signature = raw!['signature'] as String?;
        unawaited(_writeCache());
        changed = true;
      }
      error = null;
    } catch (e) {
      error = e.toString();
      changed = true;
    }
    loading = false;
    loaded = true;
    if (changed) _changed();
  }

  /// Checks for new or deleted songs when you come back to the app.
  Future<void> refresh() async {
    if (loaded && !permissionDenied) await load(ask: false);
  }

  Future<bool> _hasPermission() async =>
      await Permission.audio.isGranted || await Permission.storage.isGranted;

  Future<bool> _askPermission() async {
    // Android 13+ uses READ_MEDIA_AUDIO ("audio"), older phones use storage.
    final results = await [Permission.audio, Permission.storage].request();
    return results.values.any((s) => s.isGranted || s.isLimited);
  }

  Future<bool> get isPermanentlyDenied async =>
      await Permission.audio.isPermanentlyDenied && await Permission.storage.isPermanentlyDenied;

  AlbumGroups? _groups;
  List<Artist>? _artists;
  Map<String, Artist>? _byName;

  AlbumGroups get _albumGroups => _groups ??= AlbumGroups(songs);

  /// Albums, A–Z.
  List<Album> get albums => _albumGroups.albums;

  /// Artists, A–Z.
  List<Artist> get artists {
    if (_artists != null) return _artists!;
    final byName = <String, List<Song>>{};
    for (final s in songs) {
      (byName[s.artist] ??= []).add(s);
    }
    final list = [
      for (final e in byName.entries)
        Artist(
          name: e.key,
          songs: e.value,
          albums: {for (final s in e.value) _albumGroups.byId(s.albumId)!}.toList()
            ..sort((a, b) => a.nameKey.compareTo(b.nameKey)),
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    _byName = {for (final a in list) a.name: a};
    return _artists = list;
  }

  Album? albumById(int id) => _albumGroups.byId(id);

  Artist? artistByName(String name) {
    artists;
    return _byName![name];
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
      var bytes = await _readArt(albumId);
      // No cover here: another part of the same album may have it.
      for (final other in _albumGroups.siblings(albumId)) {
        if (bytes != null) break;
        bytes = await _readArt(other);
      }
      _art[albumId] = bytes;
      _pendingArt.remove(albumId);
      return bytes;
    });
  }

  Future<Uint8List?> _readArt(int albumId) async {
    try {
      return await _channel.invokeMethod<Uint8List>('art', {'albumId': albumId, 'size': 512});
    } catch (_) {
      return null;
    }
  }
}
