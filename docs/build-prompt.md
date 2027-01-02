# Build prompt: Kabinett v1

## 0. Rules that come first

These rules override all text below them.

- The name of the app and of the repository is Kabinett.
- Use `Asabunko` and `Margin` as the model repositories. They are in the same
  parent folder. Copy their `AGENTS.md` rules, their license (GPL-3.0), and
  their README and docs layout. Keep a `docs/decisions.md` and a
  `CHANGELOG.md`.
- Do not take rules from the other folders there. Some of them are projects of
  other people, for example Zed and Biome.
- **The project costs its author nothing.** There is no server, no paid
  account, no paid certificate, and no paid API. If a task needs money, stop
  and tell me.
- **The app has no server of its own.** The user can do everything on their
  own devices.
- You can use the free GitHub services: public repositories, Releases, Pages,
  Issues, and Actions.

## 1. What we build

Kabinett is a collection manager for phones and desktops. It works as well for
a niche collection (rocks, transit tickets, keycaps) as for a common one
(books, trading cards).

The core idea is **collection types as files that people share**. A type
defines the fields, the card layout, the condition scale, and an optional
lookup source for one kind of collectible. A person who knows a niche makes
the type one time and publishes it. Other people install it.

**The rule that decides design arguments:** a built-in type gets no special
treatment. It is a type file, and the same engine loads it. If a feature needs
`if type == "books"` in the app code, the engine lacks something. Correct the
engine.

### Why a person changes to this app

1. Their niche feels purpose-built. It does not feel like a generic form.
2. They add many items quickly.
3. Their data is safe and is theirs. It works offline, syncs directly between
   their devices, makes its own backups, and exports completely with photos.

### The app has failed if

- A person must edit JSON by hand to make a type.
- A crash, a sync, an import, a merge, or a type edit can lose an item.
- An export leaves something out.
- A person needs an account or an internet connection to catalogue, search,
  sync, back up, or export.
- Another person on the same network can read the data that syncs.
- The author must pay to keep the app in operation.

## 2. Scope

### In v1

- iOS, Android, macOS, Windows, and Linux, from one codebase
- The type engine, the visual type editor, and the built-in types in section 5
- Things, copies, wishlist, sets with completion, tags, nested locations, and
  loans
- Checklists that people share as files, and a warning before a duplicate
- Barcode scan, online lookup, photo recognition, and "add another like this"
- Search, filter, sort, saved views, grid view, table view, and bulk edit
- Values with history, and automatic prices where a source permits them
- Encrypted sync between the devices of a user on the same local network,
  photos included
- A public gallery of types and checklists in a GitHub repository
- Automatic local backups, full export and import, and file merge
- Statistics, a PDF report, and a web page export

### Not in v1

Do not build these. If you think that one is essential, suggest it separately.

- A sync server, a relay, or cloud sync
- Sync between devices that are on different networks. Merge from file covers
  this case.
- App Store, Play Store, or F-Droid releases
- A marketplace, trades, chat, followers, or public user profiles
- Separate accounts for one collection. The devices of a household can link to
  each other.
- Payments, subscriptions, ads, analytics, or tracking
- Totals that convert between currencies
- A full web version of the app

## 3. Stack

- Flutter and Dart, latest stable
- SQLite with a typed query layer, versioned migrations, and full-text search
- Use maintained packages and keep the count low. Give one line of reason for
  each package in the README.
- Read the current documentation of each package and API before you use it. Do
  not use your memory for a version or a method name.
- Each package must have a license that GPL-3.0 permits. Prefer an open-source
  engine to a closed one, also for text recognition and barcodes.
- Use an established, audited cryptography library. Do not invent a cipher, a
  protocol, or a key derivation scheme.

Keep these layers apart:

- **Core:** pure Dart with no Flutter imports. It holds the type engine, the
  validation, the merge, the sync logic, the import, and the export. It also
  has a command-line validator for type files. The gallery uses that validator.
- **Data:** the database, the photo files, the network, and secure storage.
- **Platform:** the camera, the scanner, text recognition, device discovery,
  and file access. Each one is behind an interface.
- **UI:** screens and widgets. It has no SQL and no merge logic.

## 4. Data model

| Entity | Meaning | Main contents |
|---|---|---|
| Type | A kind of collectible | id, version, definition JSON |
| Collection | A named group of one type | id, type id, name |
| Thing | The item in the abstract: this edition, this printing | id, collection id, title, field values (JSON), wanted flag |
| Copy | One physical example that the user owns | id, thing id, condition, price paid, currency, date acquired, location id, notes, field values (JSON) |
| Set | A checklist of things | id, collection id, name, checklist id and version (optional) |
| Set entry | One slot in a set | id, set id, label, number, variant, field values (JSON), linked thing id (optional) |
| Location | A place, which can be inside another place | id, parent id, name |
| Loan | A copy that is lent out | id, copy id, borrower name, date out, date due, date returned |
| Value | What a copy was worth on a date | id, copy id, amount, currency, date, source |
| Photo | An image of a thing or a copy | id, owner id, content hash, order |
| Tag | A label | id, name, and links to things |
| Saved view | A stored filter, sort, and layout | id, collection id, definition JSON |
| Change | The history of each edit | id, entity id, field, old value, new value, timestamp, device id |

Rules:

- The device makes each id. Each id is a UUID.
- A thing can have no copies. The wanted flag puts it on the wishlist.
- A thing with two or more copies is a duplicate.
- A variant, such as a normal card and a holo card, is a separate thing and a
  separate set entry.
- A set entry is complete when its linked thing has one copy or more. Show the
  progress as "42 of 60".
- Store money as whole minor units with a currency code. Show one total for
  each currency.
- The name of a photo file is its content hash. The database holds only
  references.
- One transaction holds a write and its change record.

### Duplicate warning

- A type lists its `identity` fields. Two things with the same values in these
  fields are the same thing. For a card, these can be the set, the number, the
  variant, and the language.
- Before the app saves a thing that the user owns, it says so. It offers "add
  another copy", "add as a separate thing", and "cancel".
- The warning also works in batch scan, a pasted list, and CSV import. There it
  marks the row and does not stop the work.
- A type with no `identity` fields gives no warning. Each rock is different.
- Compare text without a difference for case, extra spaces, or accents.

### Trash

- A delete is soft. A deleted record goes to a trash, and the user can restore
  it.
- When the user empties the trash, erase the content, the photos that nothing
  else uses, and the old values in the change history. Keep only a deletion
  marker with the id and the time.
- A purge always wins. If a different device edited that item, the item does
  not come back. Tell the user, and name the backup that still holds it.

### Locations

- A user cannot move a location into itself or into its own child.
- Two devices can each make a permitted move, and the two moves together can
  make a loop. Break the loop at the location that moved last by the logical
  clock. Put that location at the top level and tell the user. Each device must
  get the same result.

## 5. Type files

A type is one JSON file. This example shows the intended shape. Improve it if
you find a problem, and explain why.

```json
{
  "formatVersion": 1,
  "id": "7b0c1c0e-5a43-4c57-9d0b-2f6a0f3f9b11",
  "version": 1,
  "name": "Rocks and minerals",
  "author": "",
  "icon": "gem",
  "thingFields": [
    { "key": "mineral", "label": "Mineral", "kind": "text", "required": true },
    { "key": "hardness", "label": "Mohs hardness", "kind": "number", "min": 1, "max": 10 },
    { "key": "class", "label": "Class", "kind": "choice", "options": ["Silicate", "Oxide", "Carbonate", "Other"] }
  ],
  "copyFields": [
    { "key": "found_at", "label": "Where found", "kind": "text" },
    { "key": "weight", "label": "Weight", "kind": "number", "unit": "g" }
  ],
  "conditions": ["Museum", "Excellent", "Good", "Damaged"],
  "card": { "title": "mineral", "subtitle": "class", "badge": "hardness" },
  "carryOver": ["mineral", "class", "found_at"],
  "identity": [],
  "lookup": null
}
```

The field kinds are: text, long text, number (optional unit, min, and max),
yes/no, date (year, year and month, or full), choice, multiple choice, link,
rating, and calculated.

A calculated field uses a small, safe expression language. It has arithmetic,
comparison, and text joining over the fields of the same item. It has no loops
and no access to other data.

`card` controls the item card. `carryOver` lists the fields that "add another
like this" keeps. `identity` lists the fields that find a duplicate.

### Built-in types

The app ships with 20 types and a plain "anything" type:

- **General:** books, comics, manga, video games, films and TV, music, board
  games, LEGO sets, coins and banknotes, stamps, figures and toys, and rocks
  and minerals
- **Cards:** Pokemon, Yu-Gi-Oh!, Magic: The Gathering, One Piece, sports cards,
  and a general trading card type for all other cards
- **Toys:** Funko Pop and Hot Wheels

Other types, such as Digimon, Disney Lorcana, sneakers, and watches, go to the
gallery. They can arrive without an app update.

- A type must be good without a lookup source. Sports cards, Funko Pop, and Hot
  Wheels probably have none.
- Do not ship a logo, artwork, a card image, or a card database. The app
  downloads card data from the source when the user asks for it.
- Use the name of a brand only to describe the type. Say in the app and in the
  README that Kabinett is not official and has no link to the brands.

Before you write a type, find out what collectors in that hobby record. List
the sources that you used for each type.

### Changes to a type that has items

- **Add a field:** existing items show it as empty.
- **Rename a label:** the `key` does not change, so no data moves.
- **Remove a field:** hide it and keep the stored values. If the user restores
  the field, the values come back.
- **Change the kind of a field:** before you apply it, show how many values
  convert and how many do not. Keep the original of each value that fails.
- **Install a newer version:** show what changes, then ask.
- **Two devices change the same type while they are apart:** both must end with
  the same type, and no item data is lost.

### Checklist files

A checklist is one JSON file that anyone can share. It makes a niche with no
online database work: one person writes the list, and other people use it.

- It holds an id, a version, a name, an author, the id of its type, and its
  entries. Each entry has a fixed id, a label, and optionally a number, a
  variant, and field values.
- It never holds copies, photos, prices, notes, or what a person owns.
- A user makes a checklist from any set and exports it. Before the export, show
  exactly what the file holds.
- A checklist remembers if it came from a lookup source. The user can keep it,
  back it up, and sync it. The app does not publish it to the gallery, because
  some sources forbid a new publication of their data.
- When a user installs a checklist, offer to install its type if it is missing.
- **Install a newer version:** show the added, changed, and removed entries,
  then ask. A removed entry must never remove a thing or a copy that the user
  owns.

### Safety

Type files and checklist files come from strangers.

- They are data only. Never run code from them.
- Validate them against a schema. Reject a bad file with a message that names
  the problem.
- Limit the file size, the field count, the entry count, the text length, and
  the complexity of an expression.

## 6. Add items

### Lookup

A type can describe an online source as data: a request template, and a map
from the JSON response to the field keys. Support search by barcode and by
text. The device calls the source directly.

A source can also give a list of sets and all entries of one set. The user
selects a set, and the app downloads the full list as a checklist. It works
offline after that. The user can then compare what they own with the full set.
A new download of the same set follows the rules for a newer checklist.

The template must support a GET and a POST request, results on many pages, and
one card that gives an entry for each of its variants. TCGdex needs all three
to give a full set with its variants in few requests.

- Use HTTPS only.
- Before an installed type contacts a host for the first time, show the host
  name and ask.
- Refuse local and private network addresses, also through a redirect.
- Set timeouts and a response size limit. Obey the rate limits of the source.
  Cache the results on the device if the terms permit it.
- Show results as suggestions that the user confirms. Never overwrite a value
  that the user typed without a question.
- When the device is offline, or the source finds nothing, go to manual entry.
  Keep the barcode or the search text.

**Sources that need a key**

- Never put an API key in the app, a type file, or the repository.
- The user adds their own free key in the settings. Show a short guide with a
  link to the page that gives the key.
- Keep keys in the secure storage of the platform. Do not put them in a sync, a
  backup, or an export.
- Bind each key to one host. A type cannot send a key to a different host.
- No built-in type needs a key. A type from the gallery can need one. The
  template supports no key, or a key in a header or a query.
- Without a key, the app does not show an error. It offers manual entry and one
  quiet link to add a key.

**Sources for v1**

`docs/sources.md` holds the results of the first check, with the rules of each
source. None of these sources needs a key.

- **Pokemon:** TCGdex. A Pokemon source with full sets is necessary for v1. If
  it stops or its terms change, stop and tell me.
- **Yu-Gi-Oh!:** YGOPRODeck
- **Magic:** Scryfall
- **One Piece:** OPTCG API. One person operates it, and it gives no license.
  The type must stay good if this source stops.
- **Books and manga:** Open Library, by ISBN and by text
- **Music:** MusicBrainz
- **TV:** TVmaze
- **Films and video games:** Wikidata. It is weaker than a specialist source.
  Show me the quality before you call it complete.
- **LEGO, board games, comics, and coins:** ship without a source, unless you
  can confirm the terms of one.

Do not use TMDB, IGDB, Discogs, AniList, Comic Vine, or Numista. Their terms
conflict with an app that stores a collection for years, or are not clear.

- Read the terms of each source again before you write its lookup and before
  each release. Record in the README if they permit our use, storage, and
  attribution. The project has a Ko-fi link, so examine each "non-commercial"
  term with this in mind. If the terms do not permit our use, leave the source
  out and tell me.
- Send a User-Agent with the app name, its version, and the address of the app
  repository. Do not send my email address.
- Show the credit that each source needs, next to the data and in the README.

### Photo recognition

- **On the device, by default:** read the visible text, such as a title, a set
  code, or a catalogue number. Use it to search the lookup source of the type.
  Use the text recognition of the system on Apple platforms. On the other
  platforms, use one bundled open-source engine that works offline.
- **Optional AI provider:** the user can add their own API key, or the address
  of an Ollama server. This is off by default. Say plainly that the app sends
  the photo to that provider. This address can be on the local network.
- Give the AI the fields of the type. It must return values that match them.
  Validate the answer, show it as a suggestion, and mark the guessed fields.
- The AI must never give a price or say that an item is authentic.

### Speed

- Batch scan stays on the camera and puts the results in a queue for review.
- "Add another like this" keeps the `carryOver` fields.
- In a set, one tap marks an entry as owned. The app makes the thing and one
  copy from the entry. More details are optional.
- A second tap removes the mark. If the copy has details, ask first.
- "Do I have this?" is a quick search by text or scan. It answers yes or no,
  with the number of copies, and works offline. It is for use in a shop.
- On desktop, support a webcam, a USB scanner that types like a keyboard, and a
  pasted list.

## 7. Values

- The user can record a value by hand at any time. Each value keeps its date
  and its source.
- Use an automatic price only where a source gives one and its terms permit it.
  Show the source and the date next to each price.
- Never estimate or invent a price. If there is none, show no price, and let the
  user record a value.
- Show the value over time, and the price paid against the current value, for
  each item and each collection.

## 8. Sync on the local network

Sync is optional. The app is fully usable without it. There is no account, no
server, and no recovery code.

### What the user sees

1. The user opens the app on two devices on the same network and selects "Link
   a device".
2. One device scans the QR code of the other. If there is no camera, both
   devices show the same six digits, and the user confirms that they match.
3. While the app is open on both devices, changes go across by themselves. A
   small status shows: synced, syncing, no device found, or needs attention.

The settings show the linked devices, the time of the last sync with each one,
and a remove button.

Tell the user these limits before the first link:

- Both devices must be on, on the same network, with the app open. A phone
  stops the sync when the app goes to the background.
- Some guest, office, and hotel networks block traffic between devices. A
  personal hotspot or merge from file can help.
- If the user loses all devices and all backups, the data is gone.

### How it must work

- The database on the device is always the source for the screen. The interface
  never waits for the network.
- Each device holds the full data. No device is the main one.
- Changes pass through devices. If A syncs with B, and B later syncs with C,
  then C gets the changes of A.
- Find devices with the standard local discovery of the platform. If discovery
  fails, let the user type an address. Explain the local network permission on
  iOS and macOS and the firewall question on Windows.
- Each device has its own key pair. Linking exchanges the public keys. Both
  sides prove their identity on each connection, and the app encrypts all
  traffic.
- A device that is not linked gets no data. The discovery message must not hold
  a user name, a collection name, or a count.
- The six digits come from the keys of both devices. Use an established method,
  so that a device in the middle cannot make the digits match. The request
  expires, works one time, and has an attempt limit.
- Keep the keys in the secure storage of the platform. If they are lost, for
  example after a reinstall, the user links the device again. The collection
  must stay readable without them.
- An interrupted transfer continues later. The same change two times has no
  effect.
- Send records first and photos after them. Send a photo only if the other
  device does not have it. Show a thumbnail until the photo arrives.
- To remove a device, tell the other linked devices to refuse it. A device
  learns this at its next sync. Say plainly that the removed device keeps the
  data that it has.
- Different app versions can meet. An older version must not damage newer data.
  It stops the sync and asks for an update.

### Merge rules

Sync and file merge use **the same merge code**.

- Compare field by field. The later change wins.
- Order the changes with a hybrid logical clock. The device id breaks a tie.
- Keep the losing value in the history.
- If one side soft-deleted an item and the other edited it later, keep the item
  and tell the user. If one side purged it, the rule in section 4 applies.
- Merge tags, photos, and set entries as single additions and removals. Do not
  merge them as whole lists.
- Two devices can mark the same set entry while they are apart. The result is
  one thing with one copy, not a false duplicate. Derive these ids from the set
  entry id. Two devices that install the same checklist in the same collection
  must also get the same set and entry ids.
- All devices that saw the same changes hold the same data, in any order of
  arrival.
- If the clock of a device is far wrong, do not let it win each conflict. Stop
  the sync and ask the user to correct the clock.
- Keep the last logical clock of each field, and each deletion marker, with the
  record. The merge must not need the full history. A device that was away for
  a year must still sync correctly after the app compacts old history.

Before you write sync code, give me a short design. It must cover the threat
model, linking, keys, the message format, device removal, and the merge rules.
Wait for my approval.

## 9. Type gallery

The gallery is a public GitHub repository, separate from the app repository. It
holds the type files, the checklist files, and an index file that GitHub
Actions makes. The rules below apply to checklists and to types.

- The user browses, searches, previews, and installs types in the app without
  an account.
- The app reads the index over HTTPS, keeps a copy, and works normally when
  GitHub is not reachable. Say in the privacy text that GitHub sees the IP
  address of the user.
- To publish, the app shows exactly what becomes public, saves the file, and
  opens a prepared submission page on GitHub. The author adds the
  file and sends it with their own GitHub account. Never include an item.
- GitHub Actions runs the validator from the core package on each submission.
  This is the same validation as an import. Treat the submission as hostile: it
  must not run code or reach a secret.
- A submission waits until I approve it on GitHub. GitHub is the admin page.
- Each type shows its author name, version, change notes, and each host that it
  contacts.
- Only the GitHub account that published a type can update or withdraw it.
  Installed copies continue to work.
- A user can report a type. The app opens a prepared issue.
- A person without a GitHub account can share a type as a file. The app also
  installs a type from a file or an HTTPS link.

Make the submission steps clear for a person who does not write code. Test them
with real submissions before you call them complete.

## 10. Screens

1. **Home:** collections with a cover photo, an item count, and set progress.
   The first run offers the built-in types, the gallery, "make my own",
   "import", and "restore a backup".
2. **Collection:** a photo grid or a table. Search, filter, and sort by any
   field, and save the result as a view. Quick filters show owned, wanted,
   duplicate, and lent items.
3. **Item:** photos, thing fields, then a list of copies with value, location,
   and loan. Edit in place. Show and undo past changes.
4. **Add:** scan, photo, search, or type. "Do I have this?" is one tap from the
   home screen.
5. **Sets:** a checklist with progress that shows what is missing. Fill it from
   a lookup where the source supports it, from a checklist file, from the
   gallery, by hand, or from a pasted list. Tap an entry to mark it. Filter by
   owned and missing.
6. **Type editor:** add, reorder, and edit fields with a live preview of the
   card. Start from blank or from an existing type. Export or publish.
7. **Gallery:** as in section 9.
8. **Locations and loans:** what is in each place, what is lent, and what is
   overdue, with optional local notifications.
9. **Statistics:** counts, value over time, a breakdown by any choice field,
   and recent items.
10. **Settings:** linked devices, backups, export, import, trash, lookup keys,
    AI provider, storage, and appearance.

On desktop, use the space: a sidebar, a list and a detail view side by side,
multi-select edit, keyboard shortcuts, and drag and drop for photos and import
files. It must not look like a stretched phone app.

These are also necessary: light and dark mode, system text size, screen reader
labels, full keyboard use on desktop, and useful empty and error states. Keep
all user text in localisation files from the start. v1 is English only.

## 11. Backup, export, and import

### Automatic backup

- Make a backup each day when data changed. If the app did not run, make it
  at the next start. Keep the last 7.
- Also make one before each import, file merge, type change, backup restore,
  and database migration, and before the first sync with a new device.
- Backups share photo files by content hash. Seven backups must not hold seven
  copies of each photo.
- **Keep backups outside the app.** On iOS and Android, a delete of the app
  also deletes its data. Ask the user to select a folder on the first run, and
  explain why. If there is no outside folder, or it stops working, show this
  clearly.
- Restore from inside the app, also in a new install. The restore must work
  without a key from the old install.
- Sync is not a backup. Backups run with sync on or off.

### Restore with linked devices

Ask if the user wants to bring back missing items, or make all devices match
the backup. Old data must never overwrite newer data without a question.

### Export and import

- **Full export:** one zip with documented JSON, each photo, and each type
  file. An import into an empty app must reproduce everything except the lookup
  keys, the AI key, and the device links. Offer a password.
- **CSV:** export one file for each collection, with one row for each copy. A
  thing without a copy gets one row. Each row has the thing id. Import with a
  column map, a preview, and a report of each row that failed and why. Include
  ready maps for three or more popular collection apps, tested on real sample
  files. If you cannot get a sample file, tell me which one you need.
- **Merge from file:** use the sync rules. Before you apply it, show the
  additions, changes, deletions, and conflicts.
- **PDF report:** selected items with photos, condition, price paid, and value,
  for insurance records.
- **Web page export:** one self-contained, read-only page of a collection.
  Leave out prices, locations, loans, and notes unless the user includes them.
  Remove the location data from photos.

Do not trust an imported archive. Block path traversal, limit the unpacked
size, and apply nothing unless the full file is valid.

## 12. Speed targets

Test with a generated collection of 10,000 things, 12,000 copies, and 5,000
photos.

- The home screen is usable 2 seconds after a cold start.
- Search results appear 100 ms after the last key.
- The grid scrolls smoothly. It uses thumbnails, never full-size photos.
- When two devices are connected, one edit reaches the other in 5 seconds.
- Sync, export, and import run without a blocked interface. They show progress
  and a cancel button.

Report the measured numbers and the device. If the app misses a target, say so.

## 13. Tests that must exist

- Type validation: valid files, broken files, hostile files, and hostile
  expressions
- Each type change in section 5, with proof that no value is lost
- Export, then import into an empty app: the same data and photos
- Merge: edits on both sides, delete against edit, purge against edit, a
  location loop, clock differences, the same file two times, and A into B with
  the same data as B into A
- Sync simulation: several devices with random edits, disconnects, reordering,
  duplicates, and long absences. The data passes through other devices. All
  devices must end with the same data. Save the random seed of each failure.
- Sync security: an unlinked device and a removed device get no data, a wrong,
  expired, or reused link request fails, and captured traffic
  holds no readable user data
- Purge: no erased content stays in the database, the history, or the photos
- Duplicate warning: same item, different variant, different language, a type
  with no identity fields, and a batch that holds the same item two times
- Checklists: export and install, a hostile file, a newer version that removes
  an owned entry, and proof that no owned data is in the file
- Set entries: mark and unmark, and the same entry marked on two devices
- Restore a backup with linked devices, for both choices
- Restore a backup into a new install that has no old keys
- An old app version against newer data
- Database migration from each earlier schema version
- A failure halfway through an import or a sync leaves the data as it was
- Lookup maps against saved sample responses, with no live network calls
- Lookup keys: a type cannot send a key to a different host, and no export,
  backup, or sync holds a key
- Gallery: the validator refuses hostile submissions, and a different account
  cannot replace a type
- One full run on each platform: create, edit, export, and restore
- One full sync run between two real app instances

## 14. Build order

Stop after each milestone. Show me what works, what does not work, and each
decision that I did not specify. Wait for my approval before the next one.

1. **Core:** data model, database, type engine, validation, history, clock, and
   merge code. Tests only, no UI.
2. **Basic app:** home, collection, item, manual add, locations, loans, and
   tags. It builds on all five platforms. GitHub Actions builds and tests each
   one from here on. Prove here that secure storage works in each unsigned or
   free-signed build.
3. **Data safety:** backups, trash, full export and import, CSV, and file
   merge.
4. **Type editor and built-in types.**
5. **Fast add:** barcode, lookup, user keys, batch mode, photo recognition, the
   duplicate warning, and "Do I have this?".
6. **Sets, checklist files, set downloads, wishlist, values, statistics, PDF,
   and web page export.**
7. **Sync:** the approved design first, then the code.
8. **Gallery:** the repository, the validation, the browser, and publishing.
9. **Finish:** desktop layout, accessibility, speed targets, security review,
   and documentation.
10. **Release 1.0:** the release files, the install guide, and a short privacy
    text.

From milestone 2, the app is usable at the end of each milestone. After I
approve a milestone, prepare a 0.x release. Publish it only when I ask.

## 15. Release

All downloads are on GitHub Releases. GitHub Actions makes them.

- **iOS:** an unsigned IPA. The user signs it with AltStore, SideStore, or
  Sideloadly. Prepare an entry for my existing SideStore source, as Asabunko
  does. The app must work with a free Apple ID. Do not use push, iCloud, app
  groups, app extensions, or an entitlement that needs a paid account. Say in
  the guide that a free signature expires after 7 days.
- **Android:** an APK that my own key signs. Obtainium must be able to install
  and update it. Never commit the key. Explain how I back it up, because
  updates need the same key. Before the release, read the current Google rules
  for developer verification and tell me the free options.
- **macOS:** an app without notarization. The guide explains how to open it.
- **Windows and Linux:** unsigned downloads. The guide explains the Windows
  warning.
- An update must keep the data on each platform. Test this.

## 16. v1 is complete when

- A new user goes from the first start to the first saved item in less than one
  minute.
- A person who does not write code makes a type with ten fields in less than
  five minutes and can submit it. Another person can install it from the
  gallery after I approve it.
- A Pokemon collector downloads a full set, marks the cards that they own, and
  sees which ones are missing.
- A collector of niche anime cards, with no online database, makes a type and a
  checklist. The app warns them before a duplicate. Another person installs the
  checklist and uses it.
- Each built-in type feels made for its hobby, with no type-specific code in
  the app.
- A phone and a computer sync on the same network. They survive days of
  separate edits and lose nothing.
- With no internet connection, the app works in full, apart from lookup, the
  gallery, and an online AI provider.
- A user can delete the app, install it again, and restore everything from a
  backup.
- The app builds, installs, and passes its automated run on all five platforms.
- Each test in section 13 passes, and you reported the section 12 numbers.
- Nothing in the project costs money to operate.

## 17. How to work

- Before you write code, reply with a short plan, the packages that you chose,
  and each question that can change the design. Then wait.
- List everything that only I can provide, and the milestone that needs it.
- Never create an account, create a public repository, push, or publish without
  my approval.
- If something here is contradictory or a bad idea, say so.
- Do not cut scope quietly. If you cannot do something in section 2 properly,
  stop and tell me.
- Do not leave placeholder screens, fake data, or unfinished code in something
  that you call complete.
- Never report that something works unless you ran it. Say exactly what you did
  not test.
- I have a Mac. I have no Windows or Linux machine. Test those two with GitHub
  Actions, and keep screenshots from the runs. Say in the README that nobody
  did a hands-on test on them.
- Flutter is not installed on the Mac. Ask me before you install it.
