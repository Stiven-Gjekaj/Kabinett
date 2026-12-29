import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:path/path.dart' as p;

const _help = '''
Checks the files of Kabinett.

  kabinett_check files FILE...
      Checks type files and checklist files.

  kabinett_check submission --before DIR --after DIR --built-in DIR
      --number N --login NAME
      Checks a submission to the gallery. DIR is a copy of the repository
      before and after the change. N and NAME are the GitHub account.

  kabinett_check index --root DIR --number N --login NAME
      Writes owners.json and index.json. The account owns each new file.
''';

void main(List<String> arguments) {
  exitCode = _run(arguments);
}

int _run(List<String> arguments) {
  if (arguments.isEmpty) return _usage('Name a command');
  final rest = arguments.skip(1).toList();
  try {
    return switch (arguments.first) {
      'files' => _files(rest),
      'submission' => _submission(_options(rest)),
      'index' => _index(_options(rest)),
      final other => _usage('There is no command "$other"'),
    };
  } on _Usage catch (error) {
    return _usage(error.message);
  } on InvalidFileException catch (error) {
    return _fail(['$error']);
  } on FileSystemException catch (error) {
    return _fail(['${error.path}: ${error.message}']);
  }
}

class _Usage implements Exception {
  const _Usage(this.message);
  final String message;
}

int _usage(String message) {
  stderr.writeln('$message\n\n$_help');
  return 64;
}

int _fail(List<String> problems) {
  for (final problem in problems) {
    stdout.writeln('Problem: ${problem.replaceAll(RegExp(r'[\r\n]+'), ' ')}');
  }
  return 1;
}

Map<String, String> _options(List<String> arguments) {
  if (arguments.length.isOdd) throw const _Usage('An option needs a value');
  final options = <String, String>{};
  for (var i = 0; i < arguments.length; i += 2) {
    if (!arguments[i].startsWith('--')) {
      throw _Usage('"${arguments[i]}" is not an option');
    }
    options[arguments[i].substring(2)] = arguments[i + 1];
  }
  return options;
}

String _need(Map<String, String> options, String name) =>
    options[name] ?? (throw _Usage('--$name is missing'));

GalleryAccount _account(Map<String, String> options) {
  final number = int.tryParse(_need(options, 'number'));
  if (number == null || number < 1) {
    throw const _Usage('--number is the number of a GitHub account');
  }
  return GalleryAccount(number, _need(options, 'login'));
}

int _files(List<String> paths) {
  if (paths.isEmpty) throw const _Usage('Name a file');
  final problems = <String>[];
  for (final path in paths) {
    try {
      final text = File(path).readAsStringSync();
      if (text.contains('"checklistVersion"')) {
        final list = Checklist.parse(text);
        stdout.writeln('Correct checklist: ${list.entries.length} entries');
      } else {
        final type = TypeDef.parse(text);
        stdout.writeln(
          'Correct type: ${type.thingFields.length} item fields, '
          '${type.copyFields.length} copy fields',
        );
      }
    } on InvalidFileException catch (error) {
      problems.add('$path: $error');
    } on FileSystemException catch (error) {
      problems.add('$path: ${error.message}');
    }
  }
  return problems.isEmpty ? 0 : _fail(problems);
}

int _submission(Map<String, String> options) {
  final report = checkSubmission(
    before: _read(_need(options, 'before')),
    after: _read(_need(options, 'after')),
    author: _account(options),
    builtIn: [
      for (final data in _read(_need(options, 'built-in')).values)
        TypeDef.parse(utf8.decode(data)),
    ],
  );
  for (final change in report.changes) {
    stdout.writeln('Change: $change');
  }
  if (!report.isCorrect) return _fail(report.problems);
  stdout.writeln('The submission is correct');
  return 0;
}

int _index(Map<String, String> options) {
  final root = _need(options, 'root');
  final files = _read(root);
  final gallery = Gallery.read(files);
  final owners = gallery.ownersWith(Gallery.owners(files), _account(options));
  final index = gallery.index(owners);
  File(p.join(root, Gallery.ownersPath))
      .writeAsBytesSync(Gallery.ownersFile(owners));
  File(p.join(root, 'index.json')).writeAsStringSync(index.toFileText());
  stdout.writeln('The index has ${index.entries.length} entries');
  return 0;
}

/// Reads each file below [root]. A link is refused, because it can point to a
/// file outside the repository.
Map<String, Uint8List> _read(String root) {
  final out = <String, Uint8List>{};
  void walk(Directory directory) {
    for (final each in directory.listSync(followLinks: false)) {
      final name = p.posix.joinAll(p.split(p.relative(each.path, from: root)));
      if (name == '.git') continue;
      if (each is Link) {
        throw InvalidFileException('A link is not permitted', path: name);
      }
      if (each is Directory) walk(each);
      if (each is File) {
        if (each.lengthSync() > maxChecklistBytes) {
          throw InvalidFileException('This file is too large', path: name);
        }
        out[name] = each.readAsBytesSync();
      }
    }
  }

  walk(Directory(root));
  return out;
}
