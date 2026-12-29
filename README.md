<div align="center">
  <img src="fastlane/metadata/android/en-US/images/icon-fit.png" width="200px" />

  # Whisper

  ### Gothic music player for Android

</div>

## Screenshots

<div align="center">
  <div>
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/3.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/5.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/6.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/7.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/8.png" width="32%" />
    <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/9.png" width="32%" />
  </div>
</div>

## Features
- Play the music already on your phone, with no account, no ads and no internet
- A home screen that follows the real time of day: a church window at morning, sunset and midnight, each with its own light
- Browse songs, albums and artists, with search and sorting, and create custom playlists with a pinned Liked list
- See what you play most, all time, this month and this week, and what you played recently
- Control music from the notification, the lock screen and two home-screen widgets: a large one with your queue and a small one with controls
- Choose from four gothic wallpapers, or get a random one every time you open the app

## Download
**[⬇ Download Whisper 1.0.2](https://github.com/hosein-abdollahi/whisper/releases/latest/download/Whisper-1.0.2.apk)**

Old 32-bit phone? Use [this one](https://github.com/hosein-abdollahi/whisper/releases/latest/download/Whisper-1.0.2-32bit.apk)

All versions are on [GitHub releases](https://github.com/hosein-abdollahi/whisper/releases/latest)

## Build
1. **Get the Source Code**
   - Clone the repository or download the source code:
     ```bash
     git clone https://github.com/hosein-abdollahi/whisper.git
     ```

2. **Generate the Android build files**
   - Install [Flutter](https://docs.flutter.dev/get-started/install) (stable) and the Android SDK.
   - In the project folder, run:
     ```bash
     flutter create --org com.hosein --project-name whisper --platforms android .
     ```
   - Add Media3 at the end of `android/app/build.gradle.kts`:
     ```kotlin
     dependencies {
         implementation("androidx.media3:media3-exoplayer:1.5.1")
         implementation("androidx.media3:media3-session:1.5.1")
     }
     ```

3. **Run the project**
   - Connect a device or start an emulator.
   - Run `flutter pub get`, then `flutter run`, or `flutter build apk --release` for an APK.

That's it! The app should now be running.

You can also let GitHub build it: every push runs the **Build APK** workflow, and the APK appears under the run's Artifacts.

## Credits
Playback is built on a Media3 `MediaSessionService`, following [Lotus](https://github.com/dn0ne/lotus)

[Media3](https://developer.android.com/media/media3)

Fonts: [UnifrakturMaguntia](https://fonts.google.com/specimen/UnifrakturMaguntia), [Cinzel](https://fonts.google.com/specimen/Cinzel) and [Cormorant Garamond](https://fonts.google.com/specimen/Cormorant+Garamond) (SIL Open Font License)

Wallpapers and church photos by the author

## License
Whisper is licensed under [MIT](LICENSE)
