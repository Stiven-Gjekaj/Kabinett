import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kabinett/platform/finder.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('one finder finds the other on the network', (tester) async {
    final first = BonsoirFinder();
    final second = BonsoirFinder();
    final name = 'test-${DateTime.now().microsecondsSinceEpoch}';
    final found = second.near.firstWhere(
      (devices) => devices.any((device) => device.name == name),
    );
    await first.start(name, 47999);
    await second.start('$name-b', 47998);
    try {
      final device = (await found.timeout(const Duration(seconds: 20)))
          .firstWhere((device) => device.name == name);
      debugPrint('FOUND ${device.hosts.length} addresses');
      expect(device.port, 47999);
      expect(device.hosts, isNotEmpty);
    } finally {
      await first.stop();
      await second.stop();
    }
  });
}
