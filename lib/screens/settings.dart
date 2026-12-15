import 'package:flutter/material.dart';

import '../services/store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Settings: wallpaper (or Random each time the app opens), darkness, home clock.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = Store.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final width = MediaQuery.of(context).size.width;
        final tileW = (width - 40 - 24) / 3;
        final tileH = tileW * 16 / 9;

        Widget tile({required String id, required String label, required Widget picture}) {
          final on = store.wallpaper == id;
          return Semantics(
            selected: on,
            button: true,
            label: '$label wallpaper',
            child: GestureDetector(
              onTap: () => store.setWallpaper(id),
              child: SizedBox(
                width: tileW,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: tileW,
                      height: tileH,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        border: Border.all(color: on ? const Color(0xCC8F8A92) : Colors.transparent),
                      ),
                      child: Container(
                        decoration: BoxDecoration(border: Border.all(color: on ? V.crimson : const Color(0x598F8A92), width: 1.5)),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            picture,
                            if (on) const Positioned(right: 4, top: 4, child: DiamondCheck(true)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: V.serif(15)),
                  ],
                ),
              ),
            ),
          );
        }

        final tiles = <Widget>[
          for (final id in Store.wallpapers)
            tile(
              id: id,
              label: Store.wallpaperNames[id]!,
              picture: Image.asset(store.wallpaperAsset(id), fit: BoxFit.cover, cacheWidth: 360),
            ),
          tile(
            id: 'random',
            label: 'Random',
            picture: Stack(
              fit: StackFit.expand,
              children: [
                Opacity(
                  opacity: 0.75,
                  child: GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 2,
                    childAspectRatio: 9 / 16,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [for (final id in Store.wallpapers) Image.asset(store.wallpaperAsset(id), fit: BoxFit.cover, cacheWidth: 180)],
                  ),
                ),
                Center(
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: const Color(0xD9050304),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xB38F8A92)),
                    ),
                    child: const Icon(Icons.shuffle_rounded, color: V.boneBright, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ];

        final caption = store.wallpaper == 'random'
            ? 'A different wallpaper every time you open Whisper. Today: ${Store.wallpaperNames[store.sessionWallpaper]}.'
            : 'Always ${Store.wallpaperNames[store.wallpaper]}.';

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              const BackBar(),
              const PageTitle('Settings'),
              const SectionLabel('WALLPAPER', padding: EdgeInsets.fromLTRB(20, 24, 20, 4)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('Behind your library, playlists, history and the player.',
                    style: V.serif(16, color: V.soft, italic: true)),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(spacing: 12, runSpacing: 16, children: tiles),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text(caption, style: V.serif(16, color: V.bone, italic: true)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                child: Row(
                  children: [
                    Expanded(child: Text('DARKNESS', style: V.label(11, color: V.bone, spacing: 2.5))),
                    Text('${(store.darkness * 100).round()}%', style: V.serif(15, color: V.muted)),
                  ],
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: V.crimson,
                  inactiveTrackColor: V.wine,
                  thumbColor: V.bone,
                  overlayColor: const Color(0x33A3172D),
                  trackHeight: 2,
                ),
                child: Slider(value: store.darkness.clamp(0.2, 0.9), min: 0.2, max: 0.9, onChanged: store.setDarkness),
              ),
              const Divider(color: Color(0x338F8A92), indent: 20, endIndent: 20, height: 30),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                activeColor: V.boneBright,
                activeTrackColor: V.maroon,
                inactiveTrackColor: V.obsidian,
                value: store.followClock,
                onChanged: store.setFollowClock,
                title: Text('HOME FOLLOWS THE CLOCK', style: V.label(11, color: V.bone, spacing: 2.5)),
                subtitle: Text('Morning, sunset and night light change with the real time. Off keeps the night church.',
                    style: V.serif(15, color: V.muted, italic: true)),
              ),
            ],
          ),
        );
      },
    );
  }
}
