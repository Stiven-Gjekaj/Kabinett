# Visual design

Kabinett has one design with two moods. Light mode is a museum label. Dark mode
is a cabinet of curiosities. The layout is the same in both.

## Principles

- **The item is the hero.** The photo is the largest thing on the screen. The
  design around it is quiet.
- **Everything has a label.** A title in serif, then facts in small plain text,
  as on a card in a museum.
- **One accent.** It marks progress, the selected thing, and the main action.
  Do not use it for decoration.
- **Empty is useful.** A missing item is a dashed slot with its number. The
  user can tap it.
- Do not imitate wood, brass, or paper with textures, gradients, or shadows.
  The colours give the mood.

## Colours

| Role | Light: museum label | Dark: cabinet |
|---|---|---|
| Background | `#FAF8F3` | `#1F2A24` |
| Surface | `#FFFFFF` | `#28352E` |
| Slot | `#EDE9DF` | `#2E3D34` |
| Text | `#1D1C1A` | `#F1E9D8` |
| Quiet text | `#6A665E` | `#B9B7A3` |
| Accent | `#B8391F` | `#D0A557` |
| Text on accent | `#FFFFFF` | `#2A2008` |
| Slot outline | `#8A8475` | `#7F8F83` |

The WCAG 2 contrast of each text and accent colour is 4.7 or more on the
background, the surface, and the slot. The slot outline has 3.0 or more. These
numbers come from a calculation, not from a screen.

Each collection can have its own colour. It shows only on the cover and on a
thin line at the top of the collection. Buttons keep the accent of the app.

## Type

- **Titles:** Newsreader, a serif font. The app bundles it.
- **All other text:** the font of the system. It follows the text size that the
  user selected.
- Use two weights only: regular and medium.
- Numbers in tables and in sets have the same width.

## Shape

- Corners: 4 for a slot and a photo, 8 for a button and a field, 12 for a
  sheet. A card has a thin line and no shadow.
- Space comes in steps of 4. The edge of a phone screen has 16.
- A touch target is 48 or more on a phone.

## Main parts

- **Slot:** owned shows the photo or a filled slot with a check mark. Missing
  shows a dashed outline. Colour is never the only sign.
- **Label:** title, one line of facts, and an optional badge from the type.
- **Progress:** a thin line and the text "42 of 60".
- **Answer:** the result of "Do I have this?" is one full-width bar with an
  icon and words.

## Layout

- **Phone:** one column, with a bottom bar for Home, Search, Add, and More.
- **Desktop:** a sidebar with the collections, then the list, then the details.
  The three parts stay visible together in a wide window.

## Motion

Motion is short, 200 ms or less, and shows where a thing went. Remove it when
the system asks for less motion.
