import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'checklist.dart';
import 'ids.dart';
import 'reader.dart';
import 'text.dart';
import 'type_def.dart';

const galleryFormatVersion = 1;
const maxGalleryBytes = 8 * 1024 * 1024;
const _maxChangedFiles = 10;

final _galleryPath = RegExp(
  r'^(types|checklists)/[a-z0-9][a-z0-9-]{0,59}\.json$',
);

/// Characters that hide or turn text, so that a reader sees something else.
final _hidden = RegExp(
  '[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f-\u009f\u00ad\u061c\u180e'
  '\u200b\u200e\u200f\u202a-\u202e\u2060-\u2069\u3164\ufeff'
  '\u{e0000}-\u{e007f}]',
  unicode: true,
);

/// Some languages and emoji need these characters that join or divide.
final _joiner = RegExp('[\u200c\u200d]');

enum GalleryKind {
  type('type', 'types'),
  checklist('checklist', 'checklists');

  const GalleryKind(this.id, this.folder);
  final String id;
  final String folder;
}

/// A type or a checklist in the list of the gallery.
class GalleryEntry {
  const GalleryEntry({
    required this.kind,
    required this.id,
    required this.version,
    required this.name,
    required this.author,
    required this.owner,
    required this.path,
    required this.sha256,
    required this.bytes,
    this.about = '',
    this.notes = '',
    this.icon = 'shapes',
    this.hosts = const [],
    this.typeId,
    this.count = 0,
  });

  factory GalleryEntry.fromJson(Object? json, String path) {
    final reader = ObjectReader(json, path);
    final kindId = reader.text('kind');
    final kind = GalleryKind.values.where((k) => k.id == kindId).firstOrNull;
    if (kind == null) reader.fail('kind', 'This is not a correct kind');
    final id = reader.text('id');
    if (!isId(id)) reader.fail('id', 'This is not a correct id');
    final file = reader.text('path');
    if (!_galleryPath.hasMatch(file) || !file.startsWith('${kind.folder}/')) {
      reader.fail('path', 'This is not a correct path');
    }
    final hash = reader.text('sha256');
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      reader.fail('sha256', 'This is not a correct hash');
    }
    return GalleryEntry(
      kind: kind,
      id: id,
      version: reader.integer('version', min: 1, max: 1000000),
      name: reader.text('name'),
      author: reader.optionalText('author') ?? '',
      owner: reader.optionalText('owner') ?? '',
      path: file,
      sha256: hash,
      bytes: reader.integer('bytes', min: 1, max: maxChecklistBytes),
      about: reader.optionalText('about', max: 1000) ?? '',
      notes: reader.optionalText('notes', max: 2000) ?? '',
      icon: reader.optionalText('icon') ?? 'shapes',
      hosts: reader.texts('hosts', max: 40),
      typeId: reader.optionalText('typeId'),
      count: reader.integer('count', max: maxChecklistEntries, orElse: 0),
    );
  }

  final GalleryKind kind;
  final String id;
  final int version;
  final String name;
  final String author;

  /// The name of the GitHub account that published it.
  final String owner;
  final String path;
  final String sha256;
  final int bytes;
  final String about;
  final String notes;
  final String icon;
  final List<String> hosts;
  final String? typeId;

  /// The number of fields of a type, or of entries of a checklist.
  final int count;

  Map<String, Object?> toJson() => {
    'kind': kind.id,
    'id': id,
    'version': version,
    'name': name,
    'author': author,
    'owner': owner,
    'path': path,
    'sha256': sha256,
    'bytes': bytes,
    if (about.isNotEmpty) 'about': about,
    if (notes.isNotEmpty) 'notes': notes,
    if (kind == GalleryKind.type) 'icon': icon,
    if (hosts.isNotEmpty) 'hosts': hosts,
    if (typeId != null) 'typeId': typeId,
    'count': count,
  };

  /// Checks that [data] is the file that the list names.
  void check(List<int> data) {
    if (data.length != bytes || '${sha256Of(data)}' != sha256) {
      throw const InvalidFileException(
        'The file is not the file in the list of the gallery. Load the list '
        'again',
      );
    }
  }
}

Digest sha256Of(List<int> data) => sha256.convert(data);

/// The list that the app reads.
class GalleryIndex {
  const GalleryIndex(this.entries);

  factory GalleryIndex.parse(String text) {
    final reader = ObjectReader(
      decodeUntrusted(text, maxBytes: maxGalleryBytes),
      '',
    );
    if (reader.integer('galleryVersion', min: 1) > galleryFormatVersion) {
      reader.fail(
        'galleryVersion',
        'The gallery needs a newer version of the app',
      );
    }
    return GalleryIndex([
      for (final (i, raw) in reader.list('entries', max: 20000).indexed)
        if (!_isNewKind(raw)) GalleryEntry.fromJson(raw, 'entries[$i]'),
    ]);
  }

  /// A later version of the gallery can have a kind that this app does not
  /// know. The app then shows the other entries.
  static bool _isNewKind(Object? raw) => switch (raw) {
    {'kind': final String kind} when kind.isNotEmpty =>
      GalleryKind.values.every((known) => known.id != kind),
    _ => false,
  };

  final List<GalleryEntry> entries;

  String toFileText() =>
      '${const JsonEncoder.withIndent('  ').convert({
        'galleryVersion': galleryFormatVersion,
        'entries': [for (final entry in entries) entry.toJson()],
      })}\n';
}

/// The GitHub account of an author. The number stays the same when the person
/// changes the name of the account, and another person cannot take it.
class GalleryAccount {
  const GalleryAccount(this.number, this.login);

  factory GalleryAccount.fromJson(Object? json, String path) {
    final reader = ObjectReader(json, path);
    final account = GalleryAccount(
      reader.integer('number', min: 1, max: 1 << 52),
      reader.text('login', max: 60),
    );
    reader.finish();
    return account;
  }

  final int number;
  final String login;

  Map<String, Object?> toJson() => {'number': number, 'login': login};
}

/// The files of the gallery repository, and who owns them.
class Gallery {
  Gallery._(this._types, this._checklists, this._paths, this._files);

  /// Reads all [files]. Throws on the first file that is not correct.
  factory Gallery.read(Map<String, Uint8List> files) {
    final types = <String, TypeDef>{};
    final checklists = <String, Checklist>{};
    final paths = <String, String>{};
    for (final path
        in files.keys.where(_galleryPath.hasMatch).toList()..sort()) {
      final (id, _) = _inFile(path, () {
        final text = utf8.decode(files[path]!);
        if (path.startsWith('types/')) {
          final type = TypeDef.parse(text);
          types[type.id] = type;
          return (type.id, type.name);
        }
        final list = Checklist.parse(text);
        checklists[list.id] = list;
        return (list.id, list.name);
      });
      if (paths.containsKey(id)) {
        throw InvalidFileException(
          'The file ${paths[id]} has the same id',
          path: path,
        );
      }
      paths[id] = path;
    }
    return Gallery._(types, checklists, paths, files);
  }

  final Map<String, TypeDef> _types;
  final Map<String, Checklist> _checklists;

  /// The path of each id.
  final Map<String, String> _paths;
  final Map<String, Uint8List> _files;

  static const ownersPath = 'owners.json';

  static T _inFile<T>(String path, T Function() read) {
    try {
      return read();
    } on InvalidFileException catch (error) {
      throw InvalidFileException('$error', path: path);
    } on FormatException {
      throw InvalidFileException('This is not a text file', path: path);
    }
  }

  /// Reads who owns each id.
  static Map<String, GalleryAccount> owners(Map<String, Uint8List> files) {
    final data = files[ownersPath];
    if (data == null) return {};
    final reader = ObjectReader(
      decodeUntrusted(utf8.decode(data), maxBytes: maxGalleryBytes),
      '',
    );
    return {
      for (final id in reader.keys)
        id: GalleryAccount.fromJson(reader.raw(id), id),
    };
  }

  static Uint8List ownersFile(Map<String, GalleryAccount> owners) {
    final ids = owners.keys.toList()..sort();
    return utf8.encode(
      '${const JsonEncoder.withIndent('  ').convert({for (final id in ids) id: owners[id]!.toJson()})}\n',
    );
  }

  /// Gives [author] each id that has no owner. An id keeps its owner after a
  /// person withdraws the file, so that nobody else can take the id.
  Map<String, GalleryAccount> ownersWith(
    Map<String, GalleryAccount> owners,
    GalleryAccount author,
  ) => {for (final id in _paths.keys) id: author, ...owners};

  GalleryIndex index(Map<String, GalleryAccount> owners) {
    GalleryEntry entry(
      GalleryKind kind,
      String id,
      GalleryEntry Function(String path, String hash, int bytes) make,
    ) {
      final path = _paths[id]!;
      final data = _files[path]!;
      return make(path, '${sha256Of(data)}', data.length);
    }

    return GalleryIndex([
      for (final type in _types.values)
        entry(
          GalleryKind.type,
          type.id,
          (path, hash, bytes) => GalleryEntry(
            kind: GalleryKind.type,
            id: type.id,
            version: type.version,
            name: type.name,
            author: type.author,
            owner: owners[type.id]?.login ?? '',
            path: path,
            sha256: hash,
            bytes: bytes,
            about: type.about,
            notes: type.notes,
            icon: type.icon,
            hosts: type.hosts.toList(),
            count: type.thingFields.length + type.copyFields.length,
          ),
        ),
      for (final list in _checklists.values)
        entry(
          GalleryKind.checklist,
          list.id,
          (path, hash, bytes) => GalleryEntry(
            kind: GalleryKind.checklist,
            id: list.id,
            version: list.version,
            name: list.name,
            author: list.author,
            owner: owners[list.id]?.login ?? '',
            path: path,
            sha256: hash,
            bytes: bytes,
            notes: list.notes,
            typeId: list.typeId,
            count: list.entries.length,
          ),
        ),
    ]);
  }
}

/// What a submission does. A reviewer reads this before the merge.
class SubmissionReport {
  final problems = <String>[];
  final changes = <String>[];

  bool get isCorrect => problems.isEmpty;
}

/// Compares the gallery [before] a submission with the gallery [after] it.
///
/// The submission comes from a stranger. This reads it as data only.
SubmissionReport checkSubmission({
  required Map<String, Uint8List> before,
  required Map<String, Uint8List> after,
  required GalleryAccount author,
  Iterable<TypeDef> builtIn = const [],
}) {
  final report = SubmissionReport();
  void problem(String path, String text) =>
      report.problems.add('${_oneLine(path)}: ${_oneLine(text)}');

  final changed = [
    for (final path in {...before.keys, ...after.keys})
      if (!_same(before[path], after[path])) path,
  ]..sort();
  if (changed.isEmpty) {
    report.problems.add('The submission changes no file');
    return report;
  }
  if (changed.length > _maxChangedFiles) {
    report.problems.add(
      'The submission changes ${changed.length} files. The limit is '
      '$_maxChangedFiles',
    );
    return report;
  }
  for (final path in changed) {
    if (!_galleryPath.hasMatch(path)) {
      problem(
        path,
        'A submission can change only files with a name like '
        'types/my-type.json or checklists/my-list.json',
      );
    }
  }
  if (!report.isCorrect) return report;

  final old = Gallery.read(before);
  final owners = Gallery.owners(before);
  final Gallery next;
  try {
    next = Gallery.read(after);
  } on InvalidFileException catch (error) {
    report.problems.add(_oneLine('$error'));
    return report;
  }

  final reserved = {for (final type in builtIn) type.id: type};
  final changedIds = {
    for (final MapEntry(key: id, value: path) in {
      ...old._paths,
      ...next._paths,
    }.entries)
      if (changed.contains(path) || changed.contains(old._paths[id])) id,
  };
  for (final id in changedIds) {
    final path = next._paths[id] ?? old._paths[id]!;
    final owner = owners[id];
    if (owner != null && owner.number != author.number) {
      problem(
        path,
        'Only the account "${owner.login}" can change or withdraw this',
      );
      continue;
    }
    if (owner == null && old._paths.containsKey(id)) {
      problem(
        path,
        'This file has no owner, so only the gallery can change it',
      );
      continue;
    }
    if (!next._paths.containsKey(id)) {
      report.changes.add('Withdraws ${_oneLine(path)}');
      continue;
    }
    if (reserved.containsKey(id)) {
      problem(path, 'This id is the id of a built-in type. Make a copy');
    }
    final type = next._types[id];
    final list = next._checklists[id];
    final text = utf8.decode(after[path]!);
    final json = jsonDecode(text);
    if (_has(_hidden, json)) {
      problem(path, 'The text has characters that a reader cannot see');
    }
    if (_has(_joiner, json)) {
      report.changes.add(
        'Look at the names in ${_oneLine(path)}. The text has characters that '
        'join or divide letters, and a reader cannot see them',
      );
    }
    final version = type?.version ?? list!.version;
    final before = old._types[id]?.version ?? old._checklists[id]?.version;
    if (before != null && version <= before) {
      problem(path, 'The version must be more than $before');
    }
    if (before != null && (type?.notes ?? list!.notes).trim().isEmpty) {
      problem(path, '"notes" must tell what the new version changes');
    }
    if ((type?.author ?? list!.author).trim().isEmpty) {
      problem(path, '"author" is empty');
    }
    if (type != null) {
      if (type.about.trim().isEmpty) problem(path, '"about" is empty');
      report.changes.add(
        _oneLine(
          '${before == null ? 'Adds' : 'Updates'} the type "${type.name}", '
          'version $version, by "${type.author}". '
          '${type.hosts.isEmpty ? 'It contacts no host.' : 'It contacts: ${type.hosts.join(', ')}.'}',
        ),
      );
    } else if (list != null) {
      final of = next._types[list.typeId] ?? reserved[list.typeId];
      if (list.source != null) {
        problem(
          path,
          'The entries come from "${list.source}". The gallery cannot publish '
          'the data of a source',
        );
      }
      if (of == null) {
        problem(path, 'Its type is not in the gallery');
      } else {
        for (final entry in list.entries) {
          final bad = _badValue(of, entry);
          if (bad == null) continue;
          problem(path, 'The entry "${entry.label}": $bad');
          break;
        }
      }
      report.changes.add(
        _oneLine(
          '${before == null ? 'Adds' : 'Updates'} the checklist '
          '"${list.name}", version $version, by "${list.author}", with '
          '${list.entries.length} entries.',
        ),
      );
    }
  }
  return report;
}

String? _badValue(TypeDef type, ChecklistEntry entry) {
  for (final MapEntry(:key, :value) in entry.values.entries) {
    final field = type.thingField(key);
    if (field == null) return 'The type has no field "$key"';
    if (field.isCalculated) return 'The app calculates "$key"';
    final reason = value == null ? null : field.problemWith(value);
    if (reason != null) return '"$key": $reason';
  }
  return null;
}

bool _same(Uint8List? a, Uint8List? b) {
  if (a == null || b == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _has(RegExp signs, Object? json) => switch (json) {
  final String text => signs.hasMatch(text),
  final List<Object?> list => list.any((each) => _has(signs, each)),
  final Map<String, Object?> map => map.entries.any(
    (e) => signs.hasMatch(e.key) || _has(signs, e.value),
  ),
  _ => false,
};

/// Text of a stranger for a log. A log reads some lines as commands, so the
/// text must stay in one line.
String _oneLine(String text) {
  final line = text
      .replaceAll(RegExp(r'[\r\n\u2028\u2029]+'), ' ')
      .replaceAll(_hidden, '\ufffd');
  return line.length > 400 ? '${line.substring(0, 400)}...' : line;
}

/// The pages on GitHub that the app opens for the user.
class GalleryLinks {
  const GalleryLinks(this.repository);

  /// For example `ZeroWarnings/Kabinett-Gallery`.
  final String repository;

  /// GitHub refuses an address that is longer than this.
  static const _maxAddress = 7000;

  Uri raw(String path) =>
      Uri.parse('https://raw.githubusercontent.com/$repository/main/$path');

  Uri get index => raw('index.json');

  /// The path for a new file. Two names with no Latin letters can give the
  /// same path, so such a path also holds the start of the [id].
  static String pathFor(GalleryKind kind, String name, {required String id}) {
    var slug = foldText(name)
        .replaceAll(RegExp('[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.length > 50) slug = slug.substring(0, 50);
    slug = slug.replaceAll(RegExp(r'-+$'), '');
    if (!slug.contains(RegExp('[a-z]'))) {
      slug = '${slug.isEmpty ? 'my-${kind.id}' : slug}-${id.substring(0, 8)}';
    }
    return '${kind.folder}/$slug.json';
  }

  /// The page that adds a file. When [content] is too long for an address,
  /// the user pastes the text, and [fits] is false.
  ({Uri uri, bool fits}) submit(String path, String content) {
    Uri page([String? value]) => Uri.https(
      'github.com',
      '/$repository/new/main',
      {'filename': path, 'value': ?value},
    );
    final full = page(content);
    return '$full'.length <= _maxAddress
        ? (uri: full, fits: true)
        : (uri: page(), fits: false);
  }

  /// The page that changes a file that is in the gallery.
  Uri update(String path) =>
      Uri.https('github.com', '/$repository/edit/main/$path');

  Uri report(GalleryEntry entry) =>
      Uri.https('github.com', '/$repository/issues/new', {
        'title': 'Report: ${entry.name}',
        'body':
            'File: ${entry.path}\nVersion: ${entry.version}\n\n'
            'What is wrong with it?\n',
      });
}
