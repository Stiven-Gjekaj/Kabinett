import 'ids.dart';

/// One point in time on a hybrid logical clock.
///
/// The text form sorts in the same order as the stamps, so SQLite can compare
/// two stamps as text.
class Stamp implements Comparable<Stamp> {
  const Stamp(this.millis, this.counter, this.device);

  factory Stamp.parse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) throw FormatException('This is not a stamp', text);
    return Stamp(
      int.parse(match[1]!, radix: 16),
      int.parse(match[2]!, radix: 16),
      match[3]!,
    );
  }

  static final _pattern = RegExp(
    r'^([0-9a-f]{12})-([0-9a-f]{6})-'
    r'([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$',
  );

  /// The wall time in milliseconds since 1970.
  final int millis;

  /// The order of the changes in the same millisecond.
  final int counter;

  /// The id of the device that made the change. It breaks a tie.
  final String device;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(millis);

  bool operator >(Stamp other) => compareTo(other) > 0;
  bool operator <(Stamp other) => compareTo(other) < 0;

  @override
  int compareTo(Stamp other) {
    if (millis != other.millis) return millis.compareTo(other.millis);
    if (counter != other.counter) return counter.compareTo(other.counter);
    return device.compareTo(other.device);
  }

  @override
  bool operator ==(Object other) => other is Stamp && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(millis, counter, device);

  @override
  String toString() =>
      '${millis.toRadixString(16).padLeft(12, '0')}-'
      '${counter.toRadixString(16).padLeft(6, '0')}-$device';
}

/// The largest difference between two clocks that the app accepts.
const maxClockDrift = Duration(minutes: 10);

/// The clock of another device, or of a file, is too far in the future.
class ClockDriftException implements Exception {
  const ClockDriftException(this.drift);

  final Duration drift;

  @override
  String toString() => 'A clock is wrong by ${drift.inMinutes} minutes';
}

/// The hybrid logical clock of this device.
class HybridClock {
  HybridClock(this.device, {Stamp? last, DateTime Function()? wall})
    : _wall = wall ?? DateTime.now,
      _last = last ?? Stamp(0, 0, device) {
    if (!isId(device)) throw ArgumentError.value(device, 'device');
  }

  final String device;
  final DateTime Function() _wall;
  Stamp _last;

  Stamp get last => _last;

  int get wallMillis => _wall().millisecondsSinceEpoch;

  /// Gives a stamp that is later than each stamp that this clock saw.
  Stamp next() {
    final wall = wallMillis;
    if (wall > _last.millis) return _last = Stamp(wall, 0, device);
    if (_last.counter >= 0xfffffe) {
      return _last = Stamp(_last.millis + 1, 0, device);
    }
    return _last = Stamp(_last.millis, _last.counter + 1, device);
  }

  /// Moves the clock forward to a stamp of another device.
  void see(Stamp stamp) {
    if (stamp > _last) _last = Stamp(stamp.millis, stamp.counter, device);
  }

  /// Sets the clock back after a repair of stamps from the future.
  void reset(Stamp stamp) => _last = Stamp(stamp.millis, stamp.counter, device);

  /// Throws if [stamp] is too far in the future.
  void checkDrift(Stamp stamp) {
    final drift = Duration(milliseconds: stamp.millis - wallMillis);
    if (drift > maxClockDrift) throw ClockDriftException(drift);
  }

  /// Tells if this device made stamps while its own clock was wrong.
  bool get isAhead =>
      Duration(milliseconds: _last.millis - wallMillis) > maxClockDrift;
}
