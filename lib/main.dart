// TODO(material_ui): Flutter 3.50 deprecate material.dart — chuyển sang
// package:material_ui khi mở rộng nền tảng.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'canvas/drawing_canvas.dart';
import 'canvas/drawing_controller.dart';
import 'canvas/text_editor_overlay.dart';
import 'ui/app_settings.dart';
import 'ui/board_theme.dart';
import 'ui/toolbar.dart';
import 'ui/zoom_indicator.dart';

void main() => runApp(const NotetiApp());

class NotetiApp extends StatefulWidget {
  const NotetiApp({super.key});

  @override
  State<NotetiApp> createState() => _NotetiAppState();
}

class _NotetiAppState extends State<NotetiApp> {
  static const Color _seed = Color(0xFF3F51B5);
  final AppSettings _settings = AppSettings();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) => MaterialApp(
        title: 'noteti',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: _seed),
        darkTheme:
            ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark),
        themeMode: _settings.dark ? ThemeMode.dark : ThemeMode.light,
        home: BoardScreen(settings: _settings),
      ),
    );
  }
}

class BoardScreen extends StatefulWidget {
  const BoardScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  final DrawingController _controller = DrawingController();
  final FocusNode _boardFocus = FocusNode(debugLabel: 'board');

  @override
  void initState() {
    super.initState();
    _controller.textEdit.addListener(_onTextEditChanged);
  }

  /// Gõ chữ xong → trả focus về bảng để phím tắt hoạt động lại.
  void _onTextEditChanged() {
    if (_controller.textEdit.value == null) _boardFocus.requestFocus();
  }

  @override
  void dispose() {
    _controller.textEdit.removeListener(_onTextEditChanged);
    _controller.dispose();
    _boardFocus.dispose();
    super.dispose();
  }

  void _setTool(DrawingTool t) => _controller.tool = t;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    _controller.spaceHeld = event is! KeyUpEvent;
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final settings = widget.settings;
    final palette = BoardPalette.of(dark: settings.dark);
    final center = MediaQuery.sizeOf(context).center(Offset.zero);

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: [
          Positioned.fill(
            child: CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
                    c.undo,
                const SingleActivator(LogicalKeyboardKey.keyY, control: true):
                    c.redo,
                const SingleActivator(LogicalKeyboardKey.keyZ,
                    control: true, shift: true): c.redo,
                const SingleActivator(LogicalKeyboardKey.digit0, control: true):
                    () => c.camera.resetZoom(center),
                const SingleActivator(LogicalKeyboardKey.equal, control: true):
                    () => c.camera.zoomAt(center, ZoomIndicator.step),
                const SingleActivator(LogicalKeyboardKey.minus, control: true):
                    () => c.camera.zoomAt(center, 1 / ZoomIndicator.step),
                const SingleActivator(LogicalKeyboardKey.keyH): () =>
                    _setTool(DrawingTool.hand),
                const SingleActivator(LogicalKeyboardKey.keyP): () =>
                    _setTool(DrawingTool.pen),
                const SingleActivator(LogicalKeyboardKey.keyE): () =>
                    _setTool(DrawingTool.eraser),
                const SingleActivator(LogicalKeyboardKey.keyR): () =>
                    _setTool(DrawingTool.rectangle),
                const SingleActivator(LogicalKeyboardKey.keyO): () =>
                    _setTool(DrawingTool.ellipse),
                const SingleActivator(LogicalKeyboardKey.keyL): () =>
                    _setTool(DrawingTool.line),
                const SingleActivator(LogicalKeyboardKey.keyA): () =>
                    _setTool(DrawingTool.arrow),
                const SingleActivator(LogicalKeyboardKey.keyT): () =>
                    _setTool(DrawingTool.text),
                const SingleActivator(LogicalKeyboardKey.keyG):
                    settings.cycleBackground,
                const SingleActivator(LogicalKeyboardKey.keyS): () =>
                    c.smartShape = !c.smartShape,
                const SingleActivator(LogicalKeyboardKey.keyI):
                    settings.toggleIndices,
              },
              child: Focus(
                focusNode: _boardFocus,
                autofocus: true,
                onKeyEvent: _onKey,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DrawingCanvas(
                        controller: c,
                        palette: palette,
                        background: settings.background,
                        showIndices: settings.showIndices,
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: SafeArea(
                        child: Center(
                          child: Toolbar(controller: c, settings: settings),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 16,
                      child: ZoomIndicator(camera: c.camera),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Ngoài vùng phím tắt: gõ chữ không kích hoạt đổi công cụ.
          Positioned.fill(
            child: TextEditorOverlay(controller: c, palette: palette),
          ),
        ],
      ),
    );
  }
}
