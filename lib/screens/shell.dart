import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'history.dart';
import 'home.dart';
import 'library.dart';
import 'now_playing.dart';
import 'playlists.dart';

/// The main app: Home, Library, Playlists and History tabs, with the mini player above the tab bar.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;

  // A tab is built the first time you open it, then kept.
  final Set<int> _opened = {0};
  late final List<Widget> _tabs = [
    HomeScreen(onOpenLibrary: () => _open(1)),
    const Wallpaper(child: LibraryScreen()),
    const Wallpaper(child: PlaylistsScreen()),
    const Wallpaper(child: HistoryScreen()),
  ];

  void _open(int i) => setState(() {
        _tab = i;
        _opened.add(i);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Library.instance.load();
      await Permission.notification.request();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Library.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    return Scaffold(
      backgroundColor: V.black,
      body: IndexedStack(
        index: _tab,
        children: [
          // Hidden tabs (and everything under Now Playing) stand still: no motion, no redrawing.
          for (var i = 0; i < _tabs.length; i++)
            TickerMode(
              enabled: i == _tab && visible,
              child: _opened.contains(i) ? _tabs[i] : const SizedBox.shrink(),
            ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MiniPlayer(),
          _NavBar(index: _tab, onTap: _open),
        ],
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _NavBar({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.church_outlined, 'HOME'),
      (Icons.library_music_outlined, 'LIBRARY'),
      (Icons.queue_music_rounded, 'PLAYLISTS'),
      (Icons.hourglass_empty_rounded, 'HISTORY'),
    ];
    return Container(
      color: const Color(0xF7080406),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(items[i].$1, size: 22, color: i == index ? V.boneBright : V.silver),
                        const SizedBox(height: 4),
                        Text(items[i].$2,
                            style: V.label(9, color: i == index ? V.boneBright : V.silver, spacing: 1.5)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a full screen (album, artist, playlist...) over the tabs, with the wallpaper and mini player.
void pushPage(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => Scaffold(
      backgroundColor: V.black,
      body: Wallpaper(child: page),
      bottomNavigationBar: const MiniPlayer(),
    ),
  ));
}

void openNowPlaying(BuildContext context) {
  Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => const NowPlayingScreen(),
    transitionsBuilder: (_, a, __, child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero)
          .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ));
}

/// Small player bar shown above the tabs while something is loaded.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return Select(
      on: p,
      pick: () => p.current,
      builder: (context, s) {
        if (s == null) return const SizedBox.shrink();
        return GestureDetector(
          onTap: () => openNowPlaying(context),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xF7080406),
              border: Border(top: BorderSide(color: Color(0x338F8A92))),
            ),
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RepaintBoundary(child: _MiniProgress(song: s)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                    child: Row(
                      children: [
                        SizedBox(width: 40, height: 40, child: ArtImage(albumId: s.albumId, size: 40)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.title,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(17, color: V.boneBright)),
                              Text(s.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: V.serif(14, color: V.muted, italic: true)),
                            ],
                          ),
                        ),
                        Select(
                          on: p,
                          pick: () => p.playing,
                          builder: (context, playing) => IconButton(
                            tooltip: playing ? 'Pause' : 'Play',
                            onPressed: p.togglePlay,
                            icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: V.bone, size: 28),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Next',
                          onPressed: p.next,
                          icon: const Icon(Icons.skip_next_rounded, color: V.soft, size: 26),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The thin red line along the top of the mini player.
class _MiniProgress extends StatefulWidget {
  final Song song;
  const _MiniProgress({required this.song});

  @override
  State<_MiniProgress> createState() => _MiniProgressState();
}

class _MiniProgressState extends State<_MiniProgress> {
  final _audio = Player.instance.audio;
  late final Stream<Duration> _positions = _audio.positionStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: _positions,
      initialData: _audio.position,
      builder: (context, snap) {
        final dur = _audio.duration ?? widget.song.duration;
        final pos = snap.data ?? Duration.zero;
        final f = dur.inMilliseconds == 0 ? 0.0 : pos.inMilliseconds / dur.inMilliseconds;
        return Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: f.clamp(0.0, 1.0),
            child: Container(height: 2, color: V.crimson),
          ),
        );
      },
    );
  }
}

/// Bottom sheet: add [songIds] to a playlist (or make a new one).
Future<void> showAddToPlaylist(BuildContext context, List<int> songIds) {
  final store = Store.instance;
  final messenger = ScaffoldMessenger.maybeOf(context);
  return showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF0F0709),
    shape: const Border(top: BorderSide(color: V.crimson)),
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
              child: Text('Add to playlist', style: V.blackletter(30)),
            ),
            ListTile(
              leading: const Icon(Icons.add_rounded, color: V.crimsonLight),
              title: Text('New playlist', style: V.serif(18, color: V.boneBright)),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final p = await showNewPlaylistSheet(context);
                if (p != null) store.addToPlaylist(p, songIds);
              },
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in store.playlists)
                    ListTile(
                      leading: SizedBox(width: 44, height: 44, child: PlaylistCover(playlist: p, size: 44)),
                      title: Text(p.name, style: V.serif(18, color: V.boneBright)),
                      subtitle: Text('${p.songIds.length} songs', style: V.serif(14, color: V.muted, italic: true)),
                      onTap: () {
                        store.addToPlaylist(p, songIds);
                        Navigator.of(sheetContext).pop();
                        messenger?.showSnackBar(SnackBar(
                          backgroundColor: V.obsidian,
                          content: Text('Added to ${p.name}', style: V.serif(16)),
                        ));
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
