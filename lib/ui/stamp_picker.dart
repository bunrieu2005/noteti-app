// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../canvas/stamp_renderer.dart';
import '../geometry/math_stamps/catalog.dart';
import '../storage/file_actions.dart';

/// Mở Thư viện hình học. Chọn hình cơ bản → kéo vẽ trực tiếp trên trang;
/// chọn mẫu khác → chèn vào giữa phần trang đang nhìn.
Future<void> openStampLibrary(BuildContext context, FileActions files) async {
  final def = await showDialog<StampDef>(
    context: context,
    builder: (context) => const StampPickerDialog(),
  );
  if (def == null) return;
  if (def.drawable) {
    files.controller.startShapeDraw(def);
  } else {
    files.insertStamp(def);
  }
}

/// Hộp thoại chọn mẫu: ô tìm kiếm + 5 tab nhóm; trong mỗi tab, hàng
/// "Cơ bản" ở trên cùng để bấm nhanh. Gõ tìm kiếm → lọc ngay trên toàn bộ
/// thư viện; Enter → chèn kết quả đầu tiên.
class StampPickerDialog extends StatefulWidget {
  const StampPickerDialog({super.key});

  @override
  State<StampPickerDialog> createState() => _StampPickerDialogState();
}

class _StampPickerDialogState extends State<StampPickerDialog> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(StampDef def) => Navigator.of(context).pop(def);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final query = _search.text.trim();
    final results = query.isEmpty ? null : StampCatalog.search(query);

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 820,
          maxHeight: size.height * 0.88,
        ),
        child: DefaultTabController(
          length: StampGroup.values.length,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(
                  children: [
                    Icon(Icons.category_outlined, color: scheme.primary),
                    const SizedBox(width: 10),
                    Text('Thư viện hình học',
                        style: Theme.of(context).textTheme.titleMedium),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Đóng (Esc)',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _search,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    final first = results?.firstOrNull;
                    if (first != null) _pick(first);
                  },
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText:
                        'Tìm nhanh: trơn, vuông, đều, trục số, Oxyz, Venn…',
                    border: const OutlineInputBorder(),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Xóa tìm kiếm',
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (results == null) ...[
                TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final g in StampGroup.values) Tab(text: g.title),
                  ],
                ),
                Flexible(
                  child: SizedBox(
                    height: 520,
                    child: TabBarView(
                      children: [
                        for (final g in StampGroup.values)
                          _GroupView(group: g, onPick: _pick),
                      ],
                    ),
                  ),
                ),
              ] else
                Flexible(
                  child: SizedBox(
                    height: 560,
                    child: results.isEmpty
                        ? Center(
                            child: Text('Không có mẫu nào khớp "$query"',
                                style: TextStyle(color: scheme.outline)),
                          )
                        : ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              _Section(
                                title: '${results.length} mẫu',
                                defs: results,
                                onPick: _pick,
                                showGroup: true,
                              ),
                            ],
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupView extends StatelessWidget {
  const _GroupView({required this.group, required this.onPick});

  final StampGroup group;
  final ValueChanged<StampDef> onPick;

  @override
  Widget build(BuildContext context) {
    final defs = StampCatalog.inGroup(group);
    if (group == StampGroup.basic) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          _Section(
            title: 'Chọn hình rồi kéo trên trang để vẽ · Shift: tỉ lệ chuẩn '
                '· Bấm 1 cái: cỡ mặc định',
            defs: defs,
            onPick: onPick,
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        _Section(
          title: 'Cơ bản',
          defs: [
            for (final d in defs)
              if (d.basic) d
          ],
          onPick: onPick,
        ),
        const SizedBox(height: 12),
        _Section(
          title: 'Chi tiết (chuẩn đề thi)',
          defs: [
            for (final d in defs)
              if (!d.basic) d
          ],
          onPick: onPick,
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.defs,
    required this.onPick,
    this.showGroup = false,
  });

  final String title;
  final List<StampDef> defs;
  final ValueChanged<StampDef> onPick;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    if (defs.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(title, style: Theme.of(context).textTheme.labelLarge),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in defs)
              StampTile(def: d, onTap: () => onPick(d), showGroup: showGroup),
          ],
        ),
      ],
    );
  }
}

/// Ô một mẫu: ảnh thu nhỏ (vẽ vector thật) + tên.
class StampTile extends StatelessWidget {
  const StampTile({
    super.key,
    required this.def,
    required this.onTap,
    this.showGroup = false,
  });

  static const double width = 136;

  final StampDef def;
  final VoidCallback onTap;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    return Tooltip(
      message: showGroup ? '${def.name}\n${def.group.title}' : def.name,
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            width: width,
            height: 134,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
              child: Column(
                children: [
                  Expanded(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _ThumbPainter(def, scheme.onSurface),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 30,
                    child: Text(
                      def.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: small?.copyWith(height: 1.15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.def, this.color);

  final StampDef def;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    StampRenderer.paintFigure(
      canvas,
      def,
      Offset.zero & size,
      color,
      strokeWidth: 1.1,
      keepAspect: true,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.def != def || old.color != color;
}
