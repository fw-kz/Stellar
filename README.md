# Starumi

An iPhone app for browsing anime and playing it from community sources you add yourself, with live Anime4K upscaling. This version is for iPhone only: the Android, Windows, macOS and Linux code from Kazumi has been taken out.

Starumi is a modified version of [Kazumi](https://github.com/Predidit/Kazumi) (GPL-3.0), changed in December 2026. Its look is inspired by [Vesper](https://github.com/DjangoCustard225/Vesper); no Vesper code is used. It is not affiliated with either project. Starumi is released under the GPL-3.0 (see `LICENSE`), so if you share the app you must share its source code too.

## Build the iPhone app without a Mac

1. On your PC, unzip this folder and install [GitHub Desktop](https://desktop.github.com).
2. In GitHub Desktop, choose **File > Add local repository**, pick this folder, then choose **create a repository**.
3. Choose **Publish repository**. Untick **Keep this code private** if you want GitHub's free Mac builds for public projects.
4. On github.com, open the repository's **Actions** tab. The **Build iPhone app** run starts by itself. If it hasn't, open it and choose **Run workflow**.
5. When it finishes, open the run and download **Starumi-iPhone** under Artifacts. Unzip it to get `Starumi.ipa`.
6. Install the `.ipa` with a sideloading tool such as Sideloadly or AltStore.

If the build fails, copy the red error text from the run.

## Community sources

Starumi comes with no sources and contacts no source list until you add one.

- **Settings > Community sources > Source repository** takes a link to a folder that holds an `index.json`.
- **Add source** imports a single source from a link, a file or the clipboard, or lets you write one.

A repository is a folder with an `index.json` list and one JSON file per source, named after it:

```json
[{"name": "Example", "version": "1.0", "useNativePlayer": true, "author": "You", "lastUpdate": 0}]
```

Sources use the same format as Kazumi rules. Only add sources you trust, for content you have the right to watch.

## Liquid Glass

- **iOS 26 and later:** Apple's own Liquid Glass, tab bar, buttons and menus, through [cupertino_native_better](https://pub.dev/packages/cupertino_native_better).
- **iOS 15 to 18:** a glass shader (`shaders/liquid_glass.frag`) that bends what is behind it. [LiquidGlassKit](https://github.com/DnV1eX/LiquidGlassKit) takes the same two-way approach; none of its code is used, as it has no licence.

## Font

All text is San Francisco, Apple's own font and the one Vesper uses. The app asks for it by name in `AppleFont` (`lib/utils/theme.dart`): SF Pro Text below 20 points, SF Pro Display from 20 up. Code and logs use Menlo, the fixed-width font that ships with iOS. Apple doesn't allow San Francisco to be bundled, so it comes from the phone and there are no font files in this folder.

## Title artwork

Titles show their logo where one exists, English first. [ani.zip](https://api.ani.zip) matches each AniList title to its artwork on Metahub or TheTVDB, and Cinemeta finds the ones it misses by name. Titles without a logo show their name in large type. Episode names also come from ani.zip.

## What changed from Kazumi

- New Discover and title pages, glass tab bar and player controls, black theme and a new icon
- Discover with a featured card, rows by genre, full category pages and a bell for new episodes
- Title pages coloured from their cover, with the episode list under Play
- A tab bar that splits into two glass circles while scrolling, SF Symbols and an accent colour of your choice
- Library and Search in the style of Apple's own apps, and pages that grow out of their poster and can be pulled back down
- A glass player with panes for upscaling, speed, episodes and options, and eight colour looks with sliders
- Upscaling that first cleans up compressed video, draws it at the size of the screen and sharpens the outlines
- English text throughout
- Show info from AniList instead of Bangumi, with title artwork
- No built-in source list, schedule, live comments, app updater, Bangumi sync or Bangumi discussions
- Watch Together chat has its own message box, and messages show over the video
- iPhone only: other devices' code, packages, settings and player controls removed
- Needs iOS 15 or later

## Limits on iPhone

- **Cast** looks for TVs with DLNA. Apple only allows that search in apps with a permission it gives to paid developer accounts, so a sideloaded build may find nothing. **Apple player and AirPlay**, in the player's menu, is the way round it.
- Downloads pause when iOS suspends the app in the background.
