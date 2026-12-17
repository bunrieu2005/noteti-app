// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/camera.dart';

/// Góc dưới phải: − / mức zoom (bấm để về 100%) / +.
class ZoomIndicator extends StatelessWidget {
  const ZoomIndicator({super.key, required this.camera});

  static const double step = 1.2;

  final Camera camera;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: camera,
      builder: (context, _) {
        final center = MediaQuery.sizeOf(context).center(Offset.zero);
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
                onPressed: () => camera.zoomAt(center, 1 / step),
              ),
              Tooltip(
                message: 'Về 100% (Ctrl+0)',
                child: TextButton(
                  onPressed: () => camera.resetZoom(center),
                  child: Text('${(camera.scale * 100).round()}%'),
                ),
              ),
              IconButton(
                tooltip: 'Phóng to (Ctrl +)',
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => camera.zoomAt(center, step),
              ),
            ],
          ),
        );
      },
    );
  }
}
