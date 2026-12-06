# Fua

A native Mac app that finds the clutter in your Apple Photos library — screenshots, receipts and
other utility shots, blurry photos, exact duplicates, and many takes of the same moment — and helps
you clear it out in one batch you approve.

## Principles

- **Nothing changes without your approval.** Suggestions go to a staging tray; only applying the tray
  touches the library, and Photos asks you to confirm. Deleted items stay in Recently Deleted for 30 days.
- **PhotoKit only.** Fua never reads or writes the library package on disk.
- **On-device.** No network calls and no cloud AI. Analysis uses Apple's Vision framework on
  small thumbnails already on your Mac.
- **Favorites, hidden photos, and photos in your albums are never suggested.**

## What it finds

| Screen | How |
|---|---|
| Dashboard | Where your space goes, by kind and by year |
| Junk | Screenshots; Vision's utility-shot flag (receipts, documents, whiteboards); photos in the bottom 5% for both sharpness and aesthetics |
| Duplicates | The same image hash at the same pixel size |
| Similar shots | Photos taken within a minute of each other that Vision sees as alike, and bursts; the best of each group is picked on sharpness, aesthetics and faces, and favorites always win |

The similarity threshold is in Settings (⌘,).

## Install

Download the latest DMG from [Releases](../../releases), open it, and drag Fua to Applications.

Fua isn't notarized by Apple, so the first launch is blocked. Open it once, then go to
**System Settings › Privacy & Security** and click **Open Anyway** next to Fua.

Requires Apple Silicon and macOS 15 or later.

## Build from source

Requires Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen
open PhotosOrganizer.xcodeproj
```

In `project.yml`, set `DEVELOPMENT_TEAM` to your own team ID (a free Apple ID works; Xcode shows it
under Settings › Accounts). Signing with a stable team keeps the Photos permission across rebuilds.

Debug builds block deletion until you tick "This is a test library" in the tray. Hold Option while
opening Photos to create a test library before you try it.

## Release

Bump `MARKETING_VERSION` in `project.yml`, commit, then:

```sh
scripts/release.sh            # builds build/Fua-<version>.dmg
scripts/release.sh --publish  # also creates the GitHub release v<version>
```

## Acknowledgements

Figures follow [Hairline](https://github.com/lucasmarkes/hairline) and the layout follows
[diagram-design](https://github.com/cathrynlavery/diagram-design), both MIT. Type is
[Instrument Serif](https://github.com/Instrument/instrument-serif) and
[Geist](https://github.com/vercel/geist-font), both under the SIL Open Font License.

## License

MIT. See [LICENSE](LICENSE).
