# Lookup sources

These are the results of a check on 29 December 2026. The check read the
official pages of each source. It is not legal advice. Read the pages again
before a release, because terms change.

"Live test" means that one or two real requests gave a correct answer.

## Use in v1

| Type | Source | Key | Live test | Main rules |
|---|---|---|---|---|
| Pokemon | [TCGdex](https://tcgdex.dev/faq) | No | Yes: 221 sets, one full set, and the variants of 3 cards | The [database](https://github.com/tcgdex/cards-database) has the MIT license. Cache the responses. |
| Yu-Gi-Oh! | [YGOPRODeck](https://ygoprodeck.com/api-guide/) | No | Yes: 1,039 sets, and the cards of one set | Store all data on the device. Load each image one time only. The limit is 20 requests each second. |
| Magic | [Scryfall](https://scryfall.com/docs/api) | No | Yes: the first 175 of the 295 cards in a set | Send the app name in the User-Agent. Search has a limit of 2 requests each second. Do not put the data behind a payment. Do not republish it. Do not crop the artist or the copyright from an image. |
| One Piece | [OPTCG API](https://optcgapi.com/about/general) | No | Yes: 24 sets, and the cards of one set | English cards only. The site says that it is free for anyone. It gives no license. One person pays for it and collects the data from other websites. |
| Books, manga | [Open Library](https://openlibrary.org/developers/api) | No | Yes: one ISBN | Send requests only for a user action. The limit is 1 request each second for an app that gives no contact email. |
| Music | [MusicBrainz](https://musicbrainz.org/doc/About/Data_License) | No | No: the server was busy two times | The core data is CC0. The limit is 1 request each second. The User-Agent must hold a contact. |
| TV | [TVmaze](https://www.tvmaze.com/api) | No | Yes: one search | The license is CC BY-SA. Show the credit and a link. |
| Films, video games | [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing) | No | Yes: one search each | The data is CC0. It has few cover images and few barcodes. |

## Do not use

| Source | Reason |
|---|---|
| [TMDB](https://www.themoviedb.org/api-terms-of-use) | It forbids storage for more than 6 months. A collection keeps its data for years. It also forbids use in connection with an AI application, and Kabinett has optional AI. |
| [IGDB](https://api-docs.igdb.com/) | It uses the [Twitch agreement](https://legal.twitch.com/legal/developer-agreement/), which limits stored content to 24 hours. |
| [Discogs](https://support.discogs.com/hc/en-us/articles/360009334593-API-Terms-of-Use) | It forbids the display of content that is more than 6 hours old. It also says that some of the data is CC0, so the terms are not clear. |
| [AniList](https://docs.anilist.co/guide/terms-of-use) | It forbids use in a different anime or manga list service. |
| [Comic Vine](https://comicvine.gamespot.com/api/) | It forbids reproduction in a different form and asks people not to build a collection app from the data. |
| [Numista](https://en.numista.com/api/pricing.php) | It permits storage only for a private, personal project. It is not clear that this includes users of a public app. |

## Not confirmed

| Source | Reason |
|---|---|
| [Rebrickable](https://rebrickable.com/api/v3/docs/) (LEGO) | A bot check blocked the terms page. The API page says that the API has too much load and can refuse new apps. |
| [BoardGameGeek](https://boardgamegeek.com/wiki/page/XML_API_Terms_of_Use) (board games) | A bot check blocked the terms page. |
| [Grand Comics Database](https://docs.comics.org/wiki/API) (comics) | A bot check blocked the page. |

Sports cards, Funko Pop, Hot Wheels, stamps, figures, and rocks have no
confirmed source. These types use manual entry and shared checklists.

## Prices

TCGdex, YGOPRODeck, Scryfall, and OPTCG API returned prices in the live test.
Only the TCGdex and OPTCG API answers gave a date that a person can show next
to the price. The prices come from other
marketplaces, and this check did not read the terms of those marketplaces.
