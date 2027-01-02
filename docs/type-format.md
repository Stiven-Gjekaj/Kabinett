# The type format

A type tells the app which facts an item has. It is one JSON file. A checklist
is a second kind of file, and it lists the items of a set.

You do not need this guide to make a type. The editor in the app does the same
work without JSON. Read this guide to write a type by hand, to add an online
source, or to examine a file of another person.

A file is data. It cannot run code. The app refuses a file that has an entry
that this guide does not name, and it tells you the place of the problem.

## A small type

```json
{
  "formatVersion": 1,
  "id": "5b0f6f0e-2c1b-4a43-9d1c-0a7c8f3d2e11",
  "version": 1,
  "name": "Vintage cameras",
  "author": "Your name",
  "noun": { "one": "camera", "many": "cameras" },
  "thingFields": [
    { "key": "model", "label": "Model", "kind": "text", "required": true },
    { "key": "brand", "label": "Brand", "kind": "text" },
    { "key": "year", "label": "Made in", "kind": "date" }
  ],
  "copyFields": [
    { "key": "works", "label": "Works", "kind": "yes_no" }
  ],
  "conditions": ["Mint", "Good", "For parts"],
  "card": { "title": "model", "subtitle": "brand", "shape": "wide" },
  "carryOver": ["brand"],
  "identity": ["model", "brand"],
  "lookup": null
}
```

Check a file with the same code that the app uses:

```bash
cd packages/core && dart run bin/kabinett_check.dart files my-type.json
```

## Parts of a type

The largest file is 256 KB.

| Entry | Meaning |
|---|---|
| `formatVersion` | The version of this format. It is 1. |
| `id` | A UUID in small letters. Make a new one for a new type, and never change it. |
| `version` | A whole number. Add 1 for each change that you publish. |
| `name` | The name of the type, up to 60 characters. |
| `author` | Your name, up to 60 characters. Optional. |
| `icon` | One of the names below. The app shows a neutral icon for each other name. Optional. |
| `about` | What the type is for. Optional. |
| `notes` | What is new in this version. Optional. |
| `noun` | The words for one item and for many items. Optional. |
| `thingFields` | The facts that are the same for each copy, such as the title. There is one field or more, and up to 60. |
| `copyFields` | The facts of one copy, such as a signature. Up to 60. |
| `conditions` | The steps of the condition, with the best one first. Up to 40. |
| `card` | The fields on the card of an item. See below. |
| `carryOver` | The fields that keep their value when you add the next item. |
| `identity` | The item fields that find a duplicate. |
| `lookup` | The online sources. See below. Use `null` for none. |

The icons are `blocks`, `book`, `book-open`, `car`, `cards`, `clapperboard`,
`coins`, `dices`, `disc`, `gamepad`, `gem`, `mail`, `message-circle`,
`person`, `smile`, and `trophy`.

In `card`, `title` is necessary. `subtitle` and `badge` are optional. Each one
is the key of an item field. `shape` is `card`, `book`, `square`, or `wide`.

The app adds these facts to each copy, so do not make a field for them: the
condition, the price, the date, the location, the loan, the value, the photos,
the tags, and the notes.

## Fields

| Entry | Meaning |
|---|---|
| `key` | The name in the data. Use small letters, numbers, and `_`, and start with a letter. The limit is 40 characters. |
| `label` | The name on the screen, up to 60 characters. |
| `kind` | One of the kinds below. |
| `required` | `true` if the field must have a value. |
| `hidden` | `true` if the app must not show the field. It keeps the values. The app leaves a hidden field that nothing uses out of a file. |
| `help` | A short text below the field. |

Do not use a key two times, also not in the two lists.
Do not change a key after you publish the type. The values of the users belong
to the key.

| Kind | Value | More entries |
|---|---|---|
| `text` | One line | |
| `long_text` | Many lines | |
| `number` | A number | `unit`, `min`, `max` |
| `yes_no` | Yes or no | |
| `date` | `1999`, `1999-01`, or `1999-01-09` | |
| `choice` | One of a list | `options`, up to 300 |
| `multi_choice` | Some of a list | `options`, up to 300 |
| `link` | A web address | |
| `rating` | 1 to 5 | |
| `calculated` | The app calculates it | `formula`, `unit` |

A field with the key `barcode` or `isbn` gets the code when the user scans an
item. "Do I have this?" also searches these two keys.

### Formulas

A formula reads other fields by their key. It has numbers, text in double
quotes, brackets, and these signs: `+ - * / & < > <= >= == !=`. The sign `&`
joins text. The functions are:

- `if(test, yes, no)`
- `round(number, places)`
- `year(date)`

For example, `if(weight > 0, round(weight / 28.3495, 2), 0)`.
A formula has up to 500 characters. If a value is missing, the result can be
empty.

## An online source

`lookup` is one source, or a list of up to 3 sources. Before the first
request, the app shows the name of each host to the user.

Read the terms of a source before you use it. Many sources forbid a copy of
their data. [sources.md](sources.md) has the sources that the project
examined.

| Entry | Meaning |
|---|---|
| `source` | The name of the source |
| `site` | The address of its website |
| `credit` | The text that the app shows next to the data |
| `hosts` | Each host that the app can contact, up to 5. A host must be public. |
| `minIntervalMs` | The shortest time between two requests, 50 to 60000. It is 1000 if you leave it out. |
| `key` | A key that the user gets for free. It has `host`, `in` (`header` or `query`), `name`, and `guide` (a link to the instructions). Never put a key in a type. |
| `search` | The request for a text. It can use `{query}`. |
| `barcode` | The request for a code. It can use `{barcode}`. |
| `detail` | The request for more facts of one result. It can use `{id}`. |
| `sets` | The list of the sets. It can use `{page}`. |
| `setEntries` | The items of one set. It can use `{setId}`, `{setName}`, and `{page}`. |

`sets` and `setEntries` need each other, and the two need `id` and `name`.

### A request

| Entry | Meaning |
|---|---|
| `url` | The address. It starts with `https://`, and its host is in `hosts`. |
| `method` | `GET` or `POST` |
| `body` | The JSON of a `POST` request |
| `items` | The path of the list of results. Leave it out if the full response is the list. |
| `next` | The path of the address of the next page |
| `id`, `name`, `image` | The value rules for the result |
| `number`, `variant` | The value rules for the number and the variant of a set entry |
| `count` | The value rule for the number of items in a set |
| `fields` | A value rule for each field that the source can fill in |
| `variants` | Makes one entry for each variant of an item |

A path has names with a dot between them, such as `editions.0.title`. A number
selects one entry of a list, and `*` selects all.

A value rule is a path, or an object with these entries:

| Entry | Meaning |
|---|---|
| `path` | One path |
| `first` | Up to 5 paths. The first one with a value is used. |
| `const` | A value to use if no path gives one |
| `after` | Keeps only the text after this mark |
| `take` | Keeps only this number of characters or entries |
| `replace` | Changes a value to another one. `*` is each value that has no own entry. |
| `join` | The text between the entries of a list. It is `, ` if you leave it out. |
| `prefix`, `suffix` | Text before and after the value |

`variants` has one of these forms:

- `each` is the path of a list. Each entry in it is a variant. `where` keeps
  only the entries with the given values. In a value rule, `$each` starts a
  path in the entry.
- `flags` has the path of a yes/no value, and the name of the variant that it
  marks. In a value rule, `$flag` is that name.

The files in [app/assets/types](../app/assets/types) are full examples.
`books.json` has a search and a barcode. `pokemon.json` has sets and variants.

## Checklists

The largest file is 12 MB, with 20,000 entries.

```json
{
  "checklistVersion": 1,
  "id": "0d5fbd39-8d0a-4a52-8a7d-5b8a0a5b7f20",
  "version": 1,
  "name": "My Camera Company, 1950 to 1960",
  "author": "Your name",
  "typeId": "5b0f6f0e-2c1b-4a43-9d1c-0a7c8f3d2e11",
  "entries": [
    {
      "id": "7a1c8f0e-55c2-4c39-9a57-1b1f3c0f9a01",
      "label": "Model One",
      "number": "1",
      "values": { "year": "1951" }
    }
  ]
}
```

- `typeId` is the `id` of the type.
- An entry has an `id` and a `label`. `number`, `variant`, and `values` are
  optional.
- Keep the `id` of an entry in a new version. The app then keeps what the user
  marked.
- `source` names the online source of the entries. The app writes it. The
  gallery refuses such a checklist, because some sources forbid a second
  publication of their data.
- A checklist never tells what a person owns.
