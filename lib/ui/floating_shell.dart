// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../canvas/drawing_controller.dart';
import '../storage/file_actions.dart';
import 'app_settings.dart';
import 'page_bar.dart';
import 'theme/noteti_theme.dart';
import 'toolbar.dart';
import 'zoom_indicator.dart';

/// Bố cục Floating: canvas tràn màn hình, thanh công cụ nổi ở trên,
/// thanh trang ở góc dưới trái, chỉ số zoom ở góc dưới phải.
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
        // Thanh trang nổi góc dưới trái (chừa chỗ cho chỉ số zoom bên phải).
        Positioned(
          left: 16,
          right: 190,
          bottom: 16,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: RepaintBoundary(
              child: LayoutBuilder(
                builder: (context, constraints) => _FloatingPageBar(
                  files: files,
                  maxListWidth: constraints.maxWidth - 230,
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

class _FloatingPageBar extends StatelessWidget {
  const _FloatingPageBar({required this.files, required this.maxListWidth});

  final FileActions files;
  final double maxListWidth;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    return Material(
      elevation: 2,
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(t.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: PageBar(
          files: files,
          maxListWidth: math.max(60, maxListWidth),
        ),
      ),
    );
  }
}
