import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'album.dart';
import 'shell.dart';

enum _Tab { songs, albums, artists }

/// The library: songs, albums or artists, with search and sort.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  String _query = '';
  _Tab _tab = _Tab.albums;
  final Map<_Tab, int> _sort = {_Tab.songs: 0, _Tab.albums: 0, _Tab.artists: 0};

  static const _sortNames = {
    _Tab.songs: ['Title A–Z', 'Artist A–Z', 'Album A–Z', 'Recently added'],
    _Tab.albums: ['Album A–Z', 'Artist A–Z', 'Newest year'],
    _Tab.artists: ['Artist A–Z', 'Most songs'],
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // The filtered and sorted list, kept until the search, the sort or the library changes.
  Object? _shownFor;
  List<Object> _shown = const [];

  List<T> _list<T extends Object>(Library lib, List<T> Function(Library lib, String q) make) {
    final q = _query.trim().toLowerCase();
    final now = (_tab, _sort[_tab], q, lib.version);
    if (now != _shownFor) {
      _shown = make(lib, q);
      _shownFor = now;
    }
    return _shown as List<T>;
  }

  static int _two(int first, int second) => first != 0 ? first : second;

  List<Song> _songs(Library lib, String q) {
    final list = q.isEmpty
        ? List.of(lib.songs)
        : lib.songs.where((s) => s.titleKey.contains(q) || s.artistKey.contains(q) || s.albumKey.contains(q)).toList();
    switch (_sort[_Tab.songs]) {
      case 1:
        list.sort((a, b) => _two(a.artistKey.compareTo(b.artistKey), a.titleKey.compareTo(b.titleKey)));
      case 2:
        list.sort((a, b) => _two(a.albumKey.compareTo(b.albumKey), a.track.compareTo(b.track)));
      case 3:
        list.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
      default:
        list.sort((a, b) => a.titleKey.compareTo(b.titleKey));
    }
    return list;
  }

  List<Album> _albums(Library lib, String q) {
    final list = lib.albums.where((a) => q.isEmpty || a.nameKey.contains(q) || a.artistKey.contains(q)).toList();
    switch (_sort[_Tab.albums]) {
      case 1:
        list.sort((a, b) => a.artistKey.compareTo(b.artistKey));
      case 2:
        list.sort((a, b) => b.year.compareTo(a.year));
      default:
        break; // already A–Z
    }
    return list;
  }

  List<Artist> _artists(Library lib, String q) {
    final list = lib.artists.where((a) => q.isEmpty || a.name.toLowerCase().contains(q)).toList();
    if (_sort[_Tab.artists] == 1) list.sort((a, b) => b.songs.length.compareTo(a.songs.length));
    return list;
  }

  Future<void> _pickSort() async {
    final names = _sortNames[_tab]!;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF0F0709),
      shape: const Border(top: BorderSide(color: V.crimson)),
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Text('SORT BY', style: V.label(11)),
            const SizedBox(height: 6),
            for (var i = 0; i < names.length; i++)
              ListTile(
                title: Text(names[i], style: V.serif(19, color: i == _sort[_tab] ? V.crimsonLight : V.boneBright)),
                trailing: i == _sort[_tab] ? const DiamondCheck(true) : null,
                onTap: () => Navigator.of(c).pop(i),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _sort[_tab] = picked);
  }

  @override
  Widget build(BuildContext context) {
    final lib = Library.instance;
    final player = Player.instance;
    return Select(
      on: lib,
      pick: () => lib.version,
      builder: (context, _) {
        final count = switch (_tab) {
          _Tab.songs => '${lib.songs.length} SONGS',
          _Tab.albums => '${lib.albums.length} ALBUMS',
          _Tab.artists => '${lib.artists.length} ARTISTS',
        };
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageTitle('Library',
                  trailing: Padding(
                    padding: const EdgeInsets.only(bottom: 8, right: 8),
                    child: Text(count, style: V.label(10)),
                  )),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  style: V.serif(18, color: V.boneBright),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search songs, albums or artists',
                    hintStyle: V.serif(17, color: V.muted, italic: true),
                    prefixIcon: const Icon(Icons.search_rounded, color: V.silver, size: 20),
                    prefixIconConstraints: const BoxConstraints(minWidth: 34),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.close_rounded, color: V.silver, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x668F8A92))),
                    focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: V.crimson)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: UnderlineTabs(
                        labels: const ['SONGS', 'ALBUMS', 'ARTISTS'],
                        index: _tab.index,
                        onChanged: (i) => setState(() => _tab = _Tab.values[i]),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _pickSort,
                      icon: const Icon(Icons.expand_more_rounded, size: 16, color: V.muted),
                      label: Text(_sortNames[_tab]![_sort[_tab]!], style: V.serif(15, color: V.muted)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: switch (_tab) {
                  _Tab.songs => _songList(_list(lib, _songs), player),
                  _Tab.albums => _albumGrid(_list(lib, _albums)),
                  _Tab.artists => _artistList(_list(lib, _artists)),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _empty() => Center(
        child: Text(Library.instance.loading ? 'Gathering your music…' : 'Nothing here.',
            style: V.serif(18, color: V.muted, italic: true)),
      );

  Widget _songList(List<Song> songs, Player player) {
    if (songs.isEmpty) return _empty();
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: songs.length,
      itemExtent: 64,
      itemBuilder: (context, i) {
        final s = songs[i];
        return SongRow(
          song: s,
          subtitle: '${s.artist} · ${s.album}',
          markCurrent: true,
          trailing: Text(formatDuration(s.duration), style: V.serif(15, color: V.muted)),
          onTap: () {
            player.playList(songs, index: i);
            openNowPlaying(context);
          },
          onLongPress: () => showAddToPlaylist(context, [s.id]),
        );
      },
    );
  }

  Widget _albumGrid(List<Album> albums) {
    if (albums.isEmpty) return _empty();
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 18,
        childAspectRatio: 0.74,
      ),
      itemCount: albums.length,
      itemBuilder: (context, i) {
        final a = albums[i];
        return GestureDetector(
          onTap: () => pushPage(context, AlbumScreen(albumId: a.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(border: Border.all(color: const Color(0x4D8F8A92))),
                  child: ArtImage(albumId: a.id, large: true),
                ),
              ),
              const SizedBox(height: 6),
              Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(17, color: V.boneBright)),
              Text('${a.artist} · ${a.songs.length} songs',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(14, color: V.muted, italic: true)),
            ],
          ),
        );
      },
    );
  }

  Widget _artistList(List<Artist> artists) {
    if (artists.isEmpty) return _empty();
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: artists.length,
      itemExtent: 86,
      itemBuilder: (context, i) {
        final a = artists[i];
        final albums = a.albums.length;
        return InkWell(
          onTap: () => pushPage(context, ArtistScreen(name: a.name)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                ArchPortrait(albumId: a.songs.first.albumId),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(19, color: V.boneBright)),
                      Text('$albums album${albums == 1 ? '' : 's'} · ${a.songs.length} songs',
                          style: V.serif(15, color: V.muted, italic: true)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: V.silver),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Artist picture in an arched frame, like a small church window.
class ArchPortrait extends StatelessWidget {
  final int albumId;
  final double width;
  const ArchPortrait({super.key, required this.albumId, this.width = 54});

  @override
  Widget build(BuildContext context) {
    final h = width * 1.22;
    final r = Radius.circular(width / 2);
    return Container(
      width: width,
      height: h,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x8C8F8A92)),
        borderRadius: BorderRadius.only(
            topLeft: r, topRight: r, bottomLeft: const Radius.circular(2), bottomRight: const Radius.circular(2)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.only(
            topLeft: Radius.circular(width / 2 - 2),
            topRight: Radius.circular(width / 2 - 2),
            bottomLeft: const Radius.circular(1),
            bottomRight: const Radius.circular(1)),
        child: ArtImage(albumId: albumId, large: true),
      ),
    );
  }
}
