import 'package:flutter/material.dart';

import '../models/song.dart';
import '../services/library.dart';
import '../services/player.dart';
import '../services/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/select.dart';
import 'shell.dart';

/// History: most played (all time / this month / this week) and recently played by day.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int _period = 0;

  DateTime? _since() {
    final now = DateTime.now();
    switch (_period) {
      case 1:
        return DateTime(now.year, now.month);
      case 2:
        final today = DateTime(now.year, now.month, now.day);
        return today.subtract(Duration(days: now.weekday - 1)); // since Monday
      default:
        return null;
    }
  }

  String _dayLabel(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return t.hour < 5 || t.hour >= 21 ? 'TONIGHT' : 'TODAY';
    if (diff == 1) return 'YESTERDAY';
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return '${days[t.weekday - 1]} ${t.day} ${months[t.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final lib = Library.instance;
    final store = Store.instance;
    final player = Player.instance;
    return Select(
      on: Listenable.merge([lib, store]),
      pick: () => (lib.version, store.playsVersion),
      builder: (context, _) {
        final top = store
            .mostPlayed(since: _since(), limit: 20)
            .map((e) => (lib.byId(e.$1), e.$2))
            .where((e) => e.$1 != null)
            .map((e) => (e.$1!, e.$2))
            .toList();
        final recent = store
            .recentPlays(limit: 80)
            .map((e) => (lib.byId(e.$1), e.$2))
            .where((e) => e.$1 != null)
            .map((e) => (e.$1!, e.$2))
            .toList();
        final topSongs = top.map((e) => e.$1).toList();
        // Each row is a small recipe, made only when it scrolls into view.
        final rows = <Widget Function()>[
          () => const PageTitle('History'),
          () => const SectionLabel('MOST PLAYED'),
          () => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Segmented(
                  labels: const ['ALL TIME', 'THIS MONTH', 'THIS WEEK'],
                  index: _period,
                  onChanged: (i) => setState(() => _period = i),
                ),
              ),
          () => const SizedBox(height: 16),
        ];
        if (top.isEmpty) {
          rows.add(() => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Text('Nothing yet. A song counts after 30 seconds of listening.',
                    style: V.serif(17, color: V.muted, italic: true)),
              ));
        } else {
          final first = top.first;
          rows.add(() => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GestureDetector(
                  onTap: () => player.playList(topSongs),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xBF1A080C),
                      border: Border.all(color: const Color(0x99A3172D)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 112,
                          height: 112,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(child: ArtImage(albumId: first.$1.albumId, large: true)),
                              Positioned(
                                left: -8,
                                top: -12,
                                child: Text('I',
                                    style: V
                                        .blackletter(40, color: V.crimsonLight)
                                        .copyWith(shadows: const [Shadow(color: Colors.black, blurRadius: 8)])),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  [
                                    'MOST PLAYED OF ALL TIME',
                                    'MOST PLAYED THIS MONTH',
                                    'MOST PLAYED THIS WEEK'
                                  ][_period],
                                  style: V.label(9, spacing: 2)),
                              const SizedBox(height: 4),
                              Text(first.$1.title,
                                  maxLines: 2, overflow: TextOverflow.ellipsis, style: V.blackletter(26)),
                              Text(first.$1.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: V.serif(16, color: V.soft, italic: true)),
                              Text('${first.$2} plays', style: V.serif(16, color: V.crimsonLight)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ));
          final maxPlays = first.$2;
          for (var i = 1; i < top.length; i++) {
            final (s, n) = top[i];
            rows.add(() => InkWell(
                  onTap: () => player.playList(topSongs, index: i),
                  child: Container(
                    height: 64,
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x1F8F8A92)))),
                    child: Row(
                      children: [
                        SizedBox(width: 38, child: Text(roman(i + 1), style: V.label(11, color: V.silver, spacing: 1))),
                        SizedBox(width: 44, height: 44, child: ArtImage(albumId: s.albumId, size: 44)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(s.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: V.serif(17, color: V.boneBright)),
                                  ),
                                  Text('$n plays', style: V.serif(14, color: V.muted)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Container(
                                height: 2,
                                color: V.wine,
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: (n / maxPlays).clamp(0.02, 1.0),
                                  child: Container(color: V.crimson),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ));
          }
        }

        rows.add(() => const SectionLabel('RECENTLY PLAYED', padding: EdgeInsets.fromLTRB(20, 30, 20, 0)));
        if (recent.isEmpty) {
          rows.add(() => Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text('Songs you play will appear here.', style: V.serif(17, color: V.muted, italic: true)),
              ));
        }
        String? lastDay;
        final recentSongs = recent.map((e) => e.$1).toList();
        for (var i = 0; i < recent.length; i++) {
          final (s, t) = recent[i];
          final day = _dayLabel(t);
          if (day != lastDay) {
            lastDay = day;
            rows.add(() => Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(day, style: V.label(9, color: V.silver, spacing: 2.5)),
                ));
          }
          rows.add(() => SongRow(
                song: s,
                trailing: Text('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
                    style: V.serif(15, color: V.muted)),
                onTap: () => player.playList(recentSongs, index: i),
                onLongPress: () => showAddToPlaylist(context, [s.id]),
              ));
        }
        rows.add(() => const SizedBox(height: 24));
        return SafeArea(
            bottom: false,
            child:
                ListView.builder(padding: EdgeInsets.zero, itemCount: rows.length, itemBuilder: (_, i) => rows[i]()));
      },
    );
  }
}
