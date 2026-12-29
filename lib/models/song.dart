/// One song found on the phone.
class Song {
  final int id;
  final String title;
  final String artist;
  final String album;
  final int albumId;
  final Duration duration;
  final int dateAdded;
  final int track;
  final int year;

  Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.albumId,
    required this.duration,
    required this.dateAdded,
    required this.track,
    required this.year,
  });

  // Worked out once, the first time they're needed, instead of on every search or sort.
  late final String titleKey = title.toLowerCase();
  late final String artistKey = artist.toLowerCase();
  late final String albumKey = album.toLowerCase();

  /// The song as a short list, for the saved copy of the library.
  List<Object> toRow() =>
      [id, title, artist, album, albumId, duration.inMilliseconds, dateAdded, track, year];

  factory Song.fromRow(List<dynamic> r) => Song(
        id: r[0] as int,
        title: r[1] as String,
        artist: r[2] as String,
        album: r[3] as String,
        albumId: r[4] as int,
        duration: Duration(milliseconds: r[5] as int),
        dateAdded: r[6] as int,
        track: r[7] as int,
        year: r[8] as int,
      );

  factory Song.fromMap(Map<String, dynamic> m) {
    String clean(Object? v, String fallback) {
      final s = (v as String?)?.trim() ?? '';
      if (s.isEmpty || s == '<unknown>') return fallback;
      return s;
    }

    return Song(
      id: (m['id'] as num).toInt(),
      title: clean(m['title'], 'Unknown'),
      artist: clean(m['artist'], 'Unknown artist'),
      album: clean(m['album'], 'Unknown album'),
      albumId: (m['albumId'] as num? ?? 0).toInt(),
      duration: Duration(milliseconds: (m['duration'] as num? ?? 0).toInt()),
      dateAdded: (m['dateAdded'] as num? ?? 0).toInt(),
      track: (m['track'] as num? ?? 0).toInt(),
      year: (m['year'] as num? ?? 0).toInt(),
    );
  }
}

/// Songs grouped by album.
class Album {
  final int id;
  final String name;
  final String artist;
  final int year;
  final List<Song> songs;
  Album({required this.id, required this.name, required this.artist, required this.year, required this.songs});

  late final String nameKey = name.toLowerCase();
  late final String artistKey = artist.toLowerCase();

  Duration get length => songs.fold(Duration.zero, (a, s) => a + s.duration);
}

/// Songs grouped by artist.
class Artist {
  final String name;
  final List<Song> songs;
  final List<Album> albums;
  const Artist({required this.name, required this.songs, required this.albums});
}

/// A playlist the user made.
class Playlist {
  final String id;
  String name;
  String description;
  final List<int> songIds;

  Playlist({required this.id, required this.name, this.description = '', List<int>? songIds})
      : songIds = songIds ?? [];

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'description': description, 'songs': songIds};

  factory Playlist.fromJson(Map<String, dynamic> m) => Playlist(
        id: m['id'] as String,
        name: m['name'] as String? ?? 'Playlist',
        description: m['description'] as String? ?? '',
        songIds: ((m['songs'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
      );
}

String formatDuration(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

String formatLength(Duration d) {
  if (d.inHours > 0) return '${d.inHours} HR ${d.inMinutes % 60} MIN';
  return '${d.inMinutes} MIN';
}

const _romanNumerals = [
  (1000, 'M'), (900, 'CM'), (500, 'D'), (400, 'CD'), (100, 'C'), (90, 'XC'),
  (50, 'L'), (40, 'XL'), (10, 'X'), (9, 'IX'), (5, 'V'), (4, 'IV'), (1, 'I'),
];

String roman(int n) {
  if (n <= 0) return '·';
  final b = StringBuffer();
  var x = n;
  for (final (v, r) in _romanNumerals) {
    while (x >= v) {
      b.write(r);
      x -= v;
    }
  }
  return b.toString();
}
