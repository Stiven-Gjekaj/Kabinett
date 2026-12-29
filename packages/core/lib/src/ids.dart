import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// The namespace of all ids that Kabinett derives from other ids.
const _namespace = '3f0c1f0a-6c0e-5d6b-9a53-6b1d2f5a7c11';

final _uuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// Gives the random ids in a test, so that a seed repeats a failure.
String Function()? idSourceForTests;

/// Makes a random id.
String newId() => idSourceForTests?.call() ?? _uuid.v4();

/// Makes the same id on each device from the same parts.
///
/// Two devices that mark the same set entry use this, so the result is one
/// thing and not two.
String derivedId(List<String> parts) => _uuid.v5(_namespace, parts.join('/'));

/// Tells if [text] is a UUID in lower case.
bool isId(String text) => _uuidPattern.hasMatch(text);
