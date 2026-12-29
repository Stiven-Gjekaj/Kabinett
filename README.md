<div align="center">

<img src="assets/icon.png" alt="Kabinett" width="128">

# Kabinett

### One app for each thing that you collect

_Cards, coins, books, or something with no database. Your collection stays on your devices._

<p align="center">
  <img src="https://img.shields.io/badge/Android_·_iOS_·_macOS_·_Windows_·_Linux-1F2A24?style=for-the-badge" alt="Android, iOS, macOS, Windows, and Linux"/>
  <img src="https://img.shields.io/badge/Flutter-1F2A24?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"/>
</p>

<p align="center">
  <a href="https://github.com/Stiven-Gjekaj/Kabinett/releases/latest"><img src="https://img.shields.io/github/v/release/Stiven-Gjekaj/Kabinett?style=for-the-badge&color=B8391F&labelColor=1F2A24&label=Download" alt="Download the newest release"/></a>
  <a href="https://ko-fi.com/stivengjekaj"><img src="https://img.shields.io/badge/Ko--fi-Support_this_project-1F2A24?style=for-the-badge&logo=ko-fi&logoColor=white" alt="Support this project on Ko-fi"/></a>
</p>

<p align="center">
  <a href="https://github.com/Stiven-Gjekaj/Kabinett/actions/workflows/ci.yml"><img src="https://github.com/Stiven-Gjekaj/Kabinett/actions/workflows/ci.yml/badge.svg" alt="CI"/></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-1F2A24?style=flat-square" alt="GPL-3.0 License"/></a>
</p>

<p align="center">
  <a href="#overview"><b>Overview</b></a> |
  <a href="#features"><b>Features</b></a> |
  <a href="#install"><b>Install</b></a> |
  <a href="#status"><b>Status</b></a> |
  <a href="#building"><b>Building</b></a> |
  <a href="#documentation"><b>Documentation</b></a>
</p>

<p align="center">
  <img src="docs/pictures/phone-light-collection.jpg" alt="A collection of cards, in light mode" width="23%"/>
  <img src="docs/pictures/phone-light-thing.jpg" alt="One card with its facts and its copy" width="23%"/>
  <img src="docs/pictures/phone-dark-set.jpg" alt="A set that shows the missing cards, in dark mode" width="23%"/>
  <img src="docs/pictures/phone-dark-statistics.jpg" alt="Statistics of the collections" width="23%"/>
</p>

</div>

---

## Overview

**Kabinett** is a collection manager. A **type** tells the app which facts an
item has: a Pokémon card has a set and a number, and a stamp has a perforation.
The app has 20 types, and you can make your own without code. A type is a small
file, so you can also get one from another collector.

The app needs no account and no server. It costs nothing, and it works without
the internet.

## Features

- 20 types: Pokémon, Yu-Gi-Oh!, Magic, One Piece, other trading cards, sports
  cards, books, manga, comics, video games, board games, music, films and TV,
  LEGO, coins, stamps, figures, Funko Pop, Hot Wheels, and minerals. One more
  type is for anything
- An editor for your own types, with lists, dates, ratings, and formulas
- Many copies of one item, each with its condition, price, photos, location,
  and loan
- "Do I have this?" for a shop: type a name or scan a barcode, and see the
  answer at once. The app also warns you before you add a duplicate
- Sets that show what you own and what you miss. You can download the sets of
  Pokémon, Yu-Gi-Oh!, Magic, and One Piece, or make your own checklist
- Add an item from an online search, a barcode, or the text in a photo. The
  text recognition runs on your device
- A wishlist, tags, locations, loans with a reminder, and a value over time
- Sync between your devices on the same Wi-Fi, with no server between them
- A backup each day in a folder that you select, a trash, and a history of the
  changes
- Import from CSV files, with ready settings for Dragon Shield, Moxfield,
  ManaBox, Deckbox, Discogs, Goodreads, and BoardGameGeek
- Export to an open format, CSV, a web page, or a PDF for your insurance
- A [gallery](https://github.com/Stiven-Gjekaj/Kabinett-Gallery) of types and
  checklists from other people
- An optional AI helper that fills in fields from a photo, with your own key or
  a free model on your computer. It never gives a price

## Install

Get the file from the
[newest release](https://github.com/Stiven-Gjekaj/Kabinett/releases/latest).
The [install guide](docs/install.md) has the steps for each platform, and it
explains the warnings.

| Platform | File | How |
|---|---|---|
| iOS | `Kabinett.ipa` | SideStore, AltStore, or Sideloadly |
| Android | `Kabinett.apk` | Open it, or use Obtainium |
| macOS | `Kabinett-macOS.zip` | Move the app to Applications |
| Windows | `Kabinett-Windows.zip` | Extract it and start `kabinett.exe` |
| Linux | `Kabinett-Linux.tar.gz` | Extract it and start `kabinett` |

A release has an APK only if it was made with the release key. The
[release guide](docs/release.md) tells why.

## Status

This is the first version. Make a backup, and tell us what does not work.

- Automatic runs use the real app on macOS, Windows, Linux, the iOS simulator,
  and the Android emulator. They make items, edit them, export, and restore.
- Nobody did a hands-on test on Windows, Linux, or a real phone.
- [CHANGELOG.md](CHANGELOG.md) has a list of the parts that were not tested.

## Building

You need Flutter in the version of [.flutter-version](.flutter-version).

```bash
git clone https://github.com/Stiven-Gjekaj/Kabinett.git
```

```bash
cd Kabinett/app && flutter pub get && flutter gen-l10n && flutter run
```

On Linux, also install the packages that
[the build action](.github/actions/flutter/action.yml) names.

## Testing

```bash
cd packages/core && dart test
```

```bash
cd app && flutter test
```

This command runs the real app on a device, such as `macos`, and saves pictures
of each screen in `pictures/`:

```bash
./scripts/test-device.sh macos
```

## Project structure

```
packages/core/                 types, data, merge, sync, import, and export, with no screens
packages/flutter_onnxruntime/  a copy of a plugin that reads text on Android, Windows, and Linux
app/lib/screens/               one file for each screen
app/lib/data/                  the queries, the settings, and the AI helper
app/lib/platform/              the parts that are different on each system
app/assets/types/              the built-in types
app/integration_test/          the runs of the real app
scripts/                       the tests on a device, the releases, and the icon
docs/                          the guides and the reasons
```

## Documentation

| File | Contents |
|---|---|
| [docs/install.md](docs/install.md) | How to install the app and link devices |
| [docs/privacy.md](docs/privacy.md) | Which data leaves the device, and when |
| [docs/type-format.md](docs/type-format.md) | The format of a type and of a checklist |
| [docs/decisions.md](docs/decisions.md) | Each choice and its reason |
| [docs/sync.md](docs/sync.md) | How the sync works, and who can attack it |
| [docs/sources.md](docs/sources.md) | The terms of each online source |
| [docs/type-research.md](docs/type-research.md) | The pages that helped to select the fields of the types |
| [docs/speed.md](docs/speed.md) | The measured speed |
| [docs/design.md](docs/design.md) | The visual design |
| [docs/plan.md](docs/plan.md) | The milestones, the packages, and the risks |
| [docs/release.md](docs/release.md) | How the owner makes a release |
| [docs/build-prompt.md](docs/build-prompt.md) | The specification |
| [AGENTS.md](AGENTS.md) | The rules for an agent that works here |

## Credits

The data of an online search comes from
[TCGdex](https://tcgdex.dev), [YGOPRODeck](https://ygoprodeck.com),
[Scryfall](https://scryfall.com), [OPTCG API](https://optcgapi.com),
[Open Library](https://openlibrary.org), [MusicBrainz](https://musicbrainz.org),
[TVmaze](https://www.tvmaze.com), and [Wikidata](https://www.wikidata.org).

The names of games, brands, and companies belong to their owners. Kabinett is
not an official app of any of them, and it has no logos, card pictures, or card
data in it.

## License

GPL-3.0-or-later. Each copy and fork must keep this license and publish its
source. See [LICENSE](LICENSE).

These parts have their own licenses:

- Newsreader and Noto Sans, under the SIL Open Font License
- Droid Sans Fallback, under the Apache License 2.0
- The text models of PaddleOCR, under the Apache License 2.0
- [flutter_onnxruntime](packages/flutter_onnxruntime), under the MIT License
- The Flutter packages. The app lists their licenses in Settings.
