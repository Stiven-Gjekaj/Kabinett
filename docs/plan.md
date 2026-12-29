# Plan for Kabinett v1

This plan follows [build-prompt.md](build-prompt.md). Each milestone stops for
approval. Milestone 1 starts only after approval of this plan.

## Structure

One repository holds the app:

    packages/core/   pure Dart: types, validation, merge, clock, import, export
    app/             Flutter: data, platform, and UI layers
    types/           the built-in type files
    docs/            the design, the decisions, the sources, and the guides

`packages/core` is separate, so the compiler stops a Flutter import in it. The
gallery runs the validator from the same package.

The gallery is a second repository. It starts in milestone 8.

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

The versions, licenses, and platforms come from pub.dev on 29 December 2026.
The current stable Flutter is 3.50.4 with Dart 3.14.4. Read the documentation
of each package in the milestone that adds it.

| Package | Version | License | Reason |
|---|---|---|---|
| drift | 2.36.0 | MIT | Typed queries and versioned migrations on SQLite |
| sqlite3 | 3.9.4 | MIT | SQLite on all five platforms |
| flutter_riverpod | 3.5.0 | MIT | Connects the data to the screens |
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
| fl_chart | 1.3.2 | MIT | Value charts |
| share_plus | 13.3.1 | BSD-3 | Shares a type or a checklist |
| url_launcher | 6.3.3 | BSD-3 | Opens the submission page |
| flutter_local_notifications | 23.2.0 | BSD-3 | Reminders for loans |
| desktop_drop | 0.9.2 | Apache-2.0 | Drag and drop on desktop |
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
user confirms that they match. Bluetooth uses the same idea. The sync design in
milestone 7 gives the details for approval.

## What only you can provide

| Item | Milestone |
|---|---|
| Approval to install Flutter | 0 |
| Approval to create the app repository on GitHub and push | 2 |
| An Android phone and an iPhone for hands-on tests, if you have them | 2 |
| Sample exports from three collection apps, if I cannot find them | 3 |
| The Android signing key. You make it and keep a copy. | First 0.x release |
| Approval to create the gallery repository | 8 |
| Approval to change your SideStore source | First 0.x release |

No item costs money.
