import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import 'ambient_clock.dart';
import 'select.dart';

/// Album art from the phone, with a fallback when a song has none.
class ArtImage extends StatelessWidget {
  final int albumId;
  final double? size;
  final bool large;

  const ArtImage({super.key, required this.albumId, this.size, this.large = false});

  @override
  Widget build(BuildContext context) {
    final lib = Library.instance;
    Widget fromBytes(Uint8List? b) {
      if (b == null) return _fallback();
      // Decode the picture at the size it is drawn, not at full size: a 48 px row
      // no longer holds a 512 px picture in memory.
      Widget picture(double shown) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        // Round up to a step of 64 px so nearby sizes share one decoded copy.
        final px = (((shown * dpr) / 64).ceil() * 64).clamp(64, 1024);
        return Image(
          image: ResizeImage(MemoryImage(b), width: px),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          width: size,
          height: size,
        );
      }

      if (size != null) return picture(size!);
      return LayoutBuilder(builder: (_, box) => picture(box.hasBoundedWidth ? box.maxWidth : 512.0));
    }

    if (lib.hasArt(albumId)) return fromBytes(lib.cachedArt(albumId));
    return FutureBuilder<Uint8List?>(
      future: lib.art(albumId),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(width: size, height: size, color: V.obsidian);
        }
        return fromBytes(snap.data);
      },
    );
  }

  Widget _fallback() {
    if (large) {
      return Image.asset('assets/images/cover_default.jpg', fit: BoxFit.cover, width: size, height: size);
    }
    return Container(
      width: size,
      height: size,
      color: V.obsidian,
      alignment: Alignment.center,
      child: FractionallySizedBox(
        widthFactor: 0.32,
        heightFactor: 0.42,
        child: CustomPaint(painter: CrossPainter(V.silver)),
      ),
    );
  }
}

/// A plain latin cross.
class CrossPainter extends CustomPainter {
  final Color color;
  CrossPainter(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = color;
    final bar = s.width * 0.22;
    canvas.drawRect(Rect.fromLTWH((s.width - bar) / 2, 0, bar, s.height), p);
    canvas.drawRect(Rect.fromLTWH(0, s.height * 0.27, s.width, bar), p);
  }

  @override
  bool shouldRepaint(CrossPainter old) => old.color != color;
}

/// The diamond play/pause button: obsidian diamond, crimson edge, silver outer line.
class DiamondButton extends StatelessWidget {
  final double size;
  final bool playing;
  final VoidCallback onTap;
  final Color accent;

  const DiamondButton({
    super.key,
    required this.playing,
    required this.onTap,
    this.size = 104,
    this.accent = V.crimson,
  });

  @override
  Widget build(BuildContext context) {
    final d = size * 0.63;
    return Semantics(
      button: true,
      label: playing ? 'Pause' : 'Play',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: math.pi / 4,
                child: Container(
                  width: d,
                  height: d,
                  decoration: BoxDecoration(
                    color: V.obsidian,
                    border: Border.all(color: accent, width: 1.5),
                    boxShadow: [
                      BoxShadow(color: accent.withOpacity(0.35), blurRadius: 30),
                      const BoxShadow(color: Color(0xCC8F8A92), spreadRadius: 5),
                      const BoxShadow(color: V.black, spreadRadius: 4),
                    ],
                  ),
                ),
              ),
              Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: V.bone,
                size: size * 0.32,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-width button with a crimson edge and a thin silver outer line.
class GothicButton extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;

  const GothicButton({super.key, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0x998F8A92)),
        ),
        padding: const EdgeInsets.all(3),
        child: Material(
          color: V.obsidian,
          child: InkWell(
            onTap: onTap,
            child: Container(
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: V.crimson)),
              child: Text(text, style: V.label(12, color: V.boneBright)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small outlined tag, e.g. SLOW · HEAVY.
class Tag extends StatelessWidget {
  final String text;
  final Color border;
  const Tag(this.text, {super.key, this.border = const Color(0xCCA3172D)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(border: Border.all(color: border)),
      child: Text(text, style: V.label(9, color: V.bone, spacing: 1.5)),
    );
  }
}

/// Thin line, small silver cross, thin line.
class CrossDivider extends StatelessWidget {
  final double width;
  const CrossDivider({super.key, this.width = 200});

  @override
  Widget build(BuildContext context) {
    Widget line(bool left) => Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: left
                    ? [const Color(0x008F8A92), const Color(0x998F8A92)]
                    : [const Color(0x998F8A92), const Color(0x008F8A92)],
              ),
            ),
          ),
        );
    return SizedBox(
      width: width,
      child: Row(
        children: [
          line(true),
          const SizedBox(width: 10),
          SizedBox(width: 10, height: 14, child: CustomPaint(painter: CrossPainter(V.silver))),
          const SizedBox(width: 10),
          line(false),
        ],
      ),
    );
  }
}

/// A photo of a light that mostly holds steady, then stutters and nearly dies, like a
/// failing lamp. Drawn straight with a changing opacity (no extra layer every frame).
class FlickerImage extends StatelessWidget {
  final String asset;
  final double strength;
  const FlickerImage({super.key, required this.asset, this.strength = 1});

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        fit: BoxFit.cover,
        opacity: _FlickerOpacity(AmbientClock.of(context), strength),
        gaplessPlayback: true,
      );
}

class _FlickerOpacity extends Animation<double> {
  static const _keys = <List<double>>[
    [0, .8], [.03, .3], [.05, .85], [.08, .2], [.10, .78], [.31, .7], [.34, .82], [.50, .66],
    [.52, .05], [.55, .6], [.56, .1], [.59, .75], [.78, .62], [.81, .8], [.93, .72], [.95, .25],
    [.97, .8], [1, .8],
  ];

  static double flicker(double t) {
    for (var i = 0; i < _keys.length - 1; i++) {
      final a = _keys[i], b = _keys[i + 1];
      if (t >= a[0] && t <= b[0]) {
        final f = (t - a[0]) / (b[0] - a[0]);
        return a[1] + (b[1] - a[1]) * f;
      }
    }
    return .8;
  }

  final AmbientClock? clock;
  final double strength;
  _FlickerOpacity(this.clock, this.strength);

  @override
  double get value => (flicker(AmbientClock.instance.loop(6.7)) * strength).clamp(0.0, 1.0);

  @override
  void addListener(VoidCallback listener) => clock?.addListener(listener);
  @override
  void removeListener(VoidCallback listener) => clock?.removeListener(listener);
  @override
  void addStatusListener(AnimationStatusListener listener) {}
  @override
  void removeStatusListener(AnimationStatusListener listener) {}
  @override
  AnimationStatus get status => AnimationStatus.forward;
}

/// The chosen wallpaper behind a screen, darkened by the Darkness setting.
class Wallpaper extends StatelessWidget {
  final Widget child;
  const Wallpaper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return Select(
      on: store,
      pick: () => (store.currentWallpaper, store.darkness),
      builder: (context, _) {
        final d = store.darkness.clamp(0.0, 0.95);
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(store.wallpaperAsset(store.currentWallpaper), fit: BoxFit.cover),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    V.black.withOpacity((d * 0.55).clamp(0.0, 1.0)),
                    V.black.withOpacity((d * 0.95).clamp(0.0, 1.0)),
                    V.black.withOpacity((d * 1.25).clamp(0.0, 1.0)),
                  ],
                  stops: const [0, 0.38, 1],
                ),
              ),
            ),
            child,
          ],
        );
      },
    );
  }
}

/// Blackletter page title with an optional right-side widget.
class PageTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const PageTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text(title, style: V.blackletter(40))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Small spaced capitals used as section headings.
class SectionLabel extends StatelessWidget {
  final String text;
  final EdgeInsets padding;
  const SectionLabel(this.text, {super.key, this.padding = const EdgeInsets.fromLTRB(20, 22, 20, 10)});

  @override
  Widget build(BuildContext context) =>
      Padding(padding: padding, child: Text(text, style: V.label(12, color: V.bone, spacing: 2.5)));
}

/// Rebuilds only this small piece when [song] starts or stops being the current one.
class IfCurrent extends StatelessWidget {
  final Song song;
  final Widget Function(BuildContext context, bool current) builder;
  const IfCurrent({super.key, required this.song, required this.builder});

  @override
  Widget build(BuildContext context) {
    final player = Player.instance;
    return Select<bool>(on: player, pick: () => player.current?.id == song.id, builder: builder);
  }
}

/// One song in a list: art, title, subtitle and an optional trailing widget.
class SongRow extends StatelessWidget {
  final Song song;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  /// Shows the title in red while this song is the one playing.
  final bool markCurrent;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const SongRow({
    super.key,
    required this.song,
    this.subtitle,
    this.leading,
    this.trailing,
    this.markCurrent = false,
    this.onTap,
    this.onLongPress,
  });

  Widget _title(BuildContext context, bool current) => Text(song.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: V.serif(18, color: current ? V.crimsonLight : V.boneBright));

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            SizedBox(width: 48, height: 48, child: ArtImage(albumId: song.albumId, size: 48)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (markCurrent) IfCurrent(song: song, builder: _title) else _title(context, false),
                  Text(subtitle ?? song.artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(15, color: V.muted, italic: true)),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// A small diamond tick box (crimson when on).
class DiamondCheck extends StatelessWidget {
  final bool on;
  const DiamondCheck(this.on, {super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 28,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: on ? V.crimson : Colors.transparent,
                border: Border.all(color: on ? V.crimsonLight : const Color(0x998F8A92), width: 1.5),
              ),
            ),
          ),
          if (on) const Icon(Icons.check_rounded, size: 12, color: V.boneBright),
        ],
      ),
    );
  }
}

/// Text tabs with a crimson underline on the selected one.
class UnderlineTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const UnderlineTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 22),
            child: InkWell(
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: i == index ? V.crimson : Colors.transparent, width: 2)),
                ),
                child: Text(labels[i], style: V.label(11, color: i == index ? V.boneBright : V.silver, spacing: 2.5)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Boxed segmented switch (used for All time / This month / This week).
class Segmented extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const Segmented({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(border: Border.all(color: const Color(0x668F8A92))),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                child: Container(
                  height: 38,
                  alignment: Alignment.center,
                  color: i == index ? V.deepCrimson : Colors.transparent,
                  child: Text(labels[i], style: V.label(10, color: i == index ? V.boneBright : V.muted, spacing: 2)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Outlined small button (SHUFFLE, PLAYLIST, ADD...).
class OutlineButton extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final Color border;
  const OutlineButton({super.key, required this.icon, required this.text, required this.onTap, this.border = const Color(0x738F8A92)});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xB31A080C),
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(border: Border.all(color: border)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: V.bone),
              const SizedBox(width: 8),
              Text(text, style: V.label(10, color: V.bone, spacing: 2)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Back arrow row used at the top of pushed screens.
class BackBar extends StatelessWidget {
  final List<Widget> actions;
  const BackBar({super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.chevron_left_rounded, color: V.soft, size: 30),
          ),
          const Spacer(),
          ...actions,
        ],
      ),
    );
  }
}
