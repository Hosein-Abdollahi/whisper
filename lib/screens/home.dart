import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/song.dart';
import '../services/hours.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/atmosphere.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'settings.dart';
import 'shell.dart';

/// Home: the church window, lit by the real time of day.
class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenLibrary;
  const HomeScreen({super.key, required this.onOpenLibrary});

  @override
  Widget build(BuildContext context) {
    final lib = Library.instance;
    final store = Store.instance;
    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Hero(),
          const SizedBox(height: 22),
          Select(
            on: Listenable.merge([lib, store]),
            pick: () => (lib.version, store.playsVersion),
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _shelves(lib, store),
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  List<Widget> _shelves(Library lib, Store store) {
    final recent = store.recentSongIds(limit: 12).map(lib.byId).whereType<Song>().toList();
    final newest = lib.newest.take(12).toList(); // sorted once per library load
    return [
      if (lib.loading && !lib.loaded)
        const Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(color: V.crimson, strokeWidth: 1.5)),
        )
      else if (lib.permissionDenied)
        _Message(
          title: 'The doors are shut',
          body: 'Whisper needs permission to read the music on your phone.',
          button: 'ALLOW ACCESS',
          onTap: () async {
            if (await lib.isPermanentlyDenied) {
              await openAppSettings();
            } else {
              await lib.load();
            }
          },
        )
      else if (lib.loaded && lib.songs.isEmpty)
        _Message(
          title: 'An empty church',
          body: lib.error != null
              ? 'Could not read your music: ${lib.error}'
              : 'No songs found. Copy music files to your phone (for example the Music folder), then reopen Whisper.',
          button: 'LOOK AGAIN',
          onTap: lib.load,
        )
      else ...[
        if (recent.isNotEmpty) ...[
          _SectionTitle('RECENTLY PLAYED'),
          _SongShelf(songs: recent),
          const SizedBox(height: 22),
        ],
        _SectionTitle('NEWLY ADDED', action: 'See all', onAction: onOpenLibrary),
        _SongShelf(songs: newest),
      ],
    ];
  }
}

/// The window, the hour's name and its mix. Looks at the clock every half minute.
class _Hero extends StatefulWidget {
  const _Hero();

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  late final Timer _clock;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_visible) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    _visible = TickerMode.valuesOf(context).enabled;
    return Select(on: store, pick: () => store.followClock, builder: _build);
  }

  Widget _build(BuildContext context, bool followClock) {
    final now = DateTime.now();
    final lib = Library.instance;
    final weights =
        followClock ? hourWeights(now) : {Hour.morning: 0.0, Hour.day: 0.0, Hour.sunset: 0.0, Hour.night: 1.0};
    final info = hours[strongestHour(weights)]!;
    final heroH = MediaQuery.sizeOf(context).width * 880 / 780;
    final clock = '${now.hour}:${now.minute.toString().padLeft(2, '0')}';

    return SizedBox(
      height: heroH + 40,
      child: Stack(
        children: [
          // The light has its own layer, so its slow motion never redraws the text or the lists.
          Positioned.fill(
            child: RepaintBoundary(
              child: Stack(
                children: [
                  // The four lights of the day, cross-faded by the clock.
                  for (final h in Hour.values)
                    if (weights[h]! > 0.001)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: heroH,
                        child: AnimatedOpacity(
                          opacity: weights[h]!,
                          duration: const Duration(seconds: 2),
                          child: Image.asset(hours[h]!.image, fit: BoxFit.cover),
                        ),
                      ),
                  if (weights[Hour.night]! > 0.001)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: heroH,
                      child: FlickerImage(
                        asset: 'assets/images/home_night_lit.jpg',
                        strength: weights[Hour.night]!,
                      ),
                    ),
                  if (weights[Hour.morning]! > 0.02)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: heroH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          PassingCloud(opacity: weights[Hour.morning]!),
                          DustMotes(color: const Color(0xFFFFEECD), opacity: weights[Hour.morning]!),
                        ],
                      ),
                    ),
                  if (weights[Hour.sunset]! > 0.02)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: heroH,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          EmberGlow(opacity: weights[Hour.sunset]!),
                          SwayingBranch(opacity: weights[Hour.sunset]!),
                          DustMotes(
                              color: const Color(0xFFFF786E), count: 10, slowness: 1.4, opacity: weights[Hour.sunset]!),
                        ],
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: heroH,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x99050304), Color(0x00050304), Color(0x00050304), V.black],
                          stops: [0, 0.2, 0.52, 1],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$clock · ${info.partOfDay}',
                            style: V
                                .label(10, color: V.bone)
                                .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 8)])),
                        const SizedBox(height: 4),
                        Text(info.name,
                            style: V
                                .blackletter(38)
                                .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 12)])),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Settings',
                    onPressed: () => pushPage(context, const SettingsScreen()),
                    icon: const Icon(Icons.tune_rounded,
                        color: V.bone, shadows: [Shadow(color: Colors.black, blurRadius: 8)]),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 0,
            child: Select(
              on: lib,
              pick: () => lib.songs.isNotEmpty,
              builder: (context, any) => _HourCard(
                info: info,
                enabled: any,
                onPlay: () => Player.instance.playList(lib.songs, shuffled: true),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HourCard extends StatelessWidget {
  final HourInfo info;
  final bool enabled;
  final VoidCallback onPlay;
  const _HourCard({required this.info, required this.enabled, required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: const Color(0xC70C0608),
        border: Border.all(color: const Color(0x408F8A92)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FOR THIS HOUR', style: V.label(9, spacing: 2.5)),
                const SizedBox(height: 4),
                Text(info.mix, style: V.blackletter(28)),
                const SizedBox(height: 4),
                Text(info.description, style: V.serif(16, color: V.soft, italic: true)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, children: [for (final t in info.tags) Tag(t, border: info.tagColor)]),
              ],
            ),
          ),
          Opacity(
            opacity: enabled ? 1 : 0.4,
            child: DiamondButton(size: 68, playing: false, onTap: enabled ? onPlay : () {}),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const _SectionTitle(this.text, {this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
      child: Row(
        children: [
          Expanded(child: Text(text, style: V.label(12, color: V.bone, spacing: 2.5))),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!, style: V.serif(15, color: V.soft)),
            ),
        ],
      ),
    );
  }
}

class _SongShelf extends StatelessWidget {
  final List<Song> songs;
  const _SongShelf({required this.songs});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: songs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final s = songs[i];
          return GestureDetector(
            onTap: () {
              Player.instance.playList(songs, index: i);
              openNowPlaying(context);
            },
            child: SizedBox(
              width: 112,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(border: Border.all(color: const Color(0x4D8F8A92))),
                    child: ArtImage(albumId: s.albumId, size: 112),
                  ),
                  const SizedBox(height: 6),
                  Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(15)),
                  Text(s.artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(13, color: V.muted, italic: true)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String title, body, button;
  final VoidCallback onTap;
  const _Message({required this.title, required this.body, required this.button, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 10, 28, 0),
      child: Column(
        children: [
          Text(title, style: V.blackletter(30), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body, style: V.serif(17, color: V.soft, italic: true), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          GothicButton(text: button, onTap: onTap),
        ],
      ),
    );
  }
}
