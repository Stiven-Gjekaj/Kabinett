import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_zxing/scanner.dart' as zxing;
import 'package:material_ui/material_ui.dart';

import '../platform/files.dart';
import '../theme.dart';
import 'ask.dart';
import 'parts.dart';
import 'scope.dart';

/// Asks for photos: from the camera or from the files.
Future<List<Uint8List>> askPhotos(BuildContext context) async {
  final t = context.t;
  final camera = await choose(
    context,
    title: t.addPhoto,
    choices: [
      Choice(true, t.takePhoto, icon: Icons.photo_camera_outlined),
      Choice(false, t.pickPhoto, icon: Icons.photo_library_outlined),
    ],
  );
  if (camera == null || !context.mounted) return const [];
  try {
    if (!camera) return await pickPhotos();
    final photo = await takePhoto(context);
    return [?photo];
  } on Exception catch (error) {
    if (context.mounted) await showProblem(context, error);
    return const [];
  }
}

Future<Uint8List?> takePhoto(BuildContext context) => isPhone
    ? takePhotoOnPhone()
    : Navigator.of(context, rootNavigator: true).push<Uint8List>(
        MaterialPageRoute(builder: (_) => const _WebcamScreen()),
      );

/// Takes a photo with the camera of a computer.
class _WebcamScreen extends StatefulWidget {
  const _WebcamScreen();

  @override
  State<_WebcamScreen> createState() => _WebcamScreenState();
}

class _WebcamScreenState extends State<_WebcamScreen> {
  CameraController? _camera;
  Object? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final all = await availableCameras();
      if (all.isEmpty) throw CameraException('none', 'none');
      final camera = CameraController(
        all.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await camera.initialize();
      if (!mounted) return await camera.dispose();
      setState(() => _camera = camera);
    } on Exception catch (error) {
      if (mounted) setState(() => _problem = error);
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    setState(() => _busy = true);
    try {
      final photo = await _camera!.takePicture();
      final bytes = await photo.readAsBytes();
      if (mounted) Navigator.pop(context, bytes);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showProblem(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t.takePhoto)),
    body: _problem != null
        ? Empty(
            icon: Icons.no_photography_outlined,
            title: context.t.noCamera,
            text: context.t.noCameraHelp,
          )
        : _camera == null
        ? const Center(child: CircularProgressIndicator())
        : Center(child: CameraPreview(_camera!)),
    floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    floatingActionButton: _camera == null
        ? null
        : FloatingActionButton.extended(
            onPressed: _busy ? null : _take,
            autofocus: true,
            icon: const Icon(Icons.photo_camera),
            label: Text(context.t.takePhoto),
          ),
  );
}

/// Scans one code. The user can also type it.
Future<String?> scanCode(BuildContext context, {String? title}) =>
    Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(title ?? context.t.scan)),
          body: CodeScanner(onCode: (code) => Navigator.pop(context, code)),
        ),
      ),
    );

/// The camera with a line below it to type a code.
///
/// A USB scanner types like a keyboard, so it works in the same line.
class CodeScanner extends StatefulWidget {
  const CodeScanner({super.key, required this.onCode, this.keepsOpen = false});

  final ValueChanged<String> onCode;

  /// The scanner continues after a code.
  final bool keepsOpen;

  @override
  State<CodeScanner> createState() => _CodeScannerState();
}

class _CodeScannerState extends State<CodeScanner> {
  final _typed = TextEditingController();
  final _focus = FocusNode();
  String? _last;
  DateTime _lastAt = DateTime(0);
  bool _done = false;

  @override
  void dispose() {
    _typed.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _found(String text, {bool typed = false}) {
    final code = text.trim();
    if (code.isEmpty || (_done && !widget.keepsOpen)) return;
    final now = DateTime.now();
    // The camera sees the same code many times in one second.
    if (!typed &&
        code == _last &&
        now.difference(_lastAt) < const Duration(seconds: 3)) {
      _lastAt = now;
      return;
    }
    _last = code;
    _lastAt = now;
    _done = true;
    if (!typed) HapticFeedback.mediumImpact();
    widget.onCode(code);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: ClipRect(
          child: zxing.BarcodeScanner(
            // Without this mode, the scanner stops after each code and shows
            // it in a sheet.
            template: const zxing.ScannerTemplate.minimal().copyWith(
              // The bar of the page has this button.
              closeButton: false,
              mode: widget.keepsOpen ? zxing.ScannerMode.continuous : null,
            ),
            onDetect: (capture) => _found(capture.barcode.text),
            errorBuilder: (context, _) => Empty(
              icon: Icons.no_photography_outlined,
              title: context.t.noCamera,
              text: context.t.noCameraHelp,
            ),
          ),
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _typed,
            focusNode: _focus,
            autofocus: !isPhone,
            decoration: InputDecoration(
              labelText: context.t.typeCode,
              helperText: isPhone ? null : context.t.typeCodeHelp,
              suffixIcon: IconButton(
                tooltip: context.t.useCode,
                icon: const Icon(Icons.arrow_forward),
                onPressed: () => _submit(_typed.text),
              ),
            ),
            onSubmitted: _submit,
          ),
        ),
      ),
    ],
  );

  void _submit(String text) {
    _found(text, typed: true);
    _typed.clear();
    if (widget.keepsOpen) _focus.requestFocus();
  }
}

/// Shows a code that another device can scan.
class CodePicture extends StatelessWidget {
  const CodePicture(this.text, {super.key, required this.label});
  final String text;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    // A camera needs a dark code on a light background, also in dark mode.
    color: Colors.white,
    padding: const EdgeInsets.all(12),
    child: zxing.BarcodeView(text, width: 240, semanticLabel: label),
  );
}

/// Shows one photo on the full screen.
class PhotoScreen extends StatelessWidget {
  const PhotoScreen({super.key, required this.hashes, this.start = 0});
  final List<String> hashes;
  final int start;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: Focus(
        autofocus: true,
        child: PageView.builder(
          controller: PageController(initialPage: start),
          itemCount: hashes.length,
          itemBuilder: (context, i) => InteractiveViewer(
            maxScale: 8,
            child: PhotoView(
              hashes[i],
              full: true,
              fit: BoxFit.contain,
              label: context.t.photoOf(n: i + 1, total: hashes.length),
            ),
          ),
        ),
      ),
    ),
    backgroundColor: context.colors.surface,
  );
}
