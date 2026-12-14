import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// One table in the COLOR TABLES sidebar. The list order is the order the tabs always had.
class ColorTableTab {
  const ColorTableTab(this.tableName, this.label, this.icon, {this.isSupplier = false});

  final String tableName;
  final String label;
  final IconData icon;
  final bool isSupplier;
}

const List<ColorTableTab> kColorTableTabs = [
  ColorTableTab('lacquer_fin', 'Lacquer FIN', Icons.format_paint_rounded),
  ColorTableTab('custom_color', 'Custom Color', Icons.palette_rounded),
  ColorTableTab('metal_fin', 'Metal FIN', Icons.hardware_rounded),
  ColorTableTab('wood_fin', 'Wood FIN', Icons.forest_rounded),
  ColorTableTab('effect_color_swatch_statistics', 'Effect Statistics', Icons.bar_chart_rounded),
  ColorTableTab('thien_hong', 'Thien Hong', Icons.storefront_rounded, isSupplier: true),
  ColorTableTab('tam_viet', 'Tam Viet', Icons.storefront_rounded, isSupplier: true),
  ColorTableTab('dinh_thieu', 'Dinh Thieu', Icons.storefront_rounded, isSupplier: true),
  ColorTableTab('mai_home', 'MaiHome', Icons.storefront_rounded, isSupplier: true),
];

const double kColorSidebarWidth = 240;

const Color _hoverFill = Color(0xFFF3ECE6);

/// Left sidebar listing the COLOR TABLES. The parent decides when it is open, pinned or hidden;
/// this widget draws it, handles the arrow / Enter / Esc keys and reports pointer enter and exit.
class ColorTablesSidebar extends StatefulWidget {
  const ColorTablesSidebar({
    super.key,
    required this.isOpen,
    required this.selectedIndex,
    required this.focusNode,
    required this.onSelect,
    required this.onEscape,
    this.updatedText,
    this.pinned,
    this.onPinToggle,
    this.onPointerEnter,
    this.onPointerExit,
  });

  final bool isOpen;
  final int selectedIndex;
  final FocusNode focusNode;
  final ValueChanged<int> onSelect;
  final VoidCallback onEscape;
  final String? updatedText;

  /// Null on touch, where there is no pin button.
  final bool? pinned;
  final VoidCallback? onPinToggle;
  final VoidCallback? onPointerEnter;
  final VoidCallback? onPointerExit;

  @override
  State<ColorTablesSidebar> createState() => _ColorTablesSidebarState();
}

class _ColorTablesSidebarState extends State<ColorTablesSidebar> {
  // Keyboard position; starts on the current table each time the sidebar opens
  late int _cursor = widget.selectedIndex;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(ColorTablesSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && (!oldWidget.isOpen || widget.selectedIndex != oldWidget.selectedIndex)) {
      _cursor = widget.selectedIndex;
    }
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChanged);
    super.dispose();
  }

  void _onFocusChanged() => setState(() {});

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final last = kColorTableTabs.length - 1;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() => _cursor = _cursor < last ? _cursor + 1 : last);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      setState(() => _cursor = _cursor > 0 ? _cursor - 1 : 0);
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      widget.onSelect(_cursor);
    } else if (key == LogicalKeyboardKey.escape) {
      widget.onEscape();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final pinned = widget.pinned;
    final keyboardActive = widget.focusNode.hasFocus;

    final items = <Widget>[];
    for (var i = 0; i < kColorTableTabs.length; i++) {
      final tab = kColorTableTabs[i];
      if (i == 0) items.add(_groupCaption('Finishes'));
      if (tab.isSupplier && (i == 0 || !kColorTableTabs[i - 1].isSupplier)) {
        items.add(const Divider(height: 24, thickness: 1, indent: 16, endIndent: 16, color: AppColors.tableBorder));
        items.add(_groupCaption('Suppliers'));
      }
      items.add(
        _SidebarItem(
          tab: tab,
          selected: i == widget.selectedIndex,
          keyboardCursor: keyboardActive && i == _cursor,
          onTap: () => widget.onSelect(i),
        ),
      );
    }

    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKey,
      child: MouseRegion(
        onEnter: (_) => widget.onPointerEnter?.call(),
        onExit: (_) => widget.onPointerExit?.call(),
        child: SafeArea(
          top: false,
          right: false,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.ivory,
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
              border: Border.all(color: AppColors.tableBorder),
              boxShadow: const [BoxShadow(color: Color(0x1F1E1A19), blurRadius: 16, offset: Offset(4, 0))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/tlc_logo.png',
                        height: 26,
                        cacheHeight: (26 * MediaQuery.devicePixelRatioOf(context)).round(),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'COLOR TABLES',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.6),
                        ),
                      ),
                      if (pinned != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: pinned ? 'Unpin sidebar' : 'Pin sidebar open',
                          icon: Icon(
                            pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                            color: pinned ? AppColors.brand : AppColors.muted,
                          ),
                          onPressed: widget.onPinToggle,
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(padding: const EdgeInsets.only(bottom: 8), children: items),
                ),
                if (widget.updatedText != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Text(
                      widget.updatedText!,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupCaption(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 16, 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  const _SidebarItem({required this.tab, required this.selected, required this.keyboardCursor, required this.onTap});

  final ColorTableTab tab;
  final bool selected;
  final bool keyboardCursor;
  final VoidCallback onTap;

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final fill = selected
        ? AppColors.brand.withValues(alpha: 0.1)
        : _hovering
        ? _hoverFill
        : Colors.transparent;
    final contentColor = selected ? AppColors.brand : AppColors.ink;

    return Semantics(
      button: true,
      selected: selected,
      label: widget.tab.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: SizedBox(
          height: 48,
          child: Stack(
            children: [
              // Red bar on the sidebar's left edge marks the selected table
              if (selected)
                const Positioned(
                  left: 0,
                  top: 8,
                  bottom: 8,
                  width: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.brand,
                      borderRadius: BorderRadius.all(Radius.circular(3)),
                    ),
                  ),
                ),
              Positioned.fill(
                left: 12,
                right: 12,
                child: Material(
                  color: fill,
                  shape: StadiumBorder(
                    side: widget.keyboardCursor
                        ? const BorderSide(color: AppColors.brand, width: 1.5)
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    // Keys go to the sidebar's focus node, so the arrow keys keep working after a click
                    canRequestFocus: false,
                    hoverColor: Colors.transparent,
                    focusColor: Colors.transparent,
                    onTap: widget.onTap,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16, right: 12),
                      child: Row(
                        children: [
                          Icon(widget.tab.icon, size: 20, color: selected ? AppColors.brand : AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.tab.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                color: contentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
