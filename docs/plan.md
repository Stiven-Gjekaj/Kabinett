# Plan for Kabinett v1

This plan follows [build-prompt.md](build-prompt.md). The owner approved it, and
then asked to finish all of the development without a stop at each milestone.
[CHANGELOG.md](../CHANGELOG.md) lists the parts that were not tested.

## Structure

One repository holds the app:

    packages/core/   pure Dart: types, validation, merge, clock, import, export
    app/             Flutter: data, platform, and UI layers, and the built-in types
    docs/            the design, the decisions, the sources, and the guides

`packages/core` is separate, so the compiler stops a Flutter import in it. The
gallery runs the validator from the same package.

The gallery is a [second repository](https://github.com/Stiven-Gjekaj/Kabinett-Gallery).

## Milestones

| # | Result | How we know that it works |
|---|---|---|
| 0 | Local Git repository, license, `AGENTS.md`, README, Flutter | An empty project builds on the Mac |
| 1 | Core: data model, database, type engine, history, clock, merge | Tests only. Random merges in any order give the same data. |
| 2 | Basic app on five platforms | Run on macOS, the iOS simulator, and an Android device or emulator. GitHub Actions runs Windows and Linux. |
| 3 | Backups, trash, export, import, CSV, file merge | Delete the app, install it, and restore everything |
| 4 | Type editor and 20 built-in types | Make a type with ten fields and no JSON |
| 5 | Scan, lookup, photo text, duplicate warning, "Do I have this?" | Saved responses in tests, and one live check of each source |
| 6 | Sets, checklists, set downloads, wishlist, values, statistics, PDF, web page | Download a Pokemon set, mark cards, and see the missing ones |
| 7 | Sync on Wi-Fi: design, approval, then code | Two real apps sync, and random simulations end the same |
| 8 | Gallery repository, checks, browser, publishing | A real submission goes from the app to an install |
| 9 | Desktop layout, accessibility, speed, security, guides | Measured numbers for each target |
| 10 | Release 1.0 | Install and update from the release files |

The visual design is in [design.md](design.md). Milestone 2 is the first that
uses it.

## Packages

The licenses and platforms come from pub.dev on 29 December 2026. The two files
`pubspec.lock` have the exact versions, and [.flutter-version](../.flutter-version)
has the version of Flutter.

| Package | Version | License | Reason |
|---|---|---|---|
| drift | 2.36.0 | MIT | Typed queries and versioned migrations on SQLite |
| sqlite3 | 3.9.4 | MIT | SQLite on all five platforms |
| uuid | 4.7.0 | MIT | Random ids, and derived ids for set entries |
| crypto | 3.0.8 | BSD-3 | The content hash of each photo |
| path_provider | 2.1.7 | BSD-3 | The data folder of each platform |
| intl | 0.20.3 | BSD-3 | Dates, money, and localised text |
| image | 4.15.1 | MIT | Thumbnails, and removal of photo location data |
| image_picker | 1.2.4 | Apache-2.0, BSD-3 | Photos from the phone |
| file_selector | 1.1.0 | BSD-3 | File and folder selection |
| saf_util, saf_stream | 3.3.0, 4.1.0 | BSD-3 | An outside backup folder on Android |
| archive | 4.8.3 | MIT | Zip files for export and backup |
| csv | 9.0.0 | MIT | CSV import and export |
| http | 1.7.0 | BSD-3 | Lookup and the gallery |
| flutter_secure_storage | 11.2.0 | BSD-3 | Lookup keys, the AI key, and device keys |
| flutter_zxing | 4.2.0 | MIT | Reads barcodes and makes QR codes on all five platforms |
| camera, camera_desktop | 0.12.2, 3.1.0 | BSD-3, MIT | The camera on phones and desktops |
| pdf | 3.14.0 | Apache-2.0 | The PDF report |
| share_plus | 13.3.1 | BSD-3 | Shares a type or a checklist |
| flutter_onnxruntime | 1.10.0 | MIT | Reads the text in a photo on Android, Windows, and Linux. The repository has a copy. |
| url_launcher | 6.3.3 | BSD-3 | Opens the submission page |
| flutter_local_notifications | 23.2.0 | BSD-3 | Reminders for loans |
| desktop_drop | 0.8.0 | Apache-2.0 | Drag and drop on desktop |
| bonsoir | 7.1.6 | MIT | Finds devices on the network |
| sodium | 4.1.5+4 | BSD-3, ISC | The libsodium cryptography library |

These parts use our own code, because it is small or no package fits:

- The type validator. The JSON schema package has no clear license, and our
  messages must name the problem.
- The expression language. It needs strict limits.
- The access to an outside backup folder on iOS.

Do not use `mobile_scanner`. It does not support Windows or Linux.

## Risks

| Risk | What we do |
|---|---|
| No package for photo text covers all five platforms without extra work | Test an open model with `flutter_onnxruntime` early in milestone 5. Use the Apple engine on Apple platforms. |
| Secure storage can fail in an unsigned macOS build | Test it in milestone 2. It holds no collection data. |
| An outside backup folder on iOS can lose its permission | Test it on a real iPhone in milestone 3. Show a clear warning if it fails. |
| `camera_desktop` is young and has few users | Test it in milestone 5. USB scanners and image files work without it. |
| OPTCG API can stop | The One Piece type works without a source. |
| Wi-Fi networks can block devices | Show the reason, and offer merge from file. |

## How to link a device without a camera

A short code that the user types needs a special protocol, and pub.dev has no
clear package for it. Instead, both devices show the same six digits, and the
user confirms that they match. Bluetooth uses the same idea.
[sync.md](sync.md) gives the details.

## What only the owner can do

| Item | When |
|---|---|
| Hands-on tests with an Android phone and an iPhone | Soon, because version 1.0 came out without them |
| Make the Android signing key and keep a copy. See [release.md](release.md). | Before the first APK |
| Approve the entry in the SideStore source | After the first release |
| Approve the types that other people send to the gallery | At each request |

No item costs money.
