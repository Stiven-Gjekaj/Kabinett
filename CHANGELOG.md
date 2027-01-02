# Changelog

Each release of Kabinett, the newest one first.

## 1.1.0 (2027-01-02)

The first start after this update changes the database. Version 1.0.0 cannot
open it after that, but it can read new backups.

### New

- You can publish a new version of a type or a checklist that is in the gallery.
  The app sets the version, asks what changed, and copies the text.
- You can undo the delete of an item, a copy, or a photo, and a change to many
  items.
- The app asks before Back, or a tap beside a dialog, drops your text. It also
  asks before it makes a field of many items empty.
- The search finds a part of a Chinese, Japanese, or Korean name. It finds
  "Straße" with "strasse" and "Łódź" with "lodz".
- After "No, you do not have this", the form starts with your words.
- A CSV import can change the value of a copy.
- The CSV file and the reports have the calculated facts of a copy.
- The app tells you as long as your newest backup is not in your backup folder,
  and it tries again.
- The trash says what else comes back with an item.
- A device that someone removed now says so.
- The app shows the address of the page for a key before it opens the page.

### Changed

- **Android:** the system backup and the transfer to a new phone do not copy
  Kabinett now. To move to a new phone, restore a backup of Kabinett, or link
  the two phones.
- The value of a day with more than one value is the last one that you added.
  Totals, the graph, and the reports can change because of this.
- The AI helper tells you all that it sends: the photo, the name of the type,
  and its fields with their help, options, and units. It sends the same as
  before.
- Add puts a new item in the collection that is on the screen.
- A copy shows only the facts that you gave. "Add a detail" adds the others.
- "Date acquired" replaces "Date bought", and the value in the statistics says
  for how many copies it is.
- The title and the necessary fields of an item cannot become empty.
- A note can have 20,000 characters. A longer note of version 1.0.0 stays whole.
- A new device has the name "Phone", "Tablet", or "Computer", if the system
  gives no useful name.
- The mark for an item that you own is easy to see on each photo, and the
  screens are easier to read with a large text.

### Fixed

Backups and data:

- A very long note no longer makes a backup that does not open, and it no longer
  stops the sync.
- A restore no longer deletes the backup that you selected.
- A restore continues if one photo does not open. On Android, one file that does
  not open does not stop a backup or a restore.
- "The backup is made" shows only for a complete backup.
- A backup writes a damaged photo again. A failed backup or an export that you
  stop leaves no files.
- A photo that only the backup folder still has stays there.
- A new backup stays, also if the clock was wrong before.
- A saved view keeps its tag after a restore, and an erased entry of a checklist
  can come back.
- A full disk or a damaged file has a clear message.

Sync:

- If items are missing on one device after the use of version 1.0.0, update both
  devices and link them again. You do not need to remove a device.
- A link to a removed device no longer removes your other links.
- Two devices that removed each other can link again. If the first attempt
  fails, try again.
- The removal of a device no longer waits for a device that does not answer.
- Long Japanese, Chinese, or Korean texts no longer stop the sync.
- A correction of a wrong clock keeps the order of your edits.
- "Try again" works after a failed start. The sync starts again after a fast
  change between apps, and after the disk was full.
- The app says when it has no local network, and shows no code that cannot work.

Import and export:

- A CSV import keeps the old value if it leaves out a bad value. It names the
  row that has a link or a place that is too long.
- A CSV export comes back with no change, also for tags with a comma, places
  with " / ", texts such as `'-5`, and two items that look the same.
- A CSV import adds no copies if the file has no Copy id. An item that you own
  and still want stays on the wishlist.
- Kabinett reads files of an old Excel, and files with a first line "sep=," in
  quotation marks.
- Normal cards from Moxfield and Deckbox match the cards that you have.
- A file of BoardGameGeek keeps the currency of each value, and very old games
  go in.
- A PDF report with many copies or long notes is complete.
- On Windows, you can stop an export with no error.
- An amount such as 0.500 is a half, and ¥ is yuan if your currency is the yuan.

Items, types, and sources:

- "Scan many" goes on after each code. Before, it waited for a tap.
- A page with a scanner shows one close button.
- A change of the collection in the form keeps what you typed, and the app asks
  only about values that the form shows.
- A double tap on "Add a copy" adds one copy.
- The answer for a code changes at once when you add the item.
- A price with an error does not stop an item that you only want.
- A page says so when its item, set, or collection is gone, or when a change did
  not work.
- A type with many removed fields can be shared again, and calculated fields that
  use each other are fast.
- The app reads sets with up to 200 pages. It tells you when a set is too large,
  and no longer leaves out entries.
- A link to a file can go to another address, such as a "raw" link of GitHub.
- The online search keeps each result with its source, also when you select
  another source and say no.
- A gallery with a new kind of file still shows the other files.

### Not tested

Automatic runs on the iOS simulator and the Android emulator work. An update
from 1.0.0 on the Android emulator kept all data. These parts were not tested:

- Hands-on use on Windows, Linux, an iPhone, an iPad, or an Android phone.
- A real camera. The scan reads pictures of codes in the tests.
- On iOS: the photo library, the backup folder, and the share page.
- A screen reader.
- The AI helper with a real provider. The tests use made answers.
- An update of an installed app on iOS, macOS, Windows, and Linux.
- A restore of a very large collection on a phone. A restore of 100,000 items
  needs about 1.5 GB of memory.

## 1.0.0 (2026-12-30)

The first release.

### New

- Collections with 20 built-in types, one type for anything, and an editor for
  your own types.
- Copies with a condition, a price, photos, a location, tags, and a loan.
- "Do I have this?", with a search and a barcode scan.
- Sets and checklists. Kabinett downloads the sets of Pokémon, Yu-Gi-Oh!,
  Magic, and One Piece.
- Online search for eight sources, and text recognition on the device.
- Sync between your devices on the same Wi-Fi.
- Backups, a trash, a history, export, import, CSV, a web page, and a PDF.
- A gallery of types from other people.
- An optional AI helper with your own key or a free model on your computer.

### Not tested

Automatic runs and runs by hand on a Mac, the iOS simulator, and the Android
emulator work. These parts were not tested:

- Hands-on use on Windows, Linux, an iPhone, or an Android phone.
- A real camera. The scan and the text recognition read pictures from files.
- The AI helper with a real provider. The tests use made answers.
- The backup folder on iOS, after a restart of the app.
- A loan reminder that appears at its time.
- Drag and drop, and the file windows on a desktop.
- An answer of MusicBrainz. Its server was busy at each try.
- An update that keeps the data on iOS, macOS, Windows, and Linux. On the
  Android emulator, an update kept the data.
- A real submission to the gallery by another person.
- The speed on a phone.
