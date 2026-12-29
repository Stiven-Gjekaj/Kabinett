import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:kabinett_core/kabinett_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'support.dart';

void main() {
  late Store store;
  late Library library;
  late String collection;
  late Directory folder;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('kabinett');
    store = await openStore();
    library = Library(store);
    collection = await library.addCollection(cardType(), 'Cards');
  });
  tearDown(() async {
    await store.close();
    folder.deleteSync(recursive: true);
  });

  Future<String> card(String name, {int copies = 1, String? variant}) =>
      library.addThing(
        collection,
        {'name': name, 'variant': ?variant},
        copies: copies,
        wanted: copies == 0,
      );
  Future<String> copyOf(String thing) async =>
      (await library.copiesOf(thing)).first.id;

  group('Statistics', () {
    test('An empty app has zero for each number', () async {
      final totals = await store.db.totals();
      expect(totals.things + totals.copies + totals.lent, 0);
      expect(totals.paid, isEmpty);
      expect(await store.db.valueOverTime(), isEmpty);
    });

    test('The totals count each group and each currency', () async {
      final a = await copyOf(await card('A', copies: 2));
      final b = await copyOf(await card('B'));
      await card('C', copies: 0);
      await library.editCopy(a, {'paid': const Money(500, 'EUR').toJson()});
      await library.editCopy(b, {'paid': const Money(900, 'USD').toJson()});
      await library.addValue(a, const Money(100, 'EUR'), date: '2026-01-01');
      await library.addValue(a, const Money(700, 'EUR'), date: '2026-03-01');
      await library.addValue(a, const Money(300, 'EUR'), date: '2026-02-01');
      await library.lend(b, borrower: 'Someone', date: '2026-01-01');
      final totals = await store.db.totals(collection);
      expect(totals.things, 2);
      expect(totals.copies, 3);
      expect(totals.wanted, 1);
      expect(totals.duplicates, 1);
      expect(totals.lent, 1);
      expect(totals.paid, const [Money(900, 'USD'), Money(500, 'EUR')]);
      expect(totals.value, const [Money(700, 'EUR')]);
      expect(totals.valued, 1);

      // An item in the trash does not count.
      await store.write([Edit.delete(RecordKind.collection, collection)]);
      expect((await store.db.totals()).copies, 0);
    });

    test('The value over time keeps the last value of each copy', () async {
      final a = await copyOf(await card('A'));
      final b = await copyOf(await card('B'));
      await library.addValue(a, const Money(100, 'EUR'), date: '2026-01-01');
      await library.addValue(b, const Money(50, 'EUR'), date: '2026-02-01');
      await library.addValue(a, const Money(300, 'EUR'), date: '2026-03-01');
      await library.addValue(b, const Money(60, 'USD'), date: '2026-04-01');
      final lines = await store.db.valueOverTime(collection);
      expect(lines['EUR']!.map((point) => (point.date, point.minor)), [
        ('2026-01-01', 100),
        ('2026-02-01', 150),
        ('2026-03-01', 350),
        ('2026-04-01', 300),
      ]);
      expect(lines['USD']!.single.minor, 60);
    });

    test('A breakdown counts the owned things for each value', () async {
      await card('A', variant: 'Holo');
      await card('B', variant: 'Holo', copies: 2);
      await card('C', variant: 'Normal');
      await card('D');
      await card('E', variant: 'Normal', copies: 0);
      final field = cardType().thingField('variant')!;
      expect(await store.db.breakdown(collection, field), [
        ('Holo', 2),
        ('', 1),
        ('Normal', 1),
      ]);
    });
  });

  group('Reports', () {
    late String thing;

    setUp(() async {
      thing = await card('<script>Šárka 日本</script>', variant: 'Holo');
      final copy = await copyOf(thing);
      final place = await library.addLocation('Secret shelf');
      await library.editCopy(copy, {
        'condition': 'Mint',
        'paid': const Money(12345, 'EUR').toJson(),
        'acquired': '2026-01-02',
        'location': place,
        'notes': 'Private note',
      });
      await library.addValue(copy, const Money(777, 'EUR'), date: '2026-02-01');
      await library.lend(copy, borrower: 'Borrower X', date: '2026-01-01');
      final photos = PhotoFolder(folder);
      final hash = await photos.add(
        img.encodePng(img.Image(width: 60, height: 90)),
      );
      await library.addPhoto(copy, RecordKind.copy, hash);
    });

    Future<String> page(PageOptions options) async {
      final file = File(p.join(folder.path, 'page.html'));
      await writeWebPage(
        output: file,
        title: 'A & B',
        subtitle: '1 item',
        items: await reportItems(library, [thing], options),
        photoRoot: folder.path,
      );
      return file.readAsStringSync();
    }

    const secrets = [
      '123.45', '7.77', '2026-01-02', 'Secret shelf', 'Private note', //
      'Borrower X',
    ];

    test('A web page leaves the private facts out', () async {
      final text = await page(const PageOptions());
      for (final secret in secrets) {
        expect(text, isNot(contains(secret)), reason: secret);
      }
      expect(text, contains('Holo'));
      expect(text, contains('Mint'));
      expect(text, contains('data:image/jpeg;base64,'));
    });

    test('A web page has no script and no address', () async {
      final text = await page(
        const PageOptions(
          prices: true,
          locations: true,
          loans: true,
          notes: true,
        ),
      );
      for (final secret in secrets) {
        expect(text, contains(secret), reason: secret);
      }
      expect(text, isNot(contains('<script')));
      expect(text, contains('&lt;script&gt;'));
      expect(text, isNot(contains('http:')));
      expect(text, isNot(contains('https:')));
    });

    test('The PDF report opens and has a page', () async {
      final fonts = p.join('..', '..', 'app', 'assets', 'fonts');
      Uint8List font(String name) =>
          File(p.join(fonts, name)).readAsBytesSync();
      final file = File(p.join(folder.path, 'report.pdf'));
      await writePdf(
        output: file,
        title: 'Insurance',
        date: '2026-12-29',
        items: await reportItems(library, [
          thing,
        ], const PageOptions(prices: true, locations: true, notes: true)),
        photoRoot: folder.path,
        font: font('NotoSans-Regular.ttf'),
        titleFont: font('Newsreader.ttf'),
        fallback: [font('DroidSansFallback.ttf')],
      );
      final bytes = file.readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final keep = Platform.environment['KEEP_REPORT'];
      if (keep != null) file.copySync(keep);
    });

    test('The text of a wishlist has one line for each item', () async {
      final items = await reportItems(library, [thing], const PageOptions());
      expect(wishlistText('Wishlist', items).split('\n'), hasLength(2));
    });
  });
}
