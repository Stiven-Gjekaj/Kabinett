import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'checklist.dart';
import 'field.dart';
import 'ids.dart';
import 'lookup_def.dart';
import 'reader.dart';
import 'text.dart';
import 'type_def.dart';

const _maxResponse = 24 * 1024 * 1024;
const _maxPages = 200;
const _maxRedirects = 3;

/// The most characters of a name, an id, a number, or a variant.
const _maxText = 300;

enum LookupProblem {
  /// There is no network, or the source does not answer.
  offline,

  /// The source has nothing for this search.
  notFound,

  /// The source asks the app to wait.
  busy,

  /// The source needs a key, and the user has none.
  needsKey,

  /// The source refused the key.
  keyRefused,

  /// The answer is not correct.
  badAnswer,

  /// The address is not permitted.
  refused,
}

class LookupException implements Exception {
  const LookupException(this.problem, [this.detail = '']);

  final LookupProblem problem;
  final String detail;

  @override
  String toString() => detail.isEmpty ? problem.name : detail;
}

class LookupRequest {
  const LookupRequest(this.uri, {this.body, this.headers = const {}});

  final Uri uri;
  final String? body;
  final Map<String, String> headers;
}

class LookupResponse {
  const LookupResponse(this.status, this.body, {this.headers = const {}});

  final int status;
  final Uint8List body;
  final Map<String, String> headers;
}

/// Sends one request. A test gives a saved response in place of the network.
abstract interface class LookupTransport {
  Future<LookupResponse> send(LookupRequest request, {int maxBytes});
}

/// Tells if an address is on the public internet.
bool isPublicAddress(InternetAddress address) {
  var bytes = address.rawAddress;
  if (bytes.length == 16) {
    final isMapped =
        bytes.take(10).every((b) => b == 0) &&
        bytes[10] == 0xff &&
        bytes[11] == 0xff;
    final isTranslated =
        bytes[0] == 0 &&
        bytes[1] == 0x64 &&
        bytes[2] == 0xff &&
        bytes[3] == 0x9b;
    if (isMapped || isTranslated) {
      bytes = Uint8List.fromList(bytes.sublist(12));
    } else {
      // Only 2000::/3 is public. 2002::/16 can hide a local IPv4 address, and
      // 2001:0::/32 can do the same.
      if (bytes[0] & 0xe0 != 0x20) return false;
      if (bytes[0] == 0x20 && bytes[1] == 0x02) return false;
      if (bytes[0] == 0x20 && bytes[1] == 0x01) {
        if (bytes[2] == 0 && bytes[3] == 0) return false;
        if (bytes[2] == 0x0d && bytes[3] == 0xb8) return false;
      }
      return true;
    }
  }
  final [a, b, c, _] = bytes;
  if (a == 0 || a == 10 || a == 127 || a >= 224) return false;
  if (a == 100 && b >= 64 && b < 128) return false;
  if (a == 169 && b == 254) return false;
  if (a == 172 && b >= 16 && b < 32) return false;
  if (a == 192 && b == 168) return false;
  if (a == 192 && b == 0 && (c == 0 || c == 2)) return false;
  if (a == 198 && (b == 18 || b == 19)) return false;
  if (a == 198 && b == 51 && c == 100) return false;
  if (a == 203 && b == 0 && c == 113) return false;
  return true;
}

/// The network. It uses HTTPS only and refuses each private address.
///
/// The check uses the address that the connection really goes to. A public
/// name that points into the home network does not get through.
class HttpTransport implements LookupTransport {
  HttpTransport({required this.userAgent}) {
    _client
      ..connectionTimeout = const Duration(seconds: 15)
      ..idleTimeout = const Duration(seconds: 10)
      ..userAgent = userAgent
      ..findProxy = ((_) => 'DIRECT')
      ..connectionFactory = _connect;
  }

  final String userAgent;
  final _client = HttpClient();

  static Future<ConnectionTask<Socket>> _connect(
    Uri uri,
    String? proxyHost,
    int? proxyPort,
  ) async {
    if (!uri.isScheme('https')) {
      throw const LookupException(LookupProblem.refused);
    }
    final found = await InternetAddress.lookup(uri.host);
    if (found.isEmpty || !found.every(isPublicAddress)) {
      throw const LookupException(
        LookupProblem.refused,
        'This name points to a private address',
      );
    }
    // IPv4 first, because a home network can have an IPv6 that does not work.
    found.sort(
      (a, b) => a.type == b.type
          ? 0
          : a.type.name == 'IPv4'
          ? -1
          : 1,
    );
    return SecureSocket.startConnect(found.first, uri.port);
  }

  @override
  Future<LookupResponse> send(
    LookupRequest request, {
    int maxBytes = _maxResponse,
  }) async {
    try {
      return await _send(
        request,
        maxBytes,
      ).timeout(const Duration(seconds: 60));
    } on LookupException {
      rethrow;
    } on TimeoutException {
      throw const LookupException(LookupProblem.offline);
    } on TlsException {
      throw const LookupException(
        LookupProblem.refused,
        'The certificate of the source is not correct',
      );
    } on IOException {
      throw const LookupException(LookupProblem.offline);
    }
  }

  Future<LookupResponse> _send(LookupRequest request, int maxBytes) async {
    if (!request.uri.isScheme('https')) {
      throw const LookupException(LookupProblem.refused);
    }
    final open = await _client.openUrl(
      request.body == null ? 'GET' : 'POST',
      request.uri,
    );
    open
      ..followRedirects = false
      ..headers.set(
        HttpHeaders.acceptHeader,
        'application/json, image/*;q=0.8',
      );
    request.headers.forEach(open.headers.set);
    if (request.body != null) {
      open.headers.contentType = ContentType.json;
      open.add(utf8.encode(request.body!));
    }
    final response = await open.close();
    final out = BytesBuilder(copy: false);
    await for (final part in response.timeout(const Duration(seconds: 20))) {
      if (out.length + part.length > maxBytes) {
        throw const LookupException(
          LookupProblem.badAnswer,
          'The answer is too large',
        );
      }
      out.add(part);
    }
    return LookupResponse(
      response.statusCode,
      out.takeBytes(),
      headers: {
        for (final name in const ['location', 'retry-after', 'etag'])
          name: ?response.headers.value(name),
      },
    );
  }

  void close() => _client.close(force: true);
}

/// Gives the key of the user for a host. The app keeps it in secure storage.
typedef KeyOf = Future<String?> Function(String host);

/// One suggestion of a source. The user confirms it before the app saves it.
class LookupResult {
  const LookupResult({
    required this.id,
    required this.name,
    this.number,
    this.variant,
    this.image,
    this.values = const {},
  });

  final String id;
  final String name;
  final String? number;
  final String? variant;

  /// The address of a picture. Its host is in the list of the type.
  final Uri? image;
  final Map<String, Object?> values;
}

class LookupSet {
  const LookupSet(this.id, this.name, this.count);
  final String id;
  final String name;
  final int? count;
}

/// Reads the sources that types describe.
class LookupClient {
  LookupClient(
    this.transport, {
    KeyOf? keyOf,
    Future<void> Function(Duration)? wait,
    DateTime Function()? now,
  }) : _keyOf = keyOf ?? ((_) async => null),
       _wait = wait ?? Future<void>.delayed,
       _now = now ?? DateTime.now;

  final LookupTransport transport;
  final KeyOf _keyOf;
  final Future<void> Function(Duration) _wait;
  final DateTime Function() _now;
  final _next = <String, DateTime>{};

  /// Searches by text. [from] is one of the sources of the type. Without it,
  /// the first source that can search answers.
  Future<List<LookupResult>> search(
    TypeDef type,
    String text, {
    LookupDef? from,
  }) {
    final lookup =
        from ?? type.lookups.where((l) => l.search != null).firstOrNull;
    // A quotation mark can end a text in the request of a source.
    final plain = text.replaceAll(RegExp(r'["\\\x00-\x1f]'), ' ').trim();
    return _results(type, lookup, lookup?.search, {'query': plain});
  }

  Future<List<LookupResult>> barcode(
    TypeDef type,
    String code, {
    LookupDef? from,
  }) {
    final lookup =
        from ?? type.lookups.where((l) => l.barcode != null).firstOrNull;
    final digits = code.replaceAll(RegExp('[^0-9A-Za-z]'), '');
    return _results(type, lookup, lookup?.barcode, {'barcode': digits});
  }

  /// Reads the full data of a search result, if the source has more.
  Future<LookupResult> detail(
    TypeDef type,
    LookupResult result, {
    required LookupDef from,
  }) async {
    final request = from.detail;
    if (request == null) return result;
    final found = await _results(type, from, request, {'id': result.id});
    final same = found.where((each) => each.variant == result.variant);
    final full = same.firstOrNull ?? found.first;
    return LookupResult(
      id: result.id,
      name: full.name.isEmpty ? result.name : full.name,
      number: full.number ?? result.number,
      variant: full.variant ?? result.variant,
      image: full.image ?? result.image,
      values: {...result.values, ...full.values},
    );
  }

  Future<List<LookupResult>> _results(
    TypeDef type,
    LookupDef? lookup,
    RequestDef? request,
    Map<String, String> slots,
  ) async {
    if (lookup == null || request == null || slots.values.first.isEmpty) {
      throw const LookupException(LookupProblem.notFound);
    }
    final out = <LookupResult>[];
    final json = await _fetch(lookup, _uri(request, slots), request, slots);
    for (final item in _items(json, request)) {
      out.addAll(_read(type, lookup, request, item, slots));
      if (out.length >= 300) break;
    }
    if (out.isEmpty) throw const LookupException(LookupProblem.notFound);
    return out;
  }

  Future<List<LookupSet>> sets(TypeDef type, {void Function(int)? onPage}) =>
      _pages(type.setSource, type.setSource?.sets, const {}, onPage, (
        item,
        request,
      ) {
        final id = _text(request.id, item);
        final name = _text(request.name, item);
        if (id == null || name == null) return const [];
        return [
          LookupSet(id, name, int.tryParse(_text(request.count, item) ?? '')),
        ];
      });

  /// Downloads a full set as a checklist.
  ///
  /// The ids come from the source, so a new download of the same set is a
  /// newer version of the same checklist.
  Future<Checklist> checklist(
    TypeDef type,
    LookupSet set, {
    int version = 1,
    void Function(int count)? onPage,
  }) async {
    final lookup = type.setSource!;
    final slots = {'setId': set.id, 'setName': set.name};
    final results = await _pages(
      lookup,
      lookup.setEntries,
      slots,
      onPage,
      (item, request) => _read(type, lookup, request, item, slots),
    );
    if (results.isEmpty) throw const LookupException(LookupProblem.notFound);
    final entries = <String, ChecklistEntry>{};
    for (final result in results) {
      final id = derivedId([
        'lookup', type.id, lookup.source, set.id, result.id, //
        result.variant ?? '',
      ]);
      entries[id] = ChecklistEntry(
        id: id,
        label: _cut(result.name, 300),
        number: result.number == null ? null : _cut(result.number!, 40),
        variant: result.variant == null ? null : _cut(result.variant!, 100),
        values: result.values,
      );
    }
    return Checklist(
      id: derivedId(['lookup', type.id, lookup.source, set.id]),
      version: version,
      name: _cut(set.name, 200),
      typeId: type.id,
      source: lookup.source,
      entries: _sorted(entries.values),
    );
  }

  static List<ChecklistEntry> _sorted(Iterable<ChecklistEntry> entries) {
    final digits = RegExp(r'\d+');
    (String, int, String) key(ChecklistEntry entry) {
      final number = entry.number ?? '';
      final match = digits.allMatches(number).lastOrNull;
      if (match == null) return (number, 0, '');
      return (
        number.substring(0, match.start),
        int.tryParse(match[0]!) ?? 0,
        number.substring(match.end),
      );
    }

    final keyed = [for (final (i, e) in entries.indexed) (key(e), i, e)];
    keyed.sort((a, b) {
      final (ka, kb) = (a.$1, b.$1);
      var order = ka.$1.compareTo(kb.$1);
      if (order == 0) order = ka.$2.compareTo(kb.$2);
      if (order == 0) order = ka.$3.compareTo(kb.$3);
      return order != 0 ? order : a.$2.compareTo(b.$2);
    });
    return [for (final each in keyed) each.$3];
  }

  Future<List<T>> _pages<T>(
    LookupDef? lookup,
    RequestDef? request,
    Map<String, String> slots,
    void Function(int count)? onPage,
    List<T> Function(Object? item, RequestDef request) read,
  ) async {
    if (lookup == null || request == null) {
      throw const LookupException(LookupProblem.notFound);
    }
    final out = <T>[];
    Uri? uri;
    final seen = <String>{};
    for (var page = 1; ; page++) {
      if (page > _maxPages) {
        // A part of a set looks like a full set, so it is not an answer.
        throw const LookupException(
          LookupProblem.badAnswer,
          'The set has too many pages',
        );
      }
      final values = {...slots, 'page': '$page'};
      uri ??= _uri(request, values);
      Object? json;
      try {
        json = await _fetch(lookup, uri, request, values);
      } on LookupException catch (error) {
        // Some sources answer "not found" after the last page.
        if (page > 1 && error.problem == LookupProblem.notFound) break;
        rethrow;
      }
      final before = out.length;
      for (final item in _items(json, request)) {
        out.addAll(read(item, request));
      }
      if (out.length > maxChecklistEntries) {
        throw const LookupException(
          LookupProblem.badAnswer,
          'The set has too many entries',
        );
      }
      onPage?.call(out.length);
      if (request.next != null) {
        final next = _at(json, request.next!);
        if (next is! String || next.isEmpty || !seen.add(next)) break;
        uri = Uri.tryParse(next);
        if (uri == null) break;
      } else if (_countsPages(request)) {
        if (out.length == before) break;
        uri = null;
      } else {
        break;
      }
    }
    return out;
  }

  static bool _countsPages(RequestDef request) =>
      request.countsPages || jsonEncode(request.body).contains('{page}');

  // -------------------------------------------------------------------------
  // Requests
  // -------------------------------------------------------------------------

  static final _slot = RegExp(r'\{([a-zA-Z]+)\}');

  static Uri _uri(RequestDef request, Map<String, String> slots) => Uri.parse(
    request.url.replaceAllMapped(
      _slot,
      (match) => Uri.encodeComponent(slots[match[1]] ?? ''),
    ),
  );

  static Object? _fill(Object? json, Map<String, String> slots) =>
      switch (json) {
        final String text => text.replaceAllMapped(
          _slot,
          // The text can be inside a quoted text of GraphQL.
          (match) {
            final value = jsonEncode(slots[match[1]] ?? '');
            return value.substring(1, value.length - 1);
          },
        ),
        final List<Object?> list => [for (final e in list) _fill(e, slots)],
        final Map<String, Object?> map => {
          for (final e in map.entries) e.key: _fill(e.value, slots),
        },
        _ => json,
      };

  Future<Object?> _fetch(
    LookupDef lookup,
    Uri uri,
    RequestDef request,
    Map<String, String> slots,
  ) async {
    final body = request.body == null
        ? (request.post ? '' : null)
        : jsonEncode(_fill(request.body, slots));
    final response = await _get(lookup, uri, body: body);
    try {
      return decodeUntrusted(
        utf8.decode(response.body, allowMalformed: true),
        maxBytes: _maxResponse,
        maxDepth: 40,
      );
    } on InvalidFileException {
      throw const LookupException(LookupProblem.badAnswer);
    }
  }

  /// Loads a picture of a result.
  Future<Uint8List> picture(LookupDef lookup, Uri uri) async {
    if (!uri.isScheme('https') || !lookup.hosts.contains(uri.host)) {
      throw const LookupException(LookupProblem.refused);
    }
    return (await _get(lookup, uri, maxBytes: 10 * 1024 * 1024)).body;
  }

  Future<LookupResponse> _get(
    LookupDef lookup,
    Uri start, {
    String? body,
    int maxBytes = _maxResponse,
  }) async {
    var uri = start;
    for (var hop = 0; hop <= _maxRedirects; hop++) {
      if (!uri.isScheme('https') ||
          uri.hasPort && uri.port != 443 ||
          uri.userInfo.isNotEmpty ||
          !isPublicHostName(uri.host) ||
          !lookup.hosts.contains(uri.host)) {
        throw LookupException(
          LookupProblem.refused,
          'The type does not list the host ${uri.host}',
        );
      }
      final headers = <String, String>{};
      var target = uri;
      final key = lookup.key;
      // The key goes to its own host only, also after a redirect.
      if (key != null && uri.host == key.host) {
        final secret = await _keyOf(key.host);
        if (secret == null || secret.isEmpty) {
          throw const LookupException(LookupProblem.needsKey);
        }
        if (key.inHeader) {
          headers[key.name] = secret;
        } else {
          target = uri.replace(
            queryParameters: {...uri.queryParametersAll, key.name: secret},
          );
        }
      }
      await _pause(uri.host, lookup.minIntervalMs);
      final response = await transport.send(
        LookupRequest(target, body: body, headers: headers),
        maxBytes: maxBytes,
      );
      final location = response.headers['location'];
      if (response.status >= 300 && response.status < 400 && location != null) {
        final next = Uri.tryParse(location);
        if (next == null) break;
        uri = uri.resolveUri(next);
        continue;
      }
      _check(lookup, response);
      return response;
    }
    throw const LookupException(LookupProblem.badAnswer);
  }

  void _check(LookupDef lookup, LookupResponse response) {
    final status = response.status;
    if (status >= 200 && status < 300) return;
    if (status == 401 || status == 403) {
      throw LookupException(
        lookup.key == null ? LookupProblem.badAnswer : LookupProblem.keyRefused,
        'The source answered $status',
      );
    }
    // YGOPRODeck answers 400 when a search finds nothing.
    if (status == 404 || status == 400) {
      throw const LookupException(LookupProblem.notFound);
    }
    if (status == 429 || status == 503) {
      throw const LookupException(LookupProblem.busy);
    }
    throw LookupException(
      LookupProblem.badAnswer,
      'The source answered $status',
    );
  }

  /// Keeps the time between two requests that the source asks for.
  Future<void> _pause(String host, int interval) async {
    final now = _now();
    final free = _next[host] ?? now;
    final start = free.isAfter(now) ? free : now;
    _next[host] = start.add(Duration(milliseconds: interval));
    if (start.isAfter(now)) await _wait(start.difference(now));
  }

  // -------------------------------------------------------------------------
  // Responses
  // -------------------------------------------------------------------------

  static Iterable<Object?> _items(Object? json, RequestDef request) {
    final found = request.items.isEmpty ? json : _at(json, request.items);
    return switch (found) {
      null => const [],
      final List<Object?> list => list,
      _ => [found],
    };
  }

  /// Follows a path. A star takes each entry of a list.
  static Object? _at(Object? json, String path, [Map<String, Object?>? extra]) {
    var at = <Object?>[json];
    var many = false;
    for (final (i, part) in path.split('.').indexed) {
      if (i == 0 && part.startsWith(r'$')) {
        at = [extra?[part.substring(1)]];
        continue;
      }
      final next = <Object?>[];
      for (final each in at) {
        if (part == '*') {
          many = true;
          if (each is List<Object?>) next.addAll(each);
          if (each is Map<String, Object?>) next.addAll(each.values);
        } else if (each is Map<String, Object?>) {
          next.add(each[part]);
        } else if (each is List<Object?>) {
          final index = int.tryParse(part);
          if (index != null && index >= 0 && index < each.length) {
            next.add(each[index]);
          }
        }
      }
      at = next;
    }
    if (many) return at.nonNulls.toList();
    return at.firstOrNull;
  }

  static Object? _value(
    ValueRule? rule,
    Object? item, [
    Map<String, Object?>? extra,
  ]) {
    if (rule == null) return null;
    Object? value = rule.constant;
    for (final path in rule.paths) {
      var found = _at(item, path, extra);
      if (rule.after case final String mark when found is String) {
        final at = found.indexOf(mark);
        found = at < 0 ? null : found.substring(at + mark.length);
      }
      if (found == null || found == '' || found is Map) continue;
      if (found is List && found.isEmpty) continue;
      value = found;
      break;
    }
    if (value == null) return null;
    String change(Object? each) {
      final text = displayTextOf(each);
      return rule.replace[text] ?? rule.replace['*'] ?? text;
    }

    if (value is List<Object?>) {
      final entries = [
        for (final each in value.take(rule.take ?? value.length))
          if (each is! Map && each is! List) change(each),
      ].where((text) => text.isNotEmpty);
      if (entries.isEmpty) return null;
      return '${rule.prefix}${entries.toSet().join(rule.join)}${rule.suffix}';
    }
    final plain =
        rule.replace.isEmpty &&
        rule.prefix.isEmpty &&
        rule.suffix.isEmpty &&
        rule.take == null;
    if (plain) return value;
    var text = change(value);
    if (text.isEmpty) return null;
    if (rule.take case final int most when text.length > most) {
      text = text.substring(0, most);
    }
    return '${rule.prefix}$text${rule.suffix}';
  }

  /// The text of a value in the way that JSON writes it.
  static String displayTextOf(Object? value) =>
      value is bool ? '$value' : displayText(value);

  static String? _text(
    ValueRule? rule,
    Object? item, [
    Map<String, Object?>? extra,
  ]) {
    final value = _value(rule, item, extra);
    if (value == null) return null;
    final text = displayTextOf(value).trim();
    return text.isEmpty ? null : text;
  }

  static List<LookupResult> _read(
    TypeDef type,
    LookupDef lookup,
    RequestDef request,
    Object? item,
    Map<String, String> slots,
  ) {
    final rule = request.variants;
    if (rule == null) return [?_one(type, lookup, request, item, const {})];
    final out = <LookupResult>[];
    if (rule.each != null) {
      final list = _at(item, rule.each!);
      if (list is List<Object?>) {
        final wanted = {
          for (final MapEntry(:key, :value) in rule.where.entries)
            key: value.replaceAllMapped(_slot, (m) => slots[m[1]] ?? ''),
        };
        for (final each in list) {
          final fits = wanted.entries.every(
            (entry) => displayTextOf(_at(each, entry.key)) == entry.value,
          );
          if (!fits) continue;
          final one = _one(type, lookup, request, item, {'each': each});
          if (one != null) out.add(one);
        }
      }
    }
    for (final MapEntry(:key, :value) in rule.flags.entries) {
      if (_at(item, key) != true) continue;
      final one = _one(type, lookup, request, item, {'flag': value});
      if (one != null) out.add(one);
    }
    // An item without its variants is still an item.
    if (out.isEmpty && rule.where.isEmpty) {
      final one = _one(type, lookup, request, item, const {});
      if (one != null) out.add(one);
    }
    return out;
  }

  static LookupResult? _one(
    TypeDef type,
    LookupDef lookup,
    RequestDef request,
    Object? item,
    Map<String, Object?> extra,
  ) {
    final values = <String, Object?>{};
    for (final MapEntry(:key, value: rule) in request.fields.entries) {
      final field = type.thingField(key);
      final raw = _value(rule, item, extra);
      if (field == null || raw == null || raw is Map) continue;
      final fits = field.convert(_shorten(field, raw));
      if (fits != null && fits != '') values[key] = fits;
    }
    final title = values[type.title];
    final name =
        _text(request.name, item, extra) ??
        (title == null ? null : displayText(title));
    if (name == null) return null;
    final image = Uri.tryParse(_text(request.image, item, extra) ?? '');
    final isSafe =
        image != null &&
        image.isScheme('https') &&
        lookup.hosts.contains(image.host);
    return LookupResult(
      id: _short(_text(request.id, item, extra)) ?? _cut(name, _maxText),
      name: _cut(name, _maxText),
      number: _short(_text(request.number, item, extra)),
      variant: _short(_text(request.variant, item, extra)),
      image: isSafe ? image : null,
      values: values,
    );
  }

  static Object _shorten(FieldDef field, Object raw) {
    if (raw is! String) return raw;
    final limit = field.kind == FieldKind.longText ? maxLongText : maxValueText;
    return _cut(raw, limit);
  }

  static String? _short(String? text) =>
      text == null ? null : _cut(text, _maxText);

  static String _cut(String text, int limit) =>
      text.length > limit ? text.substring(0, limit) : text;
}
