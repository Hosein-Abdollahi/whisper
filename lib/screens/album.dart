import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'library.dart';
import 'shell.dart';

/// One album: framed cover, play / shuffle / add to playlist, tracks in Roman numerals.
class AlbumScreen extends StatelessWidget {
  final int albumId;
  const AlbumScreen({super.key, required this.albumId});

  @override
  Widget build(BuildContext context) {
    final player = Player.instance;
    final lib = Library.instance;
    return Select(
      on: lib,
      pick: () => lib.version,
      builder: (context, _) {
        final a = lib.albumById(albumId);
        if (a == null) return const SafeArea(child: BackBar());
        final meta = [if (a.year > 0) '${a.year}', '${a.songs.length} SONGS', formatLength(a.length)].join(' · ');
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BackBar(),
                    Center(
                      child: Container(
                        width: 220,
                        height: 220,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0x8C8F8A92)),
                          boxShadow: const [
                            BoxShadow(color: Color(0x99000000), blurRadius: 40, offset: Offset(0, 20)),
                            BoxShadow(color: Color(0x596E0F1F), blurRadius: 70),
                          ],
                        ),
                        child: ArtImage(albumId: a.id, large: true),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        children: [
                          Text(a.name, textAlign: TextAlign.center, style: V.blackletter(36)),
                          const SizedBox(height: 6),
                          Text(a.artist,
                              textAlign: TextAlign.center,
                              style: V.serif(19, color: const Color(0xFFC9A7AD), italic: true)),
                          const SizedBox(height: 6),
                          Text(meta, style: V.label(10, spacing: 2.5)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlineButton(
                          icon: Icons.shuffle_rounded,
                          text: 'SHUFFLE',
                          onTap: () => player.playList(a.songs, shuffled: true),
                        ),
                        const SizedBox(width: 14),
                        DiamondButton(size: 68, playing: false, onTap: () => player.playList(a.songs)),
                        const SizedBox(width: 14),
                        OutlineButton(
                          icon: Icons.playlist_add_rounded,
                          text: 'PLAYLIST',
                          onTap: () => showAddToPlaylist(context, a.songs.map((s) => s.id).toList()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
              // Only the rows on screen are built.
              SliverFixedExtentList.builder(
                itemExtent: 52,
                itemCount: a.songs.length,
                itemBuilder: (context, i) {
                  final s = a.songs[i];
                  return InkWell(
                    onTap: () => player.playList(a.songs, index: i),
                    onLongPress: () => showAddToPlaylist(context, [s.id]),
                    child: Container(
                      height: 52,
                      margin: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x1F8F8A92)))),
                      child: IfCurrent(
                          song: s,
                          builder: (context, current) => Row(
                                children: [
                                  SizedBox(
                                    width: 40,
                                    child: Text(roman(s.track > 0 ? s.track : i + 1),
                                        style: V.label(11, color: current ? V.crimsonLight : V.silver, spacing: 1)),
                                  ),
                                  Expanded(
                                    child: Text(s.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: V.serif(18, color: current ? V.crimsonLight : V.boneBright)),
                                  ),
                                  Text(formatDuration(s.duration), style: V.serif(15, color: V.muted)),
                                ],
                              )),
                    ),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        );
      },
    );
  }
}

/// One artist: their albums, then all their songs.
class ArtistScreen extends StatelessWidget {
  final String name;
  const ArtistScreen({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final player = Player.instance;
    final lib = Library.instance;
    return Select(
      on: lib,
      pick: () => lib.version,
      builder: (context, _) {
        final a = lib.artistByName(name);
        if (a == null) return const SafeArea(child: BackBar());
        final songs = List.of(a.songs)..sort((x, y) => x.title.toLowerCase().compareTo(y.title.toLowerCase()));
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BackBar(),
                    Center(child: ArchPortrait(albumId: a.songs.first.albumId, width: 130)),
                    const SizedBox(height: 14),
                    Text(a.name, textAlign: TextAlign.center, style: V.blackletter(36)),
                    const SizedBox(height: 6),
                    Text('${a.albums.length} ALBUMS · ${a.songs.length} SONGS',
                        textAlign: TextAlign.center, style: V.label(10, spacing: 2.5)),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlineButton(
                            icon: Icons.shuffle_rounded,
                            text: 'SHUFFLE',
                            onTap: () => player.playList(songs, shuffled: true)),
                        const SizedBox(width: 14),
                        DiamondButton(size: 68, playing: false, onTap: () => player.playList(songs)),
                      ],
                    ),
                    if (a.albums.isNotEmpty) ...[
                      const SectionLabel('ALBUMS'),
                      SizedBox(
                        height: 170,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: a.albums.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, i) {
                            final al = a.albums[i];
                            return GestureDetector(
                              onTap: () => pushPage(context, AlbumScreen(albumId: al.id)),
                              child: SizedBox(
                                width: 120,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                        width: 120,
                                        height: 120,
                                        child: ArtImage(albumId: al.id, large: true, size: 120)),
                                    const SizedBox(height: 6),
                                    Text(al.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(15)),
                                    Text(al.year > 0 ? '${al.year}' : '${al.songs.length} songs',
                                        style: V.serif(13, color: V.muted, italic: true)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    const SectionLabel('SONGS'),
                  ],
                ),
              ),
              SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (context, i) => SongRow(
                  song: songs[i],
                  subtitle: songs[i].album,
                  markCurrent: true,
                  trailing: Text(formatDuration(songs[i].duration), style: V.serif(15, color: V.muted)),
                  onTap: () => player.playList(songs, index: i),
                  onLongPress: () => showAddToPlaylist(context, [songs[i].id]),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 20)),
            ],
          ),
        );
      },
    );
  }
}
