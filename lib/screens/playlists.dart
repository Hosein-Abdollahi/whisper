import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'shell.dart';

/// A playlist's cover: the cover of the last song added to it.
class PlaylistCover extends StatelessWidget {
  final Playlist playlist;
  final double? size;
  const PlaylistCover({super.key, required this.playlist, this.size});

  @override
  Widget build(BuildContext context) {
    final lib = Library.instance;
    Song? last;
    for (var i = playlist.songIds.length - 1; i >= 0 && last == null; i--) {
      last = lib.byId(playlist.songIds[i]);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(border: Border.all(color: const Color(0x598F8A92))),
      child: last == null
          ? Container(
              color: V.obsidian,
              alignment: Alignment.center,
              child: const Icon(Icons.queue_music_rounded, color: V.silver),
            )
          : ArtImage(albumId: last.albumId, large: true, size: size),
    );
  }
}

/// Bottom sheet to name a new playlist. Returns it, or null if cancelled.
Future<Playlist?> showNewPlaylistSheet(BuildContext context, {Playlist? editing}) {
  final name = TextEditingController(text: editing?.name ?? '');
  final desc = TextEditingController(text: editing?.description ?? '');
  return showModalBottomSheet<Playlist>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F0709),
    shape: const Border(top: BorderSide(color: V.crimson)),
    builder: (c) => Padding(
      padding: EdgeInsets.fromLTRB(22, 12, 22, 22 + MediaQuery.of(c).viewInsets.bottom),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 3, color: const Color(0x808F8A92))),
            const SizedBox(height: 14),
            Text(editing == null ? 'New playlist' : 'Edit playlist', style: V.blackletter(32)),
            const SizedBox(height: 16),
            Text('NAME', style: V.label(9, spacing: 2.5)),
            TextField(
              controller: name,
              autofocus: true,
              style: V.serif(22, color: V.boneBright),
              decoration: const InputDecoration(
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: V.crimson)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: V.crimsonLight)),
              ),
            ),
            const SizedBox(height: 16),
            Text('DESCRIPTION (OPTIONAL)', style: V.label(9, spacing: 2.5)),
            TextField(
              controller: desc,
              style: V.serif(17, color: V.boneBright),
              decoration: InputDecoration(
                hintText: 'For grey afternoons',
                hintStyle: V.serif(17, color: V.muted, italic: true),
                enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x738F8A92))),
                focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: V.crimson)),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      shape: const RoundedRectangleBorder(),
                      side: const BorderSide(color: Color(0x738F8A92)),
                    ),
                    onPressed: () => Navigator.of(c).pop(),
                    child: Text('CANCEL', style: V.label(11, color: V.soft, spacing: 2.5)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GothicButton(
                    text: editing == null ? 'CREATE' : 'SAVE',
                    onTap: () {
                      final store = Store.instance;
                      if (editing != null) {
                        store.renamePlaylist(editing, name.text, desc.text);
                        Navigator.of(c).pop(editing);
                      } else {
                        Navigator.of(c).pop(store.createPlaylist(name.text, description: desc.text));
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Playlists tab: Liked pinned at the top, then your playlists, then "New playlist".
class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final p = await showNewPlaylistSheet(context);
    if (p != null && context.mounted) {
      pushPage(context, AddSongsScreen(playlistId: p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Select(
      on: Listenable.merge([store, Library.instance]),
      pick: () => (store.playlistsVersion, store.likedVersion, Library.instance.version),
      builder: (context, _) {
        final lists = store.playlists;
        return SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PageTitle('Playlists',
                    trailing: IconButton(
                      tooltip: 'New playlist',
                      onPressed: () => _create(context),
                      icon: const Icon(Icons.add_box_outlined, color: V.boneBright),
                    )),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: GestureDetector(
                    onTap: () => pushPage(context, const PlaylistScreen(liked: true)),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [V.deepCrimson, V.wine]),
                        border: Border.all(color: const Color(0xB3A3172D)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(color: V.obsidian, border: Border.all(color: const Color(0x808F8A92))),
                            child: const Icon(Icons.favorite_rounded, color: V.crimsonLight, size: 28),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Liked', style: V.blackletter(28)),
                                Text('${store.liked.length} songs you\'ve hearted',
                                    style: V.serif(15, color: const Color(0xFFE0C2C6), italic: true)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: V.bone),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SectionLabel('YOUR PLAYLISTS', padding: EdgeInsets.fromLTRB(20, 24, 20, 12))),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 18,
                    childAspectRatio: 0.76,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) {
                      if (i == lists.length) {
                        return GestureDetector(
                          onTap: () => _create(context),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AspectRatio(
                                aspectRatio: 1,
                                child: Container(
                                  decoration: BoxDecoration(border: Border.all(color: const Color(0x998F8A92))),
                                  child: const Icon(Icons.add_rounded, color: V.silver, size: 34),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text('New playlist', style: V.serif(17, color: V.muted)),
                            ],
                          ),
                        );
                      }
                      final p = lists[i];
                      return GestureDetector(
                        onTap: () => pushPage(context, PlaylistScreen(playlistId: p.id)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AspectRatio(aspectRatio: 1, child: PlaylistCover(playlist: p)),
                            const SizedBox(height: 6),
                            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(17, color: V.boneBright)),
                            Text('${p.songIds.length} songs', style: V.serif(14, color: V.muted, italic: true)),
                          ],
                        ),
                      );
                    },
                    childCount: lists.length + 1,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A playlist (or Liked): cover, play / shuffle / add, reorderable tracks.
class PlaylistScreen extends StatelessWidget {
  final String? playlistId;
  final bool liked;
  const PlaylistScreen({super.key, this.playlistId, this.liked = false});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final lib = Library.instance;
    final player = Player.instance;
    return Select(
      on: Listenable.merge([store, lib]),
      pick: () => (liked ? store.likedVersion : store.playlistsVersion, lib.version),
      builder: (context, _) {
        final p = liked ? null : store.playlistById(playlistId ?? '');
        if (!liked && p == null) return const SafeArea(child: BackBar());
        final ids = liked ? store.liked.reversed.toList() : p!.songIds;
        final songs = ids.map(lib.byId).whereType<Song>().toList();
        final length = songs.fold(Duration.zero, (a, s) => a + s.duration);

        Widget header = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BackBar(actions: [
              if (p != null)
                PopupMenuButton<String>(
                  tooltip: 'Playlist options',
                  color: const Color(0xFF140A0C),
                  icon: const Icon(Icons.more_horiz_rounded, color: V.soft),
                  onSelected: (v) async {
                    if (v == 'edit') {
                      await showNewPlaylistSheet(context, editing: p);
                    } else if (v == 'delete') {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          backgroundColor: const Color(0xFF140A0C),
                          title: Text('Delete "${p.name}"?', style: V.serif(22, color: V.boneBright)),
                          content: Text('The songs stay in your library.', style: V.serif(17, color: V.soft, italic: true)),
                          actions: [
                            TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text('CANCEL', style: V.label(11, color: V.soft))),
                            TextButton(onPressed: () => Navigator.of(d).pop(true), child: Text('DELETE', style: V.label(11, color: V.crimsonLight))),
                          ],
                        ),
                      );
                      if (ok == true && context.mounted) {
                        store.deletePlaylist(p);
                        Navigator.of(context).maybePop();
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text('Rename', style: V.serif(17))),
                    PopupMenuItem(value: 'delete', child: Text('Delete playlist', style: V.serif(17, color: V.crimsonLight))),
                  ],
                ),
            ]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    width: 150,
                    height: 150,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0x808F8A92)),
                      boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 34, offset: Offset(0, 16))],
                    ),
                    child: liked
                        ? Container(
                            color: V.obsidian,
                            child: const Icon(Icons.favorite_rounded, color: V.crimsonLight, size: 56),
                          )
                        : PlaylistCover(playlist: p!),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('PLAYLIST', style: V.label(9, spacing: 2.5)),
                        const SizedBox(height: 4),
                        Text(liked ? 'Liked' : p!.name, style: V.blackletter(32)),
                        if (!liked && p!.description.isNotEmpty)
                          Text(p.description, style: V.serif(15, color: V.soft, italic: true)),
                        const SizedBox(height: 4),
                        Text('${songs.length} SONGS · ${formatLength(length)}', style: V.label(9, spacing: 2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  DiamondButton(size: 62, playing: false, onTap: () => player.playList(songs)),
                  const SizedBox(width: 10),
                  OutlineButton(icon: Icons.shuffle_rounded, text: 'SHUFFLE', onTap: () => player.playList(songs, shuffled: true)),
                  const Spacer(),
                  if (p != null)
                    OutlineButton(
                      icon: Icons.add_rounded,
                      text: 'ADD',
                      border: const Color(0xCCA3172D),
                      onTap: () => pushPage(context, AddSongsScreen(playlistId: p.id)),
                    ),
                ],
              ),
            ),
            if (songs.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Text(liked ? 'Heart a song on the player to keep it here.' : 'No songs yet. Tap ADD.',
                    textAlign: TextAlign.center, style: V.serif(18, color: V.muted, italic: true)),
              ),
          ],
        );

        Widget row(int i, {Key? key}) {
          final s = songs[i];
          return SongRow(
            key: key,
            song: s,
            markCurrent: true,
            leading: p != null
                ? ReorderableDragStartListener(
                    index: i,
                    child: const Icon(Icons.drag_handle_rounded, color: Color(0xFF5A5560), size: 20),
                  )
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatDuration(s.duration), style: V.serif(15, color: V.muted)),
                IconButton(
                  tooltip: liked ? 'Remove from Liked' : 'Remove from playlist',
                  onPressed: () => liked ? store.toggleLike(s.id) : store.removeFromPlaylist(p!, s.id),
                  icon: const Icon(Icons.close_rounded, size: 18, color: V.silver),
                ),
              ],
            ),
            onTap: () => player.playList(songs, index: i),
          );
        }

        return SafeArea(
          bottom: false,
          child: p == null
              ? ListView.builder(itemCount: songs.length + 1, itemBuilder: (_, i) => i == 0 ? header : row(i - 1))
              : ReorderableListView.builder(
                  header: header,
                  buildDefaultDragHandles: false,
                  itemCount: songs.length,
                  onReorder: (a, b) => store.reorderPlaylist(p, a, b),
                  itemBuilder: (context, i) => row(i, key: ValueKey('${songs[i].id}-$i')),
                ),
        );
      },
    );
  }
}

/// Pick songs to add to a playlist, with search and diamond ticks.
class AddSongsScreen extends StatefulWidget {
  final String playlistId;
  const AddSongsScreen({super.key, required this.playlistId});

  @override
  State<AddSongsScreen> createState() => _AddSongsScreenState();
}

class _AddSongsScreenState extends State<AddSongsScreen> {
  final Set<int> _picked = {};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    final p = store.playlistById(widget.playlistId);
    if (p == null) return const SafeArea(child: BackBar());
    final q = _query.trim().toLowerCase();
    final songs = Library.instance.songs
        .where((s) => !p.songIds.contains(s.id))
        .where((s) => q.isEmpty || s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q))
        .toList();
    final n = _picked.length;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BackBar(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ADD SONGS TO', style: V.label(10)),
                Text(p.name, style: V.blackletter(32)),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: V.serif(18, color: V.boneBright),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search your library',
                    hintStyle: V.serif(17, color: V.muted, italic: true),
                    prefixIcon: const Icon(Icons.search_rounded, color: V.silver, size: 20),
                    prefixIconConstraints: const BoxConstraints(minWidth: 34),
                    enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x668F8A92))),
                    focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: V.crimson)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: songs.length,
              itemExtent: 64,
              itemBuilder: (context, i) {
                final s = songs[i];
                final on = _picked.contains(s.id);
                return SongRow(
                  song: s,
                  trailing: DiamondCheck(on),
                  onTap: () => setState(() => on ? _picked.remove(s.id) : _picked.add(s.id)),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: GothicButton(
              text: n == 0 ? 'DONE' : 'ADD $n SONG${n == 1 ? '' : 'S'}',
              onTap: () {
                final lib = Library.instance;
                // Keep library order for the picked songs.
                final ids = lib.songs.where((s) => _picked.contains(s.id)).map((s) => s.id);
                store.addToPlaylist(p, ids);
                Navigator.of(context).maybePop();
              },
            ),
          ),
        ],
      ),
    );
  }
}
