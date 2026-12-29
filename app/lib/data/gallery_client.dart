import 'dart:convert';
import 'dart:io';

import 'package:kabinett_core/kabinett_core.dart';

import 'services.dart' show galleryRepository;

/// Reads the public gallery, and keeps a copy of its index.
class GalleryClient {
  GalleryClient(this.transport, this._copy);

  final LookupTransport transport;
  final File _copy;
  static const links = GalleryLinks(galleryRepository);

  /// The index from the last visit. It works offline.
  Future<GalleryIndex?> saved() async {
    try {
      return GalleryIndex.parse(await _copy.readAsString());
    } on Object {
      return null;
    }
  }

  Future<GalleryIndex> load() async {
    final text = utf8.decode(await _read(links.index, maxGalleryBytes));
    final index = GalleryIndex.parse(text);
    await _copy.writeAsString(text, flush: true);
    return index;
  }

  Future<List<int>> _read(Uri uri, int maxBytes) async {
    final response = await transport.send(
      LookupRequest(uri),
      maxBytes: maxBytes,
    );
    if (response.status == 404) {
      throw const LookupException(LookupProblem.notFound);
    }
    if (response.status != 200) {
      throw const LookupException(LookupProblem.offline);
    }
    return response.body;
  }

  /// Downloads a file and compares it with the index.
  Future<String> file(GalleryEntry entry) async {
    final data = await _read(links.raw(entry.path), entry.bytes + 1);
    entry.check(data);
    return utf8.decode(data);
  }

  /// Downloads a type or a checklist from a link that the user has.
  Future<String> fromLink(Uri uri) async =>
      utf8.decode(await _read(uri, maxChecklistBytes));
}
