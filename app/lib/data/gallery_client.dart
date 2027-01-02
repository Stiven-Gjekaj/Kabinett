import 'dart:convert';
import 'dart:io';

import 'package:kabinett_core/kabinett_core.dart';

import 'services.dart' show galleryRepository;

/// Reads the public gallery, and keeps a copy of its index.
class GalleryClient {
  GalleryClient(this.transport, this._copy);

  final LookupTransport transport;
  final File _copy;
  static const _maxRedirects = 3;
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

  Future<List<int>> _read(Uri start, int maxBytes) async {
    var uri = start;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      // The transport also refuses each name that points to a private address.
      if (!uri.isScheme('https') ||
          hop > 0 && (uri.userInfo.isNotEmpty || !isPublicHostName(uri.host))) {
        throw LookupException(LookupProblem.refused, '$uri');
      }
      final response = await transport.send(
        LookupRequest(uri),
        maxBytes: maxBytes,
      );
      final status = response.status;
      if (status == 200) return response.body;
      final next = Uri.tryParse(response.headers['location'] ?? '');
      if (status >= 300 && status < 400 && next != null) {
        uri = uri.resolveUri(next);
        continue;
      }
      throw LookupException(switch (status) {
        404 => LookupProblem.notFound,
        429 || 503 => LookupProblem.busy,
        _ => LookupProblem.badAnswer,
      }, 'The answer was $status');
    }
    throw const LookupException(
      LookupProblem.badAnswer,
      'The link goes to too many other links',
    );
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
