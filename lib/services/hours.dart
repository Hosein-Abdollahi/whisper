import 'package:flutter/material.dart';

/// The four "hours" of the church, named after the old prayer hours.
enum Hour { morning, day, sunset, night }

class HourInfo {
  final String name;
  final String partOfDay;
  final String mix;
  final String description;
  final List<String> tags;
  final Color tagColor;
  final String image;

  const HourInfo({
    required this.name,
    required this.partOfDay,
    required this.mix,
    required this.description,
    required this.tags,
    required this.tagColor,
    required this.image,
  });
}

const Map<Hour, HourInfo> hours = {
  Hour.morning: HourInfo(
    name: 'Lauds',
    partOfDay: 'MORNING',
    mix: 'First Bells',
    description: 'Slow-waking songs, light and clear',
    tags: ['LIGHT', 'CLEAR'],
    tagColor: Color(0x80E9C88C),
    image: 'assets/images/home_morning.jpg',
  ),
  Hour.day: HourInfo(
    name: 'Sext',
    partOfDay: 'MIDDAY',
    mix: 'High Nave',
    description: 'Steady songs for the bright hours',
    tags: ['STEADY'],
    tagColor: Color(0x80C8C8DC),
    image: 'assets/images/home_day.jpg',
  ),
  Hour.sunset: HourInfo(
    name: 'Vespers',
    partOfDay: 'SUNSET',
    mix: 'Red Vespers',
    description: 'Slow, uneasy songs as the light bleeds out',
    tags: ['UNEASY', 'SLOWER'],
    tagColor: Color(0xB3C81E28),
    image: 'assets/images/home_sunset.jpg',
  ),
  Hour.night: HourInfo(
    name: 'Compline',
    partOfDay: 'AFTER MIDNIGHT',
    mix: 'Requiem Hours',
    description: 'Slow, heavy and low, for the small hours',
    tags: ['SLOW', 'HEAVY'],
    tagColor: Color(0x808F8A92),
    image: 'assets/images/home_night.jpg',
  ),
};

/// How much of each hour's light shows at [time]. The four values add up to 1,
/// so the photos cross-fade gradually instead of switching.
Map<Hour, double> hourWeights(DateTime time) {
  final h = time.hour + time.minute / 60.0;
  const keys = <(double, Hour)>[
    (0, Hour.night),
    (4.5, Hour.night),
    (6, Hour.morning),
    (10, Hour.morning),
    (11.5, Hour.day),
    (15.5, Hour.day),
    (17.5, Hour.sunset),
    (19.5, Hour.sunset),
    (21.5, Hour.night),
    (24, Hour.night),
  ];
  final w = {for (final k in Hour.values) k: 0.0};
  for (var i = 0; i < keys.length - 1; i++) {
    final (t0, a) = keys[i];
    final (t1, b) = keys[i + 1];
    if (h >= t0 && h < t1) {
      final f = (h - t0) / (t1 - t0);
      w[a] = w[a]! + (1 - f);
      w[b] = w[b]! + f;
      break;
    }
  }
  return w;
}

Hour strongestHour(Map<Hour, double> w) =>
    w.entries.reduce((a, b) => b.value > a.value ? b : a).key;
