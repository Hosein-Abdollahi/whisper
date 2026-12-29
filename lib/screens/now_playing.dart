import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'shell.dart';

/// The now-playing screen: crosses background, framed cover, diamond play button.
class NowPlayingScreen extends StatelessWidget {
  const NowPlayingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return Scaffold(
      backgroundColor: V.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(Store.instance.wallpaperAsset(Store.instance.currentWallpaper), fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.45),
                radius: 0.9,
                colors: [Color(0x736E0F1F), Color(0x00050304)],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x26050304), Color(0x1A050304), Color(0xCC050304), Color(0xF2050304)],
                stops: [0, 0.4, 0.64, 1],
              ),
            ),
          ),
          SafeArea(
            child: Select(
              on: p,
              pick: () => p.current,
              builder: (context, s) {
                if (s == null) {
                  return Center(child: Text('Nothing playing', style: V.serif(20, color: V.muted, italic: true)));
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Column(
                    children: [
                      _Header(song: s),
                      const Spacer(flex: 2),
                      // The cover's wide shadows are drawn once, not with every step of the bar.
                      RepaintBoundary(child: _Cover(song: s)),
                      const SizedBox(height: 14),
                      const CrossDivider(),
                      const Spacer(flex: 2),
                      _TitleRow(song: s),
                      const SizedBox(height: 18),
                      RepaintBoundary(child: _Progress(song: s)),
                      const Spacer(flex: 1),
                      const _Controls(),
                      const Spacer(flex: 1),
                      Select(on: p, pick: () => p.upNext, builder: (_, next) => _UpNext(song: next)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final Song song;
  const _Header({required this.song});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: V.soft, size: 30),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('NOW PLAYING', style: V.label(10)),
                const SizedBox(height: 2),
                Text(song.album.isEmpty ? 'Your library' : song.album,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(17)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Add to playlist',
            onPressed: () => showAddToPlaylist(context, [song.id]),
            icon: const Icon(Icons.playlist_add_rounded, color: V.soft, size: 26),
          ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  final Song song;
  const _Cover({required this.song});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final w = math.min(math.min(screen.width - 60, 340.0), screen.height * 0.38);
    return Container(
      width: w,
      height: w,
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0x8C8F8A92)),
        boxShadow: const [
          BoxShadow(color: Color(0xA6000000), blurRadius: 60, offset: Offset(0, 28)),
          BoxShadow(color: Color(0x596E0F1F), blurRadius: 90),
        ],
      ),
      child: ArtImage(albumId: song.albumId, large: true, size: w - 14),
    );
  }
}

class _TitleRow extends StatelessWidget {
  final Song song;
  const _TitleRow({required this.song});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.blackletter(40)),
              const SizedBox(height: 4),
              Text(song.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: V.serif(19, color: const Color(0xFFC9A7AD), italic: true)),
            ],
          ),
        ),
        Select(
          on: store,
          pick: () => store.isLiked(song.id),
          builder: (context, liked) => IconButton(
            tooltip: liked ? 'Remove from liked songs' : 'Add to liked songs',
            onPressed: () => store.toggleLike(song.id),
            icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: liked ? V.crimsonLight : V.silver, size: 26),
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatefulWidget {
  final Song song;
  const _Progress({required this.song});

  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  double? _dragging;
  final _audio = Player.instance.audio;
  late final Stream<Duration> _positions = _audio.positionStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: _positions,
      initialData: _audio.position,
      builder: (context, snap) {
        final dur = _audio.duration ?? widget.song.duration;
        final total = math.max(dur.inMilliseconds, 1).toDouble();
        final pos = (snap.data ?? Duration.zero).inMilliseconds.toDouble().clamp(0.0, total);
        final value = _dragging ?? pos;
        return Column(
          children: [
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                activeTrackColor: V.crimson,
                inactiveTrackColor: V.wine,
                thumbShape: const _DiamondThumb(),
                overlayShape: SliderComponentShape.noOverlay,
                trackShape: const RectangularSliderTrackShape(),
              ),
              child: Slider(
                min: 0,
                max: total,
                value: value.clamp(0.0, total),
                onChanged: (v) => setState(() => _dragging = v),
                onChangeEnd: (v) {
                  _audio.seek(Duration(milliseconds: v.round()));
                  setState(() => _dragging = null);
                },
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatDuration(Duration(milliseconds: value.round())), style: V.serif(16, color: V.muted)),
                Text(formatDuration(dur), style: V.serif(16, color: V.muted)),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Slider thumb: a small bone-coloured diamond with a soft red glow.
class _DiamondThumb extends SliderComponentShape {
  const _DiamondThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(14, 14);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final canvas = context.canvas;
    const r = 7.0;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0x99C3283C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(path, Paint()..color = V.bone);
  }
}

class _Controls extends StatelessWidget {
  const _Controls();

  @override
  Widget build(BuildContext context) {
    final p = Player.instance;
    return Select(on: p, pick: () => (p.shuffle, p.loop), builder: (context, _) => _row(p, p.loop));
  }

  Widget _row(Player p, LoopMode loop) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: p.shuffle ? 'Shuffle on' : 'Shuffle off',
          onPressed: p.toggleShuffle,
          icon: Icon(Icons.shuffle_rounded, size: 22, color: p.shuffle ? V.crimsonLight : V.silver),
        ),
        IconButton(
          tooltip: 'Previous',
          iconSize: 38,
          onPressed: p.previous,
          icon: const Icon(Icons.skip_previous_rounded, color: V.bone),
        ),
        Select(
          on: p,
          pick: () => p.playing,
          builder: (context, playing) => DiamondButton(playing: playing, onTap: p.togglePlay),
        ),
        IconButton(
          tooltip: 'Next',
          iconSize: 38,
          onPressed: p.next,
          icon: const Icon(Icons.skip_next_rounded, color: V.bone),
        ),
        IconButton(
          tooltip: loop == LoopMode.off ? 'Repeat off' : (loop == LoopMode.all ? 'Repeat all' : 'Repeat one'),
          onPressed: p.cycleLoop,
          icon: Icon(loop == LoopMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
              size: 22, color: loop == LoopMode.off ? V.silver : V.crimsonLight),
        ),
      ],
    );
  }
}

class _UpNext extends StatelessWidget {
  final Song? song;
  const _UpNext({required this.song});

  @override
  Widget build(BuildContext context) {
    final s = song;
    if (s == null) return const SizedBox(height: 58);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xB31A080C),
        border: Border.all(color: const Color(0x388F8A92)),
      ),
      child: Row(
        children: [
          SizedBox(width: 38, height: 38, child: ArtImage(albumId: s.albumId, size: 38)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('UP NEXT', style: V.label(9, spacing: 2)),
                const SizedBox(height: 3),
                Text(s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(17)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
