import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/shell.dart';
import 'screens/welcome.dart';
import 'services/library.dart';
import 'services/player.dart';
import 'services/store.dart';
import 'services/widget_sync.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Playback runs in Android's Media3 service (PlaybackService.kt); this connects to it.
  Player.instance;
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: V.black,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  // Last time's song list loads in the background while the welcome screen plays.
  unawaited(Library.instance.warmUp());
  await Future.wait([
    Store.instance.load(),
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
  ]);
  WidgetSync.instance
    ..onOpen = _openFromWidget
    ..start();
  runApp(const VespersApp());
}

/// The home-screen widget's cover/title opens Now Playing; its add button opens "Add to playlist".
void _openFromWidget(String screen) {
  final ctx = appNavigator.currentState?.overlay?.context;
  final song = Player.instance.current;
  if (ctx == null || song == null) return;
  if (screen == 'nowPlaying') {
    openNowPlaying(ctx);
  } else if (screen == 'addToPlaylist') {
    showAddToPlaylist(ctx, [song.id]);
  }
}

class VespersApp extends StatelessWidget {
  const VespersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Whisper',
      navigatorKey: appNavigator,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const WelcomeScreen(),
    );
  }
}
