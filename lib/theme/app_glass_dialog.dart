import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';

// Glass tokens. Radius and border match the login card; the fill is denser so table text stays readable behind it.
const double kGlassRadius = 28;
const double _glassBlur = 16;
const double _maxWidth = 520;
const double _gutter = 16;
const Color _scrim = Color(0x38000000); // black at about 22%, not blurred
const Color _fillTop = Color(0xCCFFFFFF); // white 80%
const Color _fillBottom = Color(0xC2FFFFFF); // white 76%
const Color _border = Color(0xB3FFFFFF); // white 70%
const Color _solidFill = Colors.white; // used when kGlassDialogsEnabled is false
const Color _inputOutline = Color(0xFFD9CFC6);
const BoxShadow _shadow = BoxShadow(color: Color(0x1A000000), blurRadius: 28, offset: Offset(0, 8));

/// Opens a glass popup: fade and scale from 0.96 over 200 ms (easeOutCubic, reversed on close).
/// Closes on Esc (when the surface has focus) and on a tap outside, unless [barrierDismissible] is false.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: _scrim,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, _) => builder(dialogContext),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(curved), child: child),
      );
    },
  );
}

/// The glass panel with a header, a scrolling body and a fixed row of actions.
/// Use it as the child of [showGlassDialog]. Width and height adapt to the screen and the on-screen keyboard.
class GlassDialogSurface extends StatelessWidget {
  const GlassDialogSurface({super.key, required this.header, required this.body, this.actions = const []});

  final Widget header;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = math.min(_maxWidth, media.size.width - 2 * _gutter);
    final availableHeight = media.size.height - media.viewInsets.bottom;
    final maxHeight = math.min(media.size.height * 0.85, availableHeight - 2 * _gutter);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: maxHeight),
          child: Material(
            type: MaterialType.transparency,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): () {
                  Navigator.of(context).maybePop();
                },
              },
              child: _GlassPanel(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      header,
                      const SizedBox(height: 12),
                      Flexible(child: SingleChildScrollView(child: body)),
                      if (actions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Divider(height: 1, thickness: 1, color: Color(0x99EADFD6)),
                        const SizedBox(height: 12),
                        Wrap(alignment: WrapAlignment.end, spacing: 12, runSpacing: 8, children: actions),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Title (any widget, e.g. a SelectableText), optional caption, and a round close button on the right.
class GlassDialogHeader extends StatelessWidget {
  const GlassDialogHeader({super.key, required this.title, required this.onClose, this.caption});

  static const TextStyle titleStyle = TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.ink);

  final Widget title;
  final String? caption;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                if (caption != null) ...[
                  const SizedBox(height: 2),
                  Text(caption!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ],
            ),
          ),
        ),
        IconButton(
          // Read-only popups have no field to focus, so the close button gets focus
          autofocus: true,
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded, color: AppColors.ink),
          hoverColor: const Color(0x14000000),
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// Outlined pill button for Cancel / Close (48 px high).
class GlassSecondaryButton extends StatelessWidget {
  const GlassSecondaryButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(96, 48),
        shape: const StadiumBorder(),
        side: const BorderSide(color: _inputOutline),
        foregroundColor: AppColors.ink,
        backgroundColor: const Color(0x99FFFFFF),
      ),
      child: Text(label),
    );
  }
}

/// Filled red pill button for the main action (48 px high).
class GlassPrimaryButton extends StatelessWidget {
  const GlassPrimaryButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(96, 48),
        shape: const StadiumBorder(),
        elevation: 0,
        backgroundColor: AppColors.brand,
        foregroundColor: Colors.white,
      ),
      child: Text(label),
    );
  }
}

/// The frosted panel. With glass on it uses one BackdropFilter, clipped to the rounded shape. Off, it is solid white.
class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(kGlassRadius);
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: kGlassDialogsEnabled ? null : _solidFill,
        gradient: kGlassDialogsEnabled
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_fillTop, _fillBottom],
              )
            : null,
        borderRadius: shape,
        border: Border.all(color: _border, width: 1.5),
      ),
      child: child,
    );

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(borderRadius: shape, boxShadow: const [_shadow]),
        child: ClipRRect(
          borderRadius: shape,
          child: kGlassDialogsEnabled
              ? BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: _glassBlur, sigmaY: _glassBlur),
                  child: panel,
                )
              : panel,
        ),
      ),
    );
  }
}
