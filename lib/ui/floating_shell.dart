import 'package:flutter/widgets.dart';

import '../canvas/drawing_controller.dart';
import '../storage/file_actions.dart';
import 'app_settings.dart';
import 'toolbar.dart';
import 'zoom_indicator.dart';

/// Bố cục Floating: canvas tràn màn hình, thanh công cụ nổi ở trên,
/// chỉ số zoom ở góc dưới phải.
class FloatingShell extends StatelessWidget {
  const FloatingShell({
    super.key,
    required this.controller,
    required this.settings,
    required this.files,
    required this.viewport,
  });

  final DrawingController controller;
  final AppSettings settings;
  final FileActions files;
  final Widget viewport;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: viewport),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: SafeArea(
            child: Center(
              child: RepaintBoundary(
                child: Toolbar(
                  controller: controller,
                  settings: settings,
                  files: files,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: RepaintBoundary(
            child: ZoomIndicator(camera: controller.camera),
          ),
        ),
      ],
    );
  }
}
