import 'field.dart';
import 'reader.dart';

final _hostPattern = RegExp(
  r'^(?=.{4,253}$)[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'
  r'(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)*\.[a-z]{2,24}$',
);
final _slot = RegExp(r'\{([a-zA-Z]+)\}');
final _pathPattern = RegExp(r'^[A-Za-z0-9_$*-]+(\.[A-Za-z0-9_$*-]+){0,9}$');

/// Private names that a public host never uses.
const _localEndings = ['local', 'localhost', 'internal', 'lan', 'home', 'corp'];

/// Tells if [host] is a public host name. An IP address is not one.
bool isPublicHostName(String host) =>
    _hostPattern.hasMatch(host) &&
    !_localEndings.contains(host.split('.').last);

/// The names that a request template can fill in.
const _slots = {'query', 'barcode', 'id', 'setId', 'setName', 'page'};

/// A value that comes out of a response.
class ValueRule {
  const ValueRule({
    this.paths = const [],
    this.constant,
    this.replace = const {},
    this.join = ', ',
    this.prefix = '',
    this.suffix = '',
    this.take,
    this.after,
  });

  factory ValueRule.fromJson(Object? json, String path) {
    if (json is String) return ValueRule(paths: [_checkPath(json, path)]);
    final reader = ObjectReader(json, path);
    final constant = reader.optionalText('const');
    final paths = reader.has('path')
        ? [reader.text('path')]
        : reader.texts('first', max: 5);
    for (final each in paths) {
      _checkPath(each, path);
    }
    if (paths.isEmpty && constant == null) {
      reader.fail('path', 'This is missing');
    }
    final replace = <String, String>{};
    final rawReplace = reader.raw('replace');
    if (rawReplace != null) {
      final inner = ObjectReader(rawReplace, reader.at('replace'));
      if (inner.keys.length > maxOptions) {
        reader.fail('replace', 'This has too many entries');
      }
      for (final key in inner.keys) {
        replace[key] = inner.text(key, required: false);
      }
    }
    final rule = ValueRule(
      paths: paths,
      constant: constant,
      replace: replace,
      join: reader.optionalText('join', max: 10) ?? ', ',
      prefix: reader.optionalText('prefix') ?? '',
      suffix: reader.optionalText('suffix') ?? '',
      take: reader.has('take')
          ? reader.integer('take', min: 1, max: 1000)
          : null,
      after: reader.optionalText('after', max: 10),
    );
    reader.finish();
    return rule;
  }

  static String _checkPath(String text, String path) {
    if (!_pathPattern.hasMatch(text)) {
      throw InvalidFileException('"$text" is not a correct path', path: path);
    }
    return text;
  }

  /// The rule uses the first path that gives a value.
  final List<String> paths;
  final String? constant;
  final Map<String, String> replace;
  final String join;
  final String prefix;
  final String suffix;

  /// The largest number of characters or list entries to keep.
  final int? take;

  /// Keeps only the text after this mark. Without the mark there is no value.
  final String? after;

  Object toJson() {
    final simple =
        paths.length == 1 &&
        constant == null &&
        replace.isEmpty &&
        join == ', ' &&
        prefix.isEmpty &&
        suffix.isEmpty &&
        take == null &&
        after == null;
    if (simple) return paths.single;
    return {
      if (paths.length == 1) 'path': paths.single,
      if (paths.length > 1) 'first': paths,
      if (constant != null) 'const': constant,
      if (replace.isNotEmpty) 'replace': replace,
      if (join != ', ') 'join': join,
      if (prefix.isNotEmpty) 'prefix': prefix,
      if (suffix.isNotEmpty) 'suffix': suffix,
      if (take != null) 'take': take,
      if (after != null) 'after': after,
    };
  }
}

/// How one item of a response gives an entry for each of its variants.
class VariantRule {
  const VariantRule({this.each, this.where = const {}, this.flags = const {}});

  factory VariantRule.fromJson(Object? json, String path) {
    final reader = ObjectReader(json, path);
    final each = reader.optionalText('each');
    if (each != null) ValueRule._checkPath(each, reader.at('each'));
    Map<String, String> pairs(String key) {
      final raw = reader.raw(key);
      if (raw == null) return const {};
      final inner = ObjectReader(raw, reader.at(key));
      if (inner.keys.length > 40) reader.fail(key, 'This has too many entries');
      return {
        for (final name in inner.keys)
          ValueRule._checkPath(name, inner.path): inner.text(name),
      };
    }

    final rule = VariantRule(
      each: each,
      where: pairs('where'),
      flags: pairs('flags'),
    );
    if ((each == null) == rule.flags.isEmpty) {
      reader.fail('each', 'Use "each" or "flags", and not the two together');
    }
    reader.finish();
    return rule;
  }

  /// The path of a list. Each entry in it is a variant.
  final String? each;

  /// Keeps only the variants with these values.
  final Map<String, String> where;

  /// The path of a yes/no value, and the name of the variant that it marks.
  final Map<String, String> flags;

  Map<String, Object?> toJson() => {
    if (each != null) 'each': each,
    if (where.isNotEmpty) 'where': where,
    if (flags.isNotEmpty) 'flags': flags,
  };
}

/// One request to a source, and the way to read its response.
class RequestDef {
  const RequestDef({
    required this.url,
    this.post = false,
    this.body,
    this.items = '',
    this.next,
    this.fields = const {},
    this.id,
    this.name,
    this.image,
    this.number,
    this.variant,
    this.count,
    this.variants,
  });

  factory RequestDef.fromJson(
    Object? json,
    String path, {
    required Set<String> hosts,
    required Set<String> fieldKeys,
    required Set<String> slots,
  }) {
    final reader = ObjectReader(json, path);
    final url = reader.text('url', max: 1000);
    void checkSlots(String key, String text) {
      for (final match in _slot.allMatches(text)) {
        if (!slots.contains(match[1])) {
          reader.fail(key, '{${match[1]}} has no meaning in this request');
        }
      }
    }

    checkSlots('url', url);
    final uri = Uri.tryParse(url.replaceAll(_slot, 'x'));
    if (uri == null || !uri.isScheme('https')) {
      reader.fail('url', 'An address must start with https://');
    }
    if (!hosts.contains(uri.host) || uri.hasPort || uri.userInfo.isNotEmpty) {
      reader.fail('url', 'The host must be in the list "hosts"');
    }
    final authority = url.substring(8).split(RegExp('[/?#]')).first;
    if (authority.contains('{')) {
      reader.fail('url', 'The host cannot come from a value');
    }
    final method = reader.optionalText('method') ?? 'GET';
    if (method != 'GET' && method != 'POST') {
      reader.fail('method', 'Use GET or POST');
    }
    final body = reader.raw('body');
    if (body != null) {
      if (method != 'POST') reader.fail('body', 'Only POST has a body');
      _forEachText(body, (text) => checkSlots('body', text), reader);
    }
    final items = reader.optionalText('items') ?? '';
    if (items.isNotEmpty) ValueRule._checkPath(items, reader.at('items'));
    final next = reader.optionalText('next');
    if (next != null) ValueRule._checkPath(next, reader.at('next'));

    ValueRule? rule(String key) {
      final raw = reader.raw(key);
      return raw == null ? null : ValueRule.fromJson(raw, reader.at(key));
    }

    final fields = <String, ValueRule>{};
    final rawFields = reader.raw('fields');
    if (rawFields != null) {
      final inner = ObjectReader(rawFields, reader.at('fields'));
      for (final key in inner.keys) {
        if (!fieldKeys.contains(key)) {
          inner.fail(key, 'The type has no field with this key');
        }
        fields[key] = ValueRule.fromJson(inner.raw(key), inner.at(key));
      }
    }
    final rawVariants = reader.raw('variants');
    final request = RequestDef(
      url: url,
      post: method == 'POST',
      body: body,
      items: items,
      next: next,
      fields: fields,
      id: rule('id'),
      name: rule('name'),
      image: rule('image'),
      number: rule('number'),
      variant: rule('variant'),
      count: rule('count'),
      variants: rawVariants == null
          ? null
          : VariantRule.fromJson(rawVariants, reader.at('variants')),
    );
    reader.finish();
    return request;
  }

  static void _forEachText(
    Object? json,
    void Function(String) use,
    ObjectReader reader,
  ) {
    switch (json) {
      case final String text:
        if (text.length > 5000) reader.fail('body', 'This text is too long');
        use(text);
      case final List<Object?> list:
        for (final each in list) {
          _forEachText(each, use, reader);
        }
      case final Map<String, Object?> map:
        for (final each in map.values) {
          _forEachText(each, use, reader);
        }
    }
  }

  final String url;
  final bool post;
  final Object? body;

  /// The path of the list of results. Empty text means the full response.
  final String items;

  /// The path of the address of the next page. A template with `{page}` counts
  /// the pages instead.
  final String? next;
  final Map<String, ValueRule> fields;
  final ValueRule? id;
  final ValueRule? name;
  final ValueRule? image;
  final ValueRule? number;
  final ValueRule? variant;
  final ValueRule? count;
  final VariantRule? variants;

  bool get countsPages => url.contains('{page}');

  Map<String, Object?> toJson() => {
    if (post) 'method': 'POST',
    'url': url,
    if (body != null) 'body': body,
    if (items.isNotEmpty) 'items': items,
    if (next != null) 'next': next,
    if (id != null) 'id': id!.toJson(),
    if (name != null) 'name': name!.toJson(),
    if (number != null) 'number': number!.toJson(),
    if (variant != null) 'variant': variant!.toJson(),
    if (count != null) 'count': count!.toJson(),
    if (image != null) 'image': image!.toJson(),
    if (fields.isNotEmpty)
      'fields': {for (final e in fields.entries) e.key: e.value.toJson()},
    if (variants != null) 'variants': variants!.toJson(),
  };
}

/// The key that a source needs. The user gets it, and the app keeps it.
class LookupKeyDef {
  const LookupKeyDef({
    required this.host,
    required this.name,
    required this.inHeader,
    required this.guide,
  });

  factory LookupKeyDef.fromJson(Object? json, String path, Set<String> hosts) {
    final reader = ObjectReader(json, path);
    final host = reader.text('host');
    if (!hosts.contains(host)) {
      reader.fail('host', 'The host must be in the list "hosts"');
    }
    final place = reader.text('in');
    if (place != 'header' && place != 'query') {
      reader.fail('in', 'Use "header" or "query"');
    }
    final name = reader.text('name', max: 40);
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(name)) {
      reader.fail('name', 'This is not a correct name');
    }
    const reserved = {'host', 'user-agent', 'content-length', 'cookie'};
    if (place == 'header' && reserved.contains(name.toLowerCase())) {
      reader.fail('name', 'A type cannot set this header');
    }
    final guide = reader.text('guide');
    final uri = Uri.tryParse(guide);
    if (uri == null || !uri.isScheme('https') || !isPublicHostName(uri.host)) {
      reader.fail('guide', 'This must be an address with https://');
    }
    reader.finish();
    return LookupKeyDef(
      host: host,
      name: name,
      inHeader: place == 'header',
      guide: guide,
    );
  }

  final String host;
  final String name;
  final bool inHeader;
  final String guide;

  Map<String, Object?> toJson() => {
    'host': host,
    'in': inHeader ? 'header' : 'query',
    'name': name,
    'guide': guide,
  };
}

/// An online source, described as data. A type cannot run code.
class LookupDef {
  const LookupDef({
    required this.source,
    required this.site,
    required this.credit,
    required this.hosts,
    this.minIntervalMs = 1000,
    this.key,
    this.search,
    this.barcode,
    this.detail,
    this.sets,
    this.setEntries,
  });

  factory LookupDef.fromJson(Object? json, String path, Set<String> fieldKeys) {
    final reader = ObjectReader(json, path);
    final hosts = reader.texts('hosts', max: 5, maxLength: 253).toSet();
    if (hosts.isEmpty) reader.fail('hosts', 'This is missing');
    for (final host in hosts) {
      if (!isPublicHostName(host)) {
        reader.fail('hosts', '"$host" is not a public host name');
      }
    }
    final site = reader.text('site');
    final siteUri = Uri.tryParse(site);
    if (siteUri == null ||
        !siteUri.isScheme('https') ||
        !isPublicHostName(siteUri.host)) {
      reader.fail('site', 'This must be an address with https://');
    }
    RequestDef? request(String key, Set<String> slots) {
      final raw = reader.raw(key);
      if (raw == null) return null;
      assert(slots.every(_slots.contains));
      return RequestDef.fromJson(
        raw,
        reader.at(key),
        hosts: hosts,
        fieldKeys: fieldKeys,
        slots: slots,
      );
    }

    final rawKey = reader.raw('key');
    final lookup = LookupDef(
      source: reader.text('source', max: 60),
      site: site,
      credit: reader.text('credit'),
      hosts: hosts,
      minIntervalMs: reader.integer(
        'minIntervalMs',
        min: 50,
        max: 60000,
        orElse: 1000,
      ),
      key: rawKey == null
          ? null
          : LookupKeyDef.fromJson(rawKey, reader.at('key'), hosts),
      search: request('search', {'query'}),
      barcode: request('barcode', {'barcode'}),
      detail: request('detail', {'id'}),
      sets: request('sets', {'page'}),
      setEntries: request('setEntries', {'setId', 'setName', 'page'}),
    );
    if (lookup.sets != null &&
        (lookup.sets!.id == null || lookup.sets!.name == null)) {
      reader.fail('sets', 'A list of sets needs "id" and "name"');
    }
    if (lookup.setEntries != null &&
        (lookup.setEntries!.id == null || lookup.setEntries!.name == null)) {
      reader.fail('setEntries', 'The entries of a set need "id" and "name"');
    }
    if ((lookup.sets == null) != (lookup.setEntries == null)) {
      reader.fail('sets', '"sets" and "setEntries" need each other');
    }
    reader.finish();
    return lookup;
  }

  /// Reads the "lookup" of a type: nothing, one source, or a list.
  static List<LookupDef> readAll(Object? json, Set<String> fieldKeys) {
    final list = switch (json) {
      null => const <Object?>[],
      final List<Object?> list => list,
      _ => [json],
    };
    if (list.length > 3) {
      throw const InvalidFileException(
        'A type can have 3 sources',
        path: 'lookup',
      );
    }
    return [
      for (final (i, raw) in list.indexed)
        LookupDef.fromJson(
          raw,
          json is List ? 'lookup[$i]' : 'lookup',
          fieldKeys,
        ),
    ];
  }

  static Object? writeAll(List<LookupDef> all) => switch (all) {
    [] => null,
    [final one] => one.toJson(),
    _ => [for (final each in all) each.toJson()],
  };

  final String source;
  final String site;

  /// The credit that the app shows next to the data.
  final String credit;
  final Set<String> hosts;
  final int minIntervalMs;
  final LookupKeyDef? key;
  final RequestDef? search;
  final RequestDef? barcode;
  final RequestDef? detail;
  final RequestDef? sets;
  final RequestDef? setEntries;

  Map<String, Object?> toJson() => {
    'source': source,
    'site': site,
    'credit': credit,
    'hosts': hosts.toList(),
    'minIntervalMs': minIntervalMs,
    if (key != null) 'key': key!.toJson(),
    if (search != null) 'search': search!.toJson(),
    if (barcode != null) 'barcode': barcode!.toJson(),
    if (detail != null) 'detail': detail!.toJson(),
    if (sets != null) 'sets': sets!.toJson(),
    if (setEntries != null) 'setEntries': setEntries!.toJson(),
  };
}
