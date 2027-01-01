<p align="center"><img src="docs/assets/icon.webp" width="112" alt="Isle icon"></p>

<h1 align="center">Isle</h1>

<p align="center">A podcast app for Android and Windows. No account, just press play.</p>

<p align="center"><a href="https://jacknnnbauer.github.io/isle/">Website (Chinese)</a> · <a href="https://github.com/jacknnnbauer/isle/releases/latest/download/Isle.apk">Android</a> · <a href="https://github.com/jacknnnbauer/isle/releases/latest/download/Isle-Setup.exe">Windows</a> · <a href="https://github.com/jacknnnbauer/isle/issues">Issues</a> · <a href="README.md">中文</a></p>

<p align="center">
<img src="docs/assets/english.webp" width="24%" alt="Home in English">
<img src="docs/assets/show.webp" width="24%" alt="Show page">
<img src="docs/assets/player.webp" width="24%" alt="Player">
<img src="docs/assets/library.webp" width="24%" alt="Library">
</p>

Pick a few topics and the home page fills with shows. Each show gets its own color, taken from its cover, and its pages follow that color. Subscriptions, downloads and progress stay on your device. The interface is available in English and Chinese.

## Install

| System | Requires | Download |
| --- | --- | --- |
| Android | 7.0 or later, 64-bit | [Isle.apk](https://github.com/jacknnnbauer/isle/releases/latest/download/Isle.apk) |
| Windows | 10 or later, 64-bit | [Isle-Setup.exe](https://github.com/jacknnnbauer/isle/releases/latest/download/Isle-Setup.exe) |

Isle is not in any app store, so your system will ask you to confirm the install. On Windows, choose "More info", then "Run anyway". To update, quit Isle and install the new version over the old one; your subscriptions are kept. There is no iPhone release yet.

## Features

- **Discover**: daily picks from eight topics, a top 50 chart, categories, and search across shows, episodes and hosts. The English interface uses the US catalog.
- **Subscribe**: from search, by RSS link, or by importing OPML. You can export OPML at any time.
- **Listen**: 0.8× to 2× speed, hold the play button for a temporary 2×, chapters, tappable timestamps in show notes, sleep timer, skip intros, trim silence, and a queue.
- **Offline**: download episodes yourself, or let Isle download new ones over Wi-Fi. It keeps the latest 3 per show.
- **Recap**: eight pages about your year of listening, worked out on your device. Tap the card on the Me page three times.
- **Windows**: three layouts and a mini player. Space plays and pauses, ← and → skip, Ctrl + K searches, Ctrl + M opens the mini player.
- **Looks**: Color blocks, Classic, and a Simple mode with only your subscriptions. Light and dark.

## Privacy

There is no account, and no analytics or advertising code. Nothing syncs between devices. Isle connects to Apple's public podcast catalog for picks, charts and search; to each show's own servers for feeds and audio; to a show's website when its feed has no clear cover; and to Google Fonts the first time it needs certain fonts. Those services receive ordinary network requests.

## Build

You need Flutter 3.38 or later.

```bash
flutter pub get
flutter run
```

Run `flutter analyze` and `flutter test` before sending a change. Signing, the Windows installer and the code layout are described in the [Chinese README](README.md).

## License

[MIT](LICENSE). The bundled fonts, Bricolage Grotesque and Noto Sans SC, are under the SIL OFL 1.1.
