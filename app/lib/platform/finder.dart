import 'dart:async';

import 'package:bonsoir/bonsoir.dart';
import 'package:kabinett_core/kabinett_core.dart';

/// Finds devices with the standard discovery of the platform.
class BonsoirFinder implements Finder {
  static const _type = '_kabinett._tcp';

  final _found = <String, NearDevice>{};
  final _changes = StreamController<List<NearDevice>>.broadcast();
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _events;

  @override
  Stream<List<NearDevice>> get near => _changes.stream;

  void _tell() {
    if (!_changes.isClosed) _changes.add(_found.values.toList());
  }

  @override
  Future<void> start(String name, int port) async {
    await stop();
    final broadcast = _broadcast = BonsoirBroadcast(
      service: BonsoirService(
        name: name,
        type: _type,
        port: port,
        // The default text names the library. This one names nothing.
        attributes: const {'v': '1'},
      ),
      printLogs: false,
    );
    await broadcast.initialize();
    await broadcast.start();
    final discovery = _discovery = BonsoirDiscovery(
      type: _type,
      printLogs: false,
    );
    await discovery.initialize();
    _events = discovery.eventStream?.listen((event) {
      switch (event) {
        case BonsoirDiscoveryServiceFoundEvent():
          unawaited(
            event.service
                .resolve(discovery.serviceResolver)
                .then((_) {}, onError: (_) {}),
          );
        case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
            BonsoirDiscoveryServiceUpdatedEvent(:final service):
          final hosts = [
            for (final host in service.hostAddresses)
              if (isLocalAddress(host)) host,
          ];
          if (hosts.isEmpty || service.port <= 0) return;
          _found[service.name] = NearDevice(service.name, hosts, service.port);
          _tell();
        case BonsoirDiscoveryServiceLostEvent(:final service):
          if (_found.remove(service.name) != null) _tell();
        default:
          break;
      }
    });
    await discovery.start();
  }

  @override
  Future<void> stop() async {
    final broadcast = _broadcast;
    final discovery = _discovery;
    _broadcast = null;
    _discovery = null;
    await _events?.cancel();
    _events = null;
    _found.clear();
    await broadcast?.stop();
    await discovery?.stop();
  }
}
