import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';

const double kAppSideNavWidth = 240;

const double _desktopBreakpoint = 900;
const double _hotZoneWidth = 14; // desktop: pointer here opens the sidebar
const double _edgeSwipeWidth = 12; // touch: swipe right from here opens it; kept inside the table margin
const Duration _slideDuration = Duration(milliseconds: 200);
const Duration _hideDelay = Duration(milliseconds: 250);
const Color _hoverFill = Color(0xFFF3ECE6);

/// One entry in the side navigation. Items with the same [group] are listed under one caption.
class AppSideNavItem {
  const AppSideNavItem({
    required this.id,
    required this.label,
    required this.icon,
    this.group,
    this.badge,
    this.badgeAccent = false,
  });

  final String id;
  final String label;
  final IconData icon;
  final String? group;

  /// Small pill on the right, e.g. a count or "Now". Grey unless [badgeAccent] is set.
  final String? badge;
  final bool badgeAccent;
}

/// A screen with a left navigation sidebar. Desktop: hot zone on the left edge opens it on hover, pin keeps it open.
/// Touch: the app bar button, a scrim, or a swipe from the left edge opens it as an overlay.
/// The sidebar overlays the content; the content is only moved when the sidebar is pinned.
class AppSideNavLayout extends StatefulWidget {
  const AppSideNavLayout({
    super.key,
    required this.title,
    required this.pinStorageKey,
    required this.items,
    required this.selectedId,
    required this.onSelect,
    required this.appBarBuilder,
    required this.body,
    this.footerText,
  });

  /// Header text of the sidebar.
  final String title;

  /// SharedPreferences key that remembers the pin state.
  final String pinStorageKey;
  final List<AppSideNavItem> items;
  final String? selectedId;
  final ValueChanged<String> onSelect;

  /// Builds the app bar. [onToggleSidebar] is null while the sidebar is pinned, which disables a toggle button.
  final PreferredSizeWidget Function(BuildContext context, VoidCallback? onToggleSidebar) appBarBuilder;
  final Widget body;
  final String? footerText;

  @override
  State<AppSideNavLayout> createState() => _AppSideNavLayoutState();
}

class _AppSideNavLayoutState extends State<AppSideNavLayout> {
  bool _sidebarOpen = false; // open by hover or touch; pinned is separate
  bool _pinned = false; // desktop only
  bool? _usingMouse; // type of the last pointer seen; null until one is seen
  Timer? _hideTimer;
  final FocusNode _focusNode = FocusNode(debugLabel: 'app-side-nav');

  @override
  void initState() {
    super.initState();
    _loadPinned();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadPinned() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _pinned = prefs.getBool(widget.pinStorageKey) ?? false);
  }

  // Mouse layout when the last pointer was a mouse/trackpad; before any pointer, the width decides
  bool _isMouseLayout(BuildContext context) {
    return _usingMouse ?? MediaQuery.sizeOf(context).width >= _desktopBreakpoint;
  }

  void _onPointer(PointerEvent event) {
    final mouse = event.kind != PointerDeviceKind.touch;
    if (mouse != _usingMouse) setState(() => _usingMouse = mouse);
  }

  void _openSidebar() {
    _hideTimer?.cancel();
    setState(() => _sidebarOpen = true);
    // Focus after the sidebar is built, so keys (arrows, Enter, Esc) reach it
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _closeSidebar() {
    _hideTimer?.cancel();
    _focusNode.unfocus();
    setState(() => _sidebarOpen = false);
  }

  void _toggleSidebar() => _sidebarOpen ? _closeSidebar() : _openSidebar();

  // Desktop hover: entering the hot zone or the sidebar opens it, leaving both closes it after a short delay
  void _onSidebarPointerEnter() {
    if (!_isMouseLayout(context)) return;
    _hideTimer?.cancel();
    if (!_sidebarOpen) _openSidebar();
  }

  void _onSidebarPointerExit() {
    if (!_isMouseLayout(context) || _pinned) return;
    _hideTimer?.cancel();
    _hideTimer = Timer(_hideDelay, () {
      if (mounted) setState(() => _sidebarOpen = false);
    });
  }

  Future<void> _setPinned(bool pinned) async {
    setState(() {
      _pinned = pinned;
      if (pinned) {
        _hideTimer?.cancel();
        _sidebarOpen = true;
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(widget.pinStorageKey, pinned);
  }

  void _selectItem(String id) {
    setState(() {
      // Touch: the overlay closes after a pick. Desktop: it stays until the pointer leaves or Esc is pressed
      if (!_isMouseLayout(context)) _sidebarOpen = false;
    });
    if (!_isMouseLayout(context)) _focusNode.unfocus();
    widget.onSelect(id);
  }

  @override
  Widget build(BuildContext context) {
    final mouseLayout = _isMouseLayout(context);
    final pinned = mouseLayout && _pinned;
    final sidebarVisible = pinned || _sidebarOpen;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final sidebarWidth = mouseLayout ? kAppSideNavWidth : kAppSideNavWidth.clamp(0, screenWidth * 0.85).toDouble();

    return Scaffold(
      backgroundColor: AppColors.ivory,
      appBar: widget.appBarBuilder(context, pinned ? null : _toggleSidebar),
      body: Listener(
        onPointerDown: _onPointer,
        onPointerHover: _onPointer,
        child: Stack(
          children: [
            // Content: pinned on desktop, it moves right to make room for the sidebar
            AnimatedPadding(
              padding: EdgeInsets.only(left: pinned ? kAppSideNavWidth : 0),
              duration: _slideDuration,
              curve: Curves.easeOutCubic,
              child: widget.body,
            ),

            // Desktop: thin hot zone on the left edge with a small handle; hover opens the sidebar
            if (mouseLayout && !pinned)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _hotZoneWidth,
                child: MouseRegion(
                  opaque: false,
                  onEnter: (_) => _onSidebarPointerEnter(),
                  onExit: (_) => _onSidebarPointerExit(),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: IgnorePointer(
                      child: Container(
                        width: 4,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.brand.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Touch: light scrim behind the overlay sidebar; tapping it closes the sidebar
            if (!mouseLayout)
              Positioned.fill(
                child: AnimatedOpacity(
                  opacity: _sidebarOpen ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: IgnorePointer(
                    ignoring: !_sidebarOpen,
                    child: GestureDetector(
                      onTap: _closeSidebar,
                      child: const ColoredBox(color: Color(0x40000000)),
                    ),
                  ),
                ),
              ),

            // Touch: swipe right from the left edge opens the sidebar (the app bar button also does)
            if (!mouseLayout && !sidebarVisible)
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _edgeSwipeWidth,
                child: GestureDetector(
                  onHorizontalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) > 300) _openSidebar();
                  },
                ),
              ),

            // The sidebar: slides in from the left; it overlays the content and never resizes it
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: sidebarWidth,
              child: AnimatedSlide(
                offset: sidebarVisible ? Offset.zero : const Offset(-1, 0),
                duration: _slideDuration,
                curve: Curves.easeOutCubic,
                child: IgnorePointer(
                  ignoring: !sidebarVisible,
                  child: ExcludeFocus(
                    excluding: !sidebarVisible,
                    child: GestureDetector(
                      // Touch: swiping the sidebar left closes it
                      onHorizontalDragEnd: mouseLayout
                          ? null
                          : (details) {
                              if ((details.primaryVelocity ?? 0) < -300) _closeSidebar();
                            },
                      child: _SideNavPanel(
                        title: widget.title,
                        items: widget.items,
                        selectedId: widget.selectedId,
                        isOpen: sidebarVisible,
                        focusNode: _focusNode,
                        onSelect: _selectItem,
                        onEscape: () {
                          if (!pinned) _closeSidebar();
                        },
                        footerText: widget.footerText,
                        pinned: mouseLayout ? _pinned : null,
                        onPinToggle: () => _setPinned(!_pinned),
                        onPointerEnter: _onSidebarPointerEnter,
                        onPointerExit: _onSidebarPointerExit,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the sidebar: header, scrolling item list, footer. Handles the arrow / Enter / Esc keys.
class _SideNavPanel extends StatefulWidget {
  const _SideNavPanel({
    required this.title,
    required this.items,
    required this.selectedId,
    required this.isOpen,
    required this.focusNode,
    required this.onSelect,
    required this.onEscape,
    this.footerText,
    this.pinned,
    this.onPinToggle,
    this.onPointerEnter,
    this.onPointerExit,
  });

  final String title;
  final List<AppSideNavItem> items;
  final String? selectedId;
  final bool isOpen;
  final FocusNode focusNode;
  final ValueChanged<String> onSelect;
  final VoidCallback onEscape;
  final String? footerText;

  /// Null on touch, where there is no pin button.
  final bool? pinned;
  final VoidCallback? onPinToggle;
  final VoidCallback? onPointerEnter;
  final VoidCallback? onPointerExit;

  @override
  State<_SideNavPanel> createState() => _SideNavPanelState();
}

class _SideNavPanelState extends State<_SideNavPanel> {
  // Keyboard position; starts on the selected item each time the sidebar opens
  late int _cursor = _selectedIndex();

  int _selectedIndex() {
    final index = widget.items.indexWhere((item) => item.id == widget.selectedId);
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(_SideNavPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && (!oldWidget.isOpen || widget.selectedId != oldWidget.selectedId)) {
      _cursor = _selectedIndex();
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
    final last = widget.items.length - 1;
    if (key == LogicalKeyboardKey.arrowDown) {
      setState(() => _cursor = _cursor < last ? _cursor + 1 : last);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      setState(() => _cursor = _cursor > 0 ? _cursor - 1 : 0);
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (last >= 0) widget.onSelect(widget.items[_cursor].id);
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

    final rows = <Widget>[];
    for (var i = 0; i < widget.items.length; i++) {
      final item = widget.items[i];
      final previousGroup = i == 0 ? null : widget.items[i - 1].group;
      if (item.group != null && item.group != previousGroup) {
        if (i > 0) {
          rows.add(const Divider(height: 24, thickness: 1, indent: 16, endIndent: 16, color: AppColors.tableBorder));
        }
        rows.add(_groupCaption(item.group!));
      }
      rows.add(
        _SideNavItemTile(
          item: item,
          selected: item.id == widget.selectedId,
          keyboardCursor: keyboardActive && i == _cursor,
          onTap: () => widget.onSelect(item.id),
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
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(AppRadius.dialog)),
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
                      Expanded(
                        child: Text(
                          widget.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.6),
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
                  child: ListView(padding: const EdgeInsets.only(bottom: 8), children: rows),
                ),
                if (widget.footerText != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Text(
                      widget.footerText!,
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

class _SideNavItemTile extends StatefulWidget {
  const _SideNavItemTile({
    required this.item,
    required this.selected,
    required this.keyboardCursor,
    required this.onTap,
  });

  final AppSideNavItem item;
  final bool selected;
  final bool keyboardCursor;
  final VoidCallback onTap;

  @override
  State<_SideNavItemTile> createState() => _SideNavItemTileState();
}

class _SideNavItemTileState extends State<_SideNavItemTile> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final item = widget.item;
    final fill = selected
        ? AppColors.brand.withValues(alpha: 0.1)
        : _hovering
        ? _hoverFill
        : Colors.transparent;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: SizedBox(
          height: 48,
          child: Stack(
            children: [
              // Red bar on the sidebar's left edge marks the selected item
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
                          Icon(item.icon, size: 20, color: selected ? AppColors.brand : AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                                color: selected ? AppColors.brand : AppColors.ink,
                              ),
                            ),
                          ),
                          if (item.badge != null) ...[
                            const SizedBox(width: 8),
                            _SideNavBadge(text: item.badge!, accent: item.badgeAccent),
                          ],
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

class _SideNavBadge extends StatelessWidget {
  const _SideNavBadge({required this.text, required this.accent});

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: accent ? AppColors.brand.withValues(alpha: 0.1) : AppColors.placeholder,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: accent ? AppColors.brand : AppColors.muted),
      ),
    );
  }
}
