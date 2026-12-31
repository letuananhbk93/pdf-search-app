import 'package:flutter/material.dart';

import '../models/app_background_slot.dart';
import '../services/background_service.dart';
import '../theme/app_theme.dart';

const Duration _fadeDuration = Duration(milliseconds: 250);

/// Paints the slot's image once behind [child]. A null [slot] (for example a TIMELINE year without an image)
/// shows the neutral background only. The image cross-fades when the slot changes.
class ScreenBackground extends StatefulWidget {
  const ScreenBackground({super.key, required this.slot, required this.child});

  final AppBackgroundSlot? slot;
  final Widget child;

  @override
  State<ScreenBackground> createState() => _ScreenBackgroundState();
}

class _ScreenBackgroundState extends State<ScreenBackground> {
  AppBackgroundSlot? _precached;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _precache();
  }

  @override
  void didUpdateWidget(ScreenBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    _precache();
  }

  /// Decodes only the image of the current screen. The other slots load when they are shown.
  void _precache() {
    final slot = widget.slot;
    if (slot == null || slot == _precached) return;
    _precached = slot;
    precacheImage(
      BackgroundService.instance.imageFor(slot),
      context,
      onError: (_, _) {},
    );
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    return ListenableBuilder(
      listenable: BackgroundService.instance,
      builder: (context, _) {
        final provider = slot == null
            ? null
            : BackgroundService.instance.imageFor(slot);
        return Stack(
          fit: StackFit.expand,
          children: [
            // The background is painted once, behind everything else. RepaintBoundary keeps scrolling content from repainting it.
            RepaintBoundary(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: AppColors.ivory),
                  AnimatedSwitcher(
                    duration: _fadeDuration,
                    child: provider == null
                        ? const SizedBox.shrink(key: ValueKey('none'))
                        : _BackgroundImage(
                            key: ValueKey(provider),
                            provider: provider,
                          ),
                  ),
                  ColoredBox(
                    color: Colors.black.withValues(
                      alpha: kBackgroundScrimOpacity,
                    ),
                  ),
                ],
              ),
            ),
            widget.child,
          ],
        );
      },
    );
  }
}

class _BackgroundImage extends StatelessWidget {
  const _BackgroundImage({super.key, required this.provider});

  final ImageProvider provider;

  @override
  Widget build(BuildContext context) {
    // SizedBox.expand: the switcher lays children out loosely, so the image must be told to fill the screen.
    return SizedBox.expand(
      child: Image(
        image: provider,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          // Fade in once the first frame is decoded. A cached image shows at once.
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: _fadeDuration,
            child: child,
          );
        },
        // A failed image leaves the neutral background, never a broken-image icon.
        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
      ),
    );
  }
}

/// A white 90% panel with the app's rounded corners. Data screens put their content on it,
/// so table text and form fields never sit directly on the background image.
class ScreenContentPanel extends StatelessWidget {
  const ScreenContentPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.contentSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
