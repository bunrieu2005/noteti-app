// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/camera.dart';

/// Góc dưới phải: − / mức zoom (100% = vừa trang; bấm để về vừa trang) / +.
class ZoomIndicator extends StatelessWidget {
  const ZoomIndicator({super.key, required this.camera});

  static const double step = 1.2;

  final Camera camera;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Chỉ dựng lại khi % zoom đổi — không theo từng pixel cuộn.
    return ValueListenableBuilder<int>(
      valueListenable: camera.zoom,
      builder: (context, percent, _) {
        return Material(
          elevation: 2,
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Thu nhỏ (Ctrl −)',
                icon: const Icon(Icons.remove, size: 18),
                onPressed: () => camera.zoomAt(camera.viewportCenter, 1 / step),
              ),
              Tooltip(
                message: 'Vừa trang (Ctrl+0)',
                child: TextButton(
                  onPressed: () => camera.resetZoom(camera.viewportCenter),
                  child: Text('$percent%'),
                ),
              ),
              IconButton(
                tooltip: 'Phóng to (Ctrl +)',
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => camera.zoomAt(camera.viewportCenter, step),
              ),
            ],
          ),
        );
      },
    );
  }
}
