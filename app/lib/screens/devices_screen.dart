import 'dart:async';

import 'package:kabinett_core/kabinett_core.dart';
import 'package:material_ui/material_ui.dart';

import '../data/services.dart';
import '../theme.dart';
import '../widgets/ask.dart';
import '../widgets/camera.dart';
import '../widgets/navigation.dart';
import '../widgets/parts.dart';
import '../widgets/scope.dart';
import 'backup_screen.dart' show timeText;

/// The linked devices, and the ways to link one more.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, this.localHosts = SyncService.localHosts});

  /// Gives the addresses of this device. A test gives its own.
  final Future<List<String>> Function() localHosts;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  Services get _app => context.app;

  Future<void> _switch(bool on) => tryTo(context, () async {
    if (on) {
      await _app.sync.start();
    } else {
      await _app.sync.stop();
    }
    _app.settings.syncOn = on;
    if (mounted) setState(() {});
  });

  /// The first sync joins the data of two devices, so a backup comes first.
  Future<bool> _prepare() async {
    if (!_app.sync.isRunning) await _switch(true);
    if (!mounted || !_app.sync.isRunning) return false;
    final app = _app;
    final done = await withProgress(context, context.t.makingBackup, (
      report,
      cancel,
    ) async {
      await app.backUp(
        BackupReason.beforeSync,
        onProgress: report,
        cancel: cancel,
      );
      return true;
    });
    return done ?? false;
  }

  Future<bool> _askDigits(String digits) async {
    final t = context.t;
    if (!mounted) return false;
    return confirm(
      context,
      title: digits.length == 6
          ? '${digits.substring(0, 3)} ${digits.substring(3)}'
          : digits,
      text: t.sameDigits,
      yes: t.digitsSame,
      no: t.digitsDifferent,
    );
  }

  Future<bool> _askName(String name) async =>
      mounted &&
      await confirm(
        context,
        title: context.t.linkWith(name: name),
        text: context.t.linkWithHelp,
        yes: context.t.link2,
      );

  void _linked(String name) {
    if (mounted) tell(context, context.t.linkedTo(name: name));
  }

  Future<void> _showCode() async {
    // A code with no address is of no use to the other device.
    final hosts = await widget.localHosts();
    if (!mounted) return;
    if (hosts.isEmpty) return tell(context, context.t.noLocalNetwork);
    if (!await _prepare() || !mounted) return;
    await tryTo(context, () async {
      final (window, code) = await _app.sync.openWindow(
        askDigits: _askDigits,
        onLinked: (other) => _linked(other.name),
        hosts: hosts,
      );
      if (!mounted) return window.close();
      await goOver<void>(context, _CodeScreen(window, code));
      window.close();
    });
  }

  Future<void> _scan() async {
    final t = context.t;
    if (!await _prepare() || !mounted) return;
    final text = await scanCode(context, title: t.scanLink);
    if (text == null || !mounted) return;
    final code = LinkCode.parse(text);
    if (code == null) return tell(context, t.notALinkCode);
    await tryTo(context, () async {
      final other = await _app.sync.linkByCode(code, _askName);
      _linked(other.name);
    });
  }

  Future<void> _nearby() async {
    final t = context.t;
    if (!await _prepare() || !mounted) return;
    final other = await showDialog<(List<String>, int)>(
      context: context,
      builder: (context) => StreamBuilder<void>(
        stream: _app.sync.changes,
        builder: (context, _) => SimpleDialog(
          title: Text(t.nearDevices),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(t.nearDevicesHelp),
            ),
            for (final device in _app.sync.near)
              SimpleDialogOption(
                onPressed: () =>
                    Navigator.pop(context, (device.hosts, device.port)),
                child: Text('${device.name}  ${device.hosts.first}'),
              ),
            SimpleDialogOption(
              onPressed: () async {
                final address = await _askAddress();
                if (address != null && context.mounted) {
                  Navigator.pop(context, address);
                }
              },
              child: Text(t.typeAddress),
            ),
          ],
        ),
      ),
    );
    if (other == null || !mounted) return;
    await tryTo(context, () async {
      final linked = await _app.sync.linkByDigits(
        other.$1,
        other.$2,
        _askDigits,
      );
      _linked(linked.name);
    });
  }

  /// Reads `192.168.1.5` or `192.168.1.5:47820`.
  static (List<String>, int)? _address(String text) {
    final parts = text.trim().split(':');
    final port = parts.length == 2 ? int.tryParse(parts[1]) : syncPort;
    return parts.length <= 2 &&
            port != null &&
            port > 0 &&
            port < 65536 &&
            isLocalAddress(parts[0])
        ? ([parts[0]], port)
        : null;
  }

  Future<(List<String>, int)?> _askAddress() async {
    final t = context.t;
    final text = await askText(
      context,
      title: t.typeAddress,
      label: t.address,
      help: t.addressHelp,
      yes: t.next,
      problem: (text) => _address(text) == null ? t.wrongAddress : null,
    );
    return text == null ? null : _address(text);
  }

  Future<void> _peer(PeerRow peer) async {
    final t = context.t;
    final yes = await confirm(
      context,
      title: t.removeDevice(name: peer.name),
      text: t.removeDeviceHelp,
      yes: t.remove,
    );
    if (yes && mounted) {
      await tryTo(context, () => _app.sync.remove(peer.device));
    }
  }

  Future<List<PeerRow>> _peers() => _app.sync.peers();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final app = _app;
    return Scaffold(
      appBar: AppBar(title: Text(t.devices)),
      body: ListenableBuilder(
        listenable: app.settings,
        builder: (context, _) => PageBody(
          children: [
            Text(t.syncHelp),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.syncOn),
              subtitle: Text(t.syncOnHelp),
              value: app.settings.syncOn,
              onChanged: _switch,
            ),
            if (app.settings.syncOn && !app.sync.isRunning)
              NoteCard(
                icon: Icons.wifi_off,
                text: t.syncNotRunning,
                action: t.tryAgain,
                onAction: () => _switch(true),
                isWarning: true,
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.deviceName),
              subtitle: Text(app.settings.deviceName),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () async {
                final name = await askText(
                  context,
                  title: t.deviceName,
                  label: t.name,
                  initial: app.settings.deviceName,
                );
                if (name != null) app.settings.deviceName = name;
              },
            ),
            Heading(t.linkedDevices),
            StreamBuilder<void>(
              stream: app.sync.changes,
              builder: (context, _) => FutureBuilder(
                future: _peers(),
                builder: (context, found) {
                  final peers = found.data ?? const <PeerRow>[];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (app.sync.wasRemoved)
                        NoteCard(
                          icon: Icons.link_off,
                          text: t.syncRemoved,
                          isWarning: true,
                        ),
                      if (peers.isEmpty) Text(t.noDevices),
                      for (final peer in peers)
                        _PeerTile(
                          peer: peer,
                          status: app.sync.statusOf(peer.device),
                          onRemove: () => _peer(peer),
                        ),
                    ],
                  );
                },
              ),
            ),
            Heading(t.linkDevice),
            Text(t.linkDeviceHelp),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _showCode,
                  icon: const Icon(Icons.qr_code),
                  label: Text(t.showCode),
                ),
                OutlinedButton.icon(
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(t.scanLink),
                ),
                OutlinedButton.icon(
                  onPressed: _nearby,
                  icon: const Icon(Icons.dialpad),
                  label: Text(t.noCameraLink),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PeerTile extends StatelessWidget {
  const _PeerTile({
    required this.peer,
    required this.status,
    required this.onRemove,
  });
  final PeerRow peer;
  final PeerStatus status;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final last = peer.lastSync;
    final text = switch (status.phase) {
      PeerPhase.stopped when status.stop != null => syncProblem(
        t,
        status.stop!,
      ),
      PeerPhase.syncing when status.photosLeft > 0 => t.photosLeft(
        n: status.photosLeft,
      ),
      PeerPhase.syncing => t.syncing,
      PeerPhase.synced => t.synced,
      _ when last == null => t.notNear,
      _ => t.lastSync(
        time: timeText(DateTime.fromMillisecondsSinceEpoch(last)),
      ),
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(switch (status.phase) {
        PeerPhase.synced => Icons.cloud_done_outlined,
        PeerPhase.syncing => Icons.sync,
        PeerPhase.stopped => Icons.error_outline,
        PeerPhase.away => Icons.devices_outlined,
      }),
      title: Text(peer.name),
      subtitle: Text(text),
      trailing: IconButton(
        tooltip: t.removeDevice(name: peer.name),
        icon: const Icon(Icons.link_off),
        onPressed: onRemove,
      ),
    );
  }
}

/// Shows the QR code while the link window is open.
class _CodeScreen extends StatefulWidget {
  const _CodeScreen(this.window, this.code);
  final LinkWindow window;
  final LinkCode code;

  @override
  State<_CodeScreen> createState() => _CodeScreenState();
}

class _CodeScreenState extends State<_CodeScreen> {
  @override
  void initState() {
    super.initState();
    unawaited(
      widget.window.closed.then((_) {
        if (!mounted) return;
        if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.pop(context);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final code = widget.code;
    return Scaffold(
      appBar: AppBar(title: Text(t.linkDevice)),
      body: PageBody(
        children: [
          Text(t.showCodeHelp),
          const SizedBox(height: 20),
          Center(child: CodePicture(code.toString(), label: t.linkCode)),
          const SizedBox(height: 20),
          Text(t.showAddressHelp),
          const SizedBox(height: 8),
          for (final host in code.hosts)
            SelectableText(
              '$host:${code.port}',
              style: context.letters.titleMedium,
            ),
          const SizedBox(height: 16),
          Text(t.codeTime, style: context.quiet),
        ],
      ),
    );
  }
}
