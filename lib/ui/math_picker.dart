// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../algebra/algebra_catalog.dart';
import '../canvas/stamp_renderer.dart';
import '../geometry/math_stamps/catalog.dart';
import '../storage/file_actions.dart';
import 'algebra/algebra_actions.dart';
import 'classic/retro_box.dart';
import 'theme/noteti_theme.dart';

/// Hai nhánh của bảng "Toán".
enum MathBranch {
  algebra('Đại số', 'Xác suất · Hàm số · Lượng giác'),
  geometry('Hình học', 'Hình cơ bản · Không gian · Tọa độ');

  const MathBranch(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Kết quả chọn trong bảng "Toán".
sealed class MathPick {
  const MathPick();
}

final class StampPick extends MathPick {
  const StampPick(this.def);
  final StampDef def;
}

final class AlgebraPick extends MathPick {
  const AlgebraPick(this.def);
  final AlgebraToolDef def;
}

/// Lối tắt Hệ trục Oxy trong tab "Hàm số & Đồ thị" (mẫu thuộc Hình học).
const List<String> _functionShortcuts = ['axes-oxy', 'axes-oxy-full'];

/// Mở bảng "Toán".
/// - Hình cơ bản → kéo vẽ trực tiếp trên trang.
/// - Mẫu hình khác → chèn giữa phần trang đang nhìn.
/// - Công cụ Đại số → chèn đối tượng tương tác / thẻ / mở máy tính.
Future<void> openMathLibrary(BuildContext context, FileActions files) async {
  final pick = await showDialog<MathPick>(
    context: context,
    builder: (context) => const MathPickerDialog(),
  );
  if (pick == null || !context.mounted) return;
  switch (pick) {
    case StampPick(:final def):
      if (def.drawable) {
        files.controller.startShapeDraw(def);
      } else {
        files.insertStamp(def);
      }
    case AlgebraPick(:final def):
      await runAlgebraTool(context, files, def);
  }
}

/// Hộp thoại "Toán": 2 nhánh [Đại số] [Hình học], mỗi nhánh có các tab;
/// ô tìm kiếm lọc xuyên cả 2 nhánh, Enter → chọn kết quả đầu tiên. Nhớ
/// nhánh / tab mở lần trước.
class MathPickerDialog extends StatefulWidget {
  const MathPickerDialog({super.key});

  static MathBranch _lastBranch = MathBranch.geometry;
  static final Map<MathBranch, int> _lastTab = {};

  /// Về mặc định (nhánh Hình học, tab đầu) — cho test.
  static void resetMemory() {
    _lastBranch = MathBranch.geometry;
    _lastTab.clear();
  }

  @override
  State<MathPickerDialog> createState() => _MathPickerDialogState();
}

class _MathPickerDialogState extends State<MathPickerDialog> {
  final TextEditingController _search = TextEditingController();
  MathBranch _branch = MathPickerDialog._lastBranch;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(MathPick p) => Navigator.of(context).pop(p);

  List<MathPick> _results(String query) => [
        for (final d in AlgebraCatalog.search(query)) AlgebraPick(d),
        for (final d in StampCatalog.search(query)) StampPick(d),
      ];

  int get _tabCount => switch (_branch) {
        MathBranch.algebra => AlgebraTab.values.length,
        MathBranch.geometry => StampGroup.values.length,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    final query = _search.text.trim();
    final results = query.isEmpty ? null : _results(query);

    // Theme "mềm": PopupSurface tự vẽ nền, viền và bóng.
    final soft = NotetiThemeData.of(context).soft != null;
    Widget surface(Widget child) =>
        soft ? PopupSurface(elevation: 0, child: child) : child;
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: soft ? Colors.transparent : null,
      elevation: soft ? 0 : null,
      shape: soft ? const RoundedRectangleBorder() : null,
      child: surface(ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 860,
          maxHeight: size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  Icon(Icons.functions, color: scheme.primary),
                  const SizedBox(width: 10),
                  Text('Toán', style: Theme.of(context).textTheme.titleMedium),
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
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  for (final b in MathBranch.values) ...[
                    if (b.index > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _BranchButton(
                        branch: b,
                        selected: results == null && _branch == b,
                        onTap: () => setState(() {
                          _branch = b;
                          MathPickerDialog._lastBranch = b;
                          _search.clear();
                        }),
                      ),
                    ),
                  ],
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
                  hintText: 'Tìm trong cả Đại số & Hình học: Bayes, xúc xắc, '
                      'đồ thị, trục số, chóp, Oxyz…',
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
            if (results == null)
              Flexible(
                child: DefaultTabController(
                  key: ValueKey(_branch),
                  length: _tabCount,
                  initialIndex: (MathPickerDialog._lastTab[_branch] ?? 0)
                      .clamp(0, _tabCount - 1),
                  child: Builder(builder: _tabs),
                ),
              )
            else
              Flexible(
                child: SizedBox(
                  height: 560,
                  child: results.isEmpty
                      ? Center(
                          child: Text('Không có mục nào khớp "$query"',
                              style: TextStyle(color: scheme.onSurfaceVariant)),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _Section(
                              title: '${results.length} mục',
                              picks: results,
                              onPick: _pick,
                              showGroup: true,
                            ),
                          ],
                        ),
                ),
              ),
          ],
        ),
      )),
    );
  }

  Widget _tabs(BuildContext context) {
    final controller = DefaultTabController.of(context);
    final titles = switch (_branch) {
      MathBranch.algebra => [for (final t in AlgebraTab.values) t.title],
      MathBranch.geometry => [for (final g in StampGroup.values) g.title],
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          onTap: (i) => MathPickerDialog._lastTab[_branch] = i,
          tabs: [for (final t in titles) Tab(text: t)],
        ),
        Flexible(
          child: SizedBox(
            height: 520,
            child: TabBarView(
              controller: controller,
              children: switch (_branch) {
                MathBranch.algebra => [
                    for (final t in AlgebraTab.values)
                      _AlgebraTabView(tab: t, onPick: _pick),
                  ],
                MathBranch.geometry => [
                    for (final g in StampGroup.values)
                      _GroupView(group: g, onPick: _pick),
                  ],
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _BranchButton extends StatelessWidget {
  const _BranchButton({
    required this.branch,
    required this.selected,
    required this.onTap,
  });

  final MathBranch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = NotetiThemeData.of(context);
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? t.onAccent : t.text;
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          branch == MathBranch.algebra
              ? Icons.calculate_outlined
              : Icons.category_outlined,
          size: 20,
          color: fg,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                branch.title,
                style: TextStyle(
                    color: fg, fontSize: 14, fontWeight: FontWeight.w600),
              ),
              Text(
                branch.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: selected && t.soft != null ? fg : t.mutedText,
                    fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
    if (t.soft != null) {
      return RetroButton(
        height: 48,
        selected: selected,
        outlined: true,
        onPressed: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: content,
      );
    }
    final shape = RoundedRectangleBorder(
      borderRadius: t.borderRadius,
      side: selected
          ? BorderSide(color: scheme.primary, width: t.borderWidth + 0.5)
          : t.borderSide,
    );
    return Material(
      color: selected ? t.accent : t.button,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: content,
        ),
      ),
    );
  }
}

class _AlgebraTabView extends StatelessWidget {
  const _AlgebraTabView({required this.tab, required this.onPick});

  final AlgebraTab tab;
  final ValueChanged<MathPick> onPick;

  @override
  Widget build(BuildContext context) {
    final tools = AlgebraCatalog.inTab(tab);
    final templates = [
      for (final d in StampCatalog.inAlgebra(tab)) StampPick(d),
      if (tab == AlgebraTab.functions)
        for (final id in _functionShortcuts) StampPick(StampCatalog.byId(id)!),
    ];
    final sections = <Widget>[
      for (final s in AlgebraSection.values)
        if (s != AlgebraSection.templates)
          _Section(
            title: s.title,
            picks: [
              for (final d in tools)
                if (d.section == s) AlgebraPick(d),
            ],
            onPick: onPick,
          ),
      _Section(
        title: tab == AlgebraTab.functions
            ? '${AlgebraSection.templates.title} · lối tắt Hệ trục Oxy'
            : AlgebraSection.templates.title,
        picks: templates,
        onPick: onPick,
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        for (final s in sections) ...[s, const SizedBox(height: 4)],
      ],
    );
  }
}

class _GroupView extends StatelessWidget {
  const _GroupView({required this.group, required this.onPick});

  final StampGroup group;
  final ValueChanged<MathPick> onPick;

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
            picks: [for (final d in defs) StampPick(d)],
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
          picks: [
            for (final d in defs)
              if (d.basic) StampPick(d)
          ],
          onPick: onPick,
        ),
        _Section(
          title: 'Chi tiết (chuẩn đề thi)',
          picks: [
            for (final d in defs)
              if (!d.basic) StampPick(d)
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
    required this.picks,
    required this.onPick,
    this.showGroup = false,
  });

  final String title;
  final List<MathPick> picks;
  final ValueChanged<MathPick> onPick;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    if (picks.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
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
              for (final p in picks)
                switch (p) {
                  StampPick(:final def) => StampTile(
                      def: def, onTap: () => onPick(p), showGroup: showGroup),
                  AlgebraPick(:final def) => AlgebraTile(
                      def: def, onTap: () => onPick(p), showGroup: showGroup),
                },
            ],
          ),
        ],
      ),
    );
  }
}

/// Khung chung của một ô trong bảng: ảnh thu nhỏ + tên (2 dòng).
class _Tile extends StatelessWidget {
  const _Tile({
    required this.name,
    required this.tooltip,
    required this.preview,
    required this.onTap,
  });

  static const double width = 136;

  final String name;
  final String tooltip;
  final Widget preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    final content = Column(
      children: [
        Expanded(child: preview),
        const SizedBox(height: 4),
        SizedBox(
          height: 30,
          child: Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: small?.copyWith(height: 1.15),
          ),
        ),
      ],
    );
    const padding = EdgeInsets.fromLTRB(6, 6, 6, 4);
    if (NotetiThemeData.of(context).soft != null) {
      return RetroButton(
        width: width,
        height: 134,
        outlined: true,
        tooltip: tooltip,
        onPressed: onTap,
        padding: padding,
        child: content,
      );
    }
    return Tooltip(
      message: tooltip,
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
            child: Padding(padding: padding, child: content),
          ),
        ),
      ),
    );
  }
}

/// Ô một mẫu hình: ảnh thu nhỏ (vẽ vector thật) + tên.
class StampTile extends StatelessWidget {
  const StampTile({
    super.key,
    required this.def,
    required this.onTap,
    this.showGroup = false,
  });

  final StampDef def;
  final VoidCallback onTap;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return _Tile(
      name: def.name,
      tooltip: showGroup ? '${def.name}\n${def.sectionTitle}' : def.name,
      preview: CustomPaint(
        size: Size.infinite,
        painter: _ThumbPainter(def, color),
      ),
      onTap: onTap,
    );
  }
}

/// Ô một công cụ Đại số.
class AlgebraTile extends StatelessWidget {
  const AlgebraTile({
    super.key,
    required this.def,
    required this.onTap,
    this.showGroup = false,
  });

  final AlgebraToolDef def;
  final VoidCallback onTap;
  final bool showGroup;

  @override
  Widget build(BuildContext context) {
    return _Tile(
      name: def.name,
      tooltip: showGroup ? '${def.name}\n${def.tab.title}' : def.name,
      preview: algebraPreview(context, def),
      onTap: onTap,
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
