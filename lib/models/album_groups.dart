import 'song.dart';

/// Builds the album list.
///
/// Android gives an album a different id when its songs sit in different folders, or when
/// their tags differ slightly ("Jutes" and "Jutes feat. Someone"), so one album could show up
/// several times. Here, ids are joined when the album name is the same and they share an artist.
class AlbumGroups {
  /// Albums, A–Z. Tracks inside each album follow the track number.
  final List<Album> albums;

  final Map<int, Album> _byAndroidId;
  final Map<int, List<int>> _siblings;

  AlbumGroups._(this.albums, this._byAndroidId, this._siblings);

  /// The album that holds Android's album [id].
  Album? byId(int id) => _byAndroidId[id];

  /// Other Android ids that belong to the same album as [id].
  Iterable<int> siblings(int id) => (_siblings[id] ?? const <int>[]).where((x) => x != id);

  factory AlbumGroups(List<Song> songs) {
    final byId = <int, List<Song>>{};
    for (final s in songs) {
      (byId[s.albumId] ??= []).add(s);
    }

    // Join ids: same album name, and at least one artist in common.
    final parent = {for (final id in byId.keys) id: id};
    int root(int id) {
      while (parent[id] != id) {
        id = parent[id]!;
      }
      return id;
    }

    final seen = <(String, String), int>{};
    byId.forEach((id, tracks) {
      final name = tidy(tracks.first.album);
      if (name.isEmpty || name == 'unknown album') return;
      for (final artist in {for (final t in tracks) ...artistNames(t.artist)}) {
        final other = seen.putIfAbsent((name, artist), () => id);
        final a = root(other), b = root(id);
        if (a != b) parent[b] = a;
      }
    });

    final members = <int, List<int>>{};
    for (final id in byId.keys) {
      (members[root(id)] ??= []).add(id);
    }

    final albums = <Album>[];
    final byAndroidId = <int, Album>{};
    final siblings = <int, List<int>>{};
    for (final ids in members.values) {
      // The part with the most songs gives the album its name and cover.
      ids.sort((a, b) => byId[b]!.length != byId[a]!.length
          ? byId[b]!.length.compareTo(byId[a]!.length)
          : a.compareTo(b));
      final tracks = [for (final id in ids) ...byId[id]!]
        ..sort((a, b) => a.track != b.track ? a.track.compareTo(b.track) : a.title.compareTo(b.title));
      final album = Album(
        id: ids.first,
        name: byId[ids.first]!.first.album,
        artist: _albumArtist(tracks),
        year: tracks.fold(0, (y, t) => t.year > y ? t.year : y),
        songs: tracks,
      );
      albums.add(album);
      for (final id in ids) {
        byAndroidId[id] = album;
        if (ids.length > 1) siblings[id] = ids;
      }
    }
    albums.sort((a, b) => a.nameKey.compareTo(b.nameKey));
    return AlbumGroups._(albums, byAndroidId, siblings);
  }

  static String _albumArtist(List<Song> tracks) {
    final names = {for (final t in tracks) t.artist};
    if (names.length == 1) return names.first;
    // "Jutes", "Jutes feat. A", "Jutes & B": the album is by Jutes.
    final shortest = names.reduce((a, b) => b.length < a.length ? b : a);
    final main = artistNames(shortest);
    if (main.length == 1 && names.every((n) => artistNames(n).contains(main.first))) return shortest;
    return 'Various artists';
  }

  static final _split =
      RegExp(r'[,;/&+،]|[\(\[]?\b(?:feat|ft|featuring|vs|with)\b\.?| x ', caseSensitive: false);

  /// The separate artists in a tag like "Jutes feat. A & B", tidied for comparing.
  static Set<String> artistNames(String artist) => {
        for (final part in artist.split(_split))
          if (tidy(part.replaceAll(RegExp(r'[\(\)\[\]]'), ' ')) case final n
              when n.isNotEmpty && n != 'unknown artist')
            n,
      };

  static final _invisible = RegExp('[\u200B-\u200F\u202A-\u202E\u2060\uFEFF]');
  static final _quotes = RegExp('[\u2018\u2019\u02BC\u0060\u00B4]');
  static final _dashes = RegExp('[\u2010-\u2015\u2212]');
  static final _spaces = RegExp(r'\s+');

  /// Evens out differences you can't see or wouldn't call a different name.
  static String tidy(String s) => s
      .replaceAll(_invisible, '')
      .replaceAll(_quotes, "'")
      .replaceAll(_dashes, '-')
      .replaceAll('\u064A', '\u06CC') // Arabic and Persian ye
      .replaceAll('\u0643', '\u06A9') // Arabic and Persian kaf
      .replaceAll(_spaces, ' ')
      .trim()
      .toLowerCase();
}
