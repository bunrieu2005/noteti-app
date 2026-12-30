import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../character/character_presets.dart';
import '../character/character_spec.dart';

/// Ảnh PNG vẽ tay đè lên bản vẽ code (`assets/characters/<id>.png`).
///
/// Nạp lười qua [rootBundle]; nạp xong báo [notifyListeners] để lớp vẽ vẽ
/// lại. Thiếu file → nhớ là thiếu, dùng bản vẽ code mãi.
class CharacterAssets extends ChangeNotifier {
  CharacterAssets._();

  static final CharacterAssets instance = CharacterAssets._();

  final Map<String, ui.Image> _images = {};
  final Set<String> _loading = {};
  final Set<String> _missing = {};

  /// Ảnh cho [spec] nếu trùng một mẫu có PNG và ảnh đã nạp xong.
  ui.Image? imageFor(CharacterSpec spec) {
    final asset = CharacterPresets.assetMatch(spec)?.asset;
    if (asset == null) return null;
    final image = _images[asset];
    if (image == null) _load(asset);
    return image;
  }

  /// Nạp sẵn mọi ảnh mẫu (gọi lúc mở app).
  Future<void> preload() => Future.wait([
        for (final p in CharacterPresets.all)
          if (p.asset != null) _load(p.asset!),
      ]);

  Future<void> _load(String path) async {
    if (_images.containsKey(path) ||
        _loading.contains(path) ||
        _missing.contains(path)) {
      return;
    }
    _loading.add(path);
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _images[path] = frame.image;
      notifyListeners();
    } catch (_) {
      _missing.add(path);
    } finally {
      _loading.remove(path);
    }
  }
}
