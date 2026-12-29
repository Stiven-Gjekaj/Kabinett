# Decisions

Each choice of the owner is written here, with its reason. A new choice that
replaces an old one names the old one.

## 2026-12-29: No server and no cost

- The app has no server. The project uses only free GitHub services.
- Reason: the owner does not pay for hosting, stores, or certificates.

## 2026-12-29: Sync on the same Wi-Fi

- Devices talk directly. Both must be on, with the app open.
- Without a camera, both devices show six digits, and the user confirms them.
- Reason: this needs no server and no account.

## 2026-12-29: Releases and gallery on GitHub

- Android gets a signed APK, and iOS gets an unsigned IPA.
- The gallery is a public repository, and the owner approves each submission.
- Reason: GitHub hosts both for free.

## 2026-12-29: 20 built-in types

- Pokemon, Yu-Gi-Oh!, Magic, One Piece, sports cards, manga, Funko Pop, and Hot
  Wheels join the twelve general types.
- Smaller games go to the gallery.
- People can share checklists as files. Reason: a niche with no database can
  then have a list that all its collectors use.

## 2026-12-29: One design with two moods

- Light mode is the museum label, and dark mode is the cabinet.
- Reason: a quiet background is good for very different hobbies, and the
  cabinet agrees with the name of the app.

## 2026-12-29: Development without a stop at each milestone

- The owner asked to finish all of the development. The work did not stop for
  an approval after each milestone.
- The choices below come from that work. The owner did not approve them one by
  one. Each one can change.

# Choices from the development

## Data

- Each field of a record has its own time stamp, and the newest change wins.
  Reason: two devices can change different fields of one item, and both changes
  stay.
- If the clock of a device was wrong, the app repairs the stamps
  automatically. Reason: a stamp from the future would win for years.
- An item that comes back after it was erased gets a new id. Reason: the other
  devices remember that the old id is erased.
- The app keeps seven daily backups, and seven of the other kinds. Reason: many
  imports on one day must not remove the daily backups.
- The backup folder has the name of the app in it. Reason: a person must know
  what the folder is.

## Types, sets, and import

- A type can have up to three online sources. Reason: a type for films and TV
  needs more than one.
- A set entry finds its item by the title and the number. Reason: the item can
  come from a scan, an import, or the keyboard.
- The app saves a picture from an online source only after the user confirms
  the item. Reason: a search must not fill the device.
- A CSV import shows each problem before it writes, and it writes all or
  nothing.
- Goodreads often gives 0 owned copies for a book that the user has. Such a
  book gets one copy, and a book on the "to-read" shelf goes to the wishlist.
- The fields of the built-in types come from the pages in
  [type-research.md](type-research.md). The five types in the gallery come from
  general knowledge, and a collector must check them.

## Sync

- The connection uses the Noise protocol with libsodium. [sync.md](sync.md) has
  the details. Reason: this project does not make its own protocol.
- If a user removes a device, it stays removed on all devices. To use it again,
  link it again.

## Gallery

- An owner of a type is an account number, not a name. Reason: a GitHub user can
  change the name, and another person can take the old one.
- A bot writes only the index of the gallery. A human approves each type.
- The files in the gallery have the license of the app.

## AI helper

- The helper is off. The user adds a key, or uses a free model on a computer.
- The default model of Anthropic is `claude-opus-5-6`. If the model refuses a
  photo, Anthropic can use a second model.
- The app checks each value of an answer against its field, and the user
  confirms the result.
- When the user selects a different provider, the app erases the key. Reason: a
  key must not go to the wrong company.

## Packages and platforms

- The app does not use `flutter_riverpod` or `fl_chart`. Reason: Flutter and a
  small painter do the same work, and each package can break an update.
- The repository has a copy of `flutter_onnxruntime` without its parts for
  Apple systems. Reason: Apple Vision reads the text there, so those builds do
  not need the engine.
- The text models read Latin letters only. The user can also type the text.
  Reason: models for more scripts make the app much larger.
- The app has its own font for Chinese, Japanese, and Korean text in a PDF.
- The macOS app does not use the App Sandbox. Reason: an app without a paid
  certificate must reach the backup folder that the user selects.
- macOS must not slow the app in the background. Reason: an import took five
  times longer.
- The APK is for ARM processors only. Reason: phones have them, and the file is
  smaller.
- There is no APK without the real key. Reason: an app with a test key can get
  no update.
