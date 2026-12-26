# Starumi

An iPhone app for browsing anime and playing it from community sources that people add themselves, with live Anime4K upscaling. It is written in Flutter, iPhone only, iOS 15 or later, and a modified version of [Kazumi](https://github.com/Predidit/Kazumi) under the GPL-3.0. `README.md` says what the app does. This file is for whoever changes it.

The package is still called `kazumi`, and the app's id is `app.nocturne.player`. Neither may change: with another id, an update would install as a new, empty app.

## Work on it

There is no Mac here, so the app is tested on Linux and built on GitHub.

```sh
flutter pub get                 # Flutter 3.50.4, the version the workflows use
flutter test                    # about 340 tests, no device needed
dart analyze                    # no errors; the warning in lib/bbcode and the infos are old
```

- Run the tests in two halves side by side to save time, and after a failure only the files that failed.
- MobX and Hive code is generated. Name the outputs you want: `dart run build_runner build --delete-conflicting-outputs --build-filter='lib/pages/player/**'`. It may still delete other `.g.dart` files. Look at `git status` and restore those with `git checkout -- <file>`.
- The tests can draw the real pages as pictures, which shows most mistakes in layout without an iPhone. Load a font under the names in `AppleFont`, pump `ModularApp` with `appModule`, and run `flutter test --enable-impeller --update-goldens` with `matchesGoldenFile` on an absolute path. Look at a picture of every page you change. In the Claude project, `/mnt/project-files/starumi-tools/` has this ready made.

## Build the app file

1. Raise `version` in `pubspec.yaml`, such as `0.9.0+900`. It stays below 1.0 until the owner says otherwise.
2. Push, then run the workflow **Build iPhone app** on the branch. A push to `main` starts it too.
3. The artifact `Starumi-iPhone` holds `Starumi.ipa`. It isn't signed, because the owner signs it.

The job needs one of GitHub's Macs and takes about 8 minutes. When none is free, GitHub drops it after 15 minutes. Then run the failed job again.

The branch `lab` holds a second workflow. It opens the app on a simulated iPhone, taps through it with `UITests/LabTests.swift` and keeps pictures, a film and the app's log. It checks out the branch named under `ref` in its workflow file, and every push to `lab` starts it. Use it for what Linux can't draw: Apple's glass, SF Symbols, the native tab bar and real data.

## Where things are

| Path | What it holds |
| --- | --- |
| `lib/bean/widget/` | Shared pieces. Look here before building a new one. |
| `lib/pages/` | One folder per page. `popular` is Discover, `collect` the Library, `info` a title's page, `my` and `settings` the Settings. |
| `lib/pages/player/` | The player: `player_item.dart` holds it together, `player_item_panel.dart` its buttons, `pane/` the panes, `controller/` its state. |
| `lib/pages/video/` | The page around the player: episodes, sources, full screen. |
| `lib/plugins/`, `lib/services/plugin/`, `lib/services/video_source/` | Community sources: their format, import and how a video is found. |
| `lib/request/apis/anilist_api.dart` | Everything that comes from AniList. |
| `lib/services/title_logo_service.dart`, `show_details_service.dart` | Title artwork and episode names from ani.zip, Metahub and Cinemeta. |
| `lib/services/storage/` | Settings and history in Hive. |
| `lib/utils/theme.dart` | Colours, measurements and fonts: `AppDesign`, `AppleFont`. |
| `ios/Runner/StarumiNative.swift` | The native tab bar and the drawing of SF Symbols. |
| `assets/shaders/` | What mpv runs on the video. `mpvShaders…` in `lib/utils/constants.dart` lists the files of each level in order. |
| `shaders/` | What Flutter runs: glass, soft edges, colour looks. |

The shared pieces used most: `PageMotion`, `ZoomCard` and `PullToClose` (movement), `Glass`, `GlassIconButton` and `GlassMenuButton`, `PanePage` with `PaneRow` and `PaneSlider`, `LargeTitlePage`, `SettingsList`, `EdgeBlur`, `SF` with `SFIcon`, `PosterTile`, `KazumiDialog`.

## How it should look and move

It should feel like one of Apple's own apps. When in doubt, do what they do.

- Black, white and grey with one accent colour of the user's choice. A title's page takes its colours from the cover (`showTheme`). Light mode exists, so check both.
- San Francisco by name through `AppleFont`. It can't be bundled.
- SF Symbols only, through `SF`. A new icon needs its symbol's name in `SF.names`, or the phone shows a stand-in. The simulator run checks that every name exists.
- Apple's own Liquid Glass on iOS 26 and later (`GlassSupport.native`), `liquid_glass.frag` before that. Anything new has to work with both.
- Lists are grouped cards: one line per row, thin dividers, the current value in grey on the right.
- What scrolls fades under a soft edge (`EdgeBlur`), never a hard line.
- Movement is one quick spring that a finger can take over at any time. Nothing may jump, blink or change size on the way. Heavy work waits for `PageMotion.settled`.
- Text is plain UK English in sentence case: "Colour", "Couldn't save the layout. Try again".
- One way to do a thing. Don't add a second button that opens the same page.

## Rules

- The app comes with no sources and contacts no list until the user adds one. Don't add any, and don't add support for the source formats of other apps. `foreign_source.dart` tells people when a link was made for one of those.
- Keep the GPL-3.0 licence and the notices of what the app builds on. Check the licence of anything you add.
- Comments say why, in whole sentences, only where the code can't.

## Traps

- **Native views.** On iOS 26 and later the glass buttons and the tab bar are real iOS views. A button can't be drawn twice, or under a card that moves over it, so `GlassStill` stands in for it on the way and `ZoomCard.openedOf` fades it in. The bar floats above everything, so `TabBarPopupObserver` moves it aside for sheets.
- **Blur on a moving page.** The engine drops a page's rounded clip before a blur, so whatever blurs what is behind it has to cut itself with `PageShape`.
- **Pulling a page down.** A list is only hit where it has a row, never between two. `PullToClose` therefore asks the list itself where it is scrolled to.
- **Upscaling.** The video has to be drawn at the size of the screen (`upscaledSize`), or Anime4K has nothing to enlarge. Use shader files and mpv's `bilinear`. Scalers that need a table, such as `spline36`, drew a black picture with OpenGL ES, which is what the phone uses.
- **Colour looks.** They are a filter over the video, so a saved screenshot has to go through `Coloured.paint` as well.
- **Settings.** A new `SettingKey` needs a `group`. A changed default doesn't reach phones that stored the old one, so give the setting a new name, as `hardwareDecoder` did.
- **Tests with storage.** Writing to Hive inside `testWidgets` never finishes, because time stands still there. Do it in `setUpAll` or in `tester.runAsync`.
- **Tests with a keyboard or a safe area.** Set them on `tester.view`, since a `MediaQuery` around the widget doesn't change by itself.
- **Leftovers.** Nothing uses `lib/pages/popular/popular_controller.dart` and its `.g.dart` any more. The owner decides when they go.
