import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_background_slot.dart';
import '../services/background_service.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';

/// Gear button for the Home app bar. Its menu holds the settings actions. For a new action, add an item
/// to [itemBuilder] and a case to [_onSelected].
class SettingsMenuButton extends StatelessWidget {
  const SettingsMenuButton({super.key});

  static const String _changeBackground = 'change_background';

  void _onSelected(BuildContext context, String choice) {
    switch (choice) {
      case _changeBackground:
        showChangeBackgroundDialog(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.settings_rounded),
      tooltip: 'Settings',
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      onSelected: (choice) => _onSelected(context, choice),
      itemBuilder: (context) => const [
        PopupMenuItem<String>(
          value: _changeBackground,
          child: Row(
            children: [
              Icon(Icons.wallpaper_rounded, color: AppColors.muted),
              SizedBox(width: 12),
              Text('Change background'),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opens the "Change background" dialog: one row per screen, with a thumbnail, its status, and choose / reset buttons.
Future<void> showChangeBackgroundDialog(BuildContext context) {
  return showGlassDialog<void>(
    context: context,
    builder: (_) => const _ChangeBackgroundDialog(),
  );
}

class _ChangeBackgroundDialog extends StatefulWidget {
  const _ChangeBackgroundDialog();

  @override
  State<_ChangeBackgroundDialog> createState() =>
      _ChangeBackgroundDialogState();
}

class _ChangeBackgroundDialogState extends State<_ChangeBackgroundDialog> {
  final BackgroundService _service = BackgroundService.instance;
  bool _busy = false;

  /// Runs one change at a time. Failures show a snackbar and keep the previous background.
  Future<void> _apply(
    Future<void> Function(ScaffoldMessengerState messenger) action,
  ) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action(messenger);
    } on BackgroundImageException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not open the file picker. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _choose(AppBackgroundSlot slot) {
    return _apply((messenger) async {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['webp'],
        withData: true,
        allowMultiple: false,
      );
      final file = result?.files.single;
      if (file == null) return; // Picker cancelled
      final bytes = file.bytes;
      if (bytes == null) {
        throw const BackgroundImageException(
          'Could not read the file. Please try again.',
        );
      }
      await _service.setCustom(slot, bytes, file.name);
      messenger.showSnackBar(
        const SnackBar(content: Text('Background updated')),
      );
    });
  }

  Future<void> _reset(AppBackgroundSlot slot) =>
      _apply((_) => _service.reset(slot));

  Future<void> _resetAll() {
    return _apply((messenger) async {
      await _service.resetAll();
      messenger.showSnackBar(
        const SnackBar(content: Text('All backgrounds reset')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final anyCustom = AppBackgroundSlot.values.any(_service.isCustom);
        return GlassDialogSurface(
          header: GlassDialogHeader(
            title: const Text(
              'Change background',
              style: GlassDialogHeader.titleStyle,
            ),
            onClose: () => Navigator.pop(context),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final slot in AppBackgroundSlot.values) ...[
                if (slot == AppBackgroundSlot.timeline2025)
                  const _GroupCaption('TIMELINE'),
                _SlotRow(
                  slot: slot,
                  busy: _busy,
                  onChoose: () => _choose(slot),
                  onReset: _service.isCustom(slot) ? () => _reset(slot) : null,
                ),
              ],
            ],
          ),
          actions: [
            const SizedBox(
              width: double.infinity,
              child: Text(
                'Only .webp images. Saved on this device only.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            TextButton(
              onPressed: _busy || !anyCustom ? null : _resetAll,
              child: const Text('Reset all'),
            ),
            GlassPrimaryButton(
              label: 'Close',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      },
    );
  }
}

class _GroupCaption extends StatelessWidget {
  const _GroupCaption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.slot,
    required this.busy,
    required this.onChoose,
    required this.onReset,
  });

  final AppBackgroundSlot slot;
  final bool busy;
  final VoidCallback onChoose;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final service = BackgroundService.instance;
    final fileName = service.customFileName(slot);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 72,
              height: 44,
              child: Image(
                image: service.imageFor(slot, cacheWidth: 160),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) =>
                    const ColoredBox(color: AppColors.placeholder),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.displayName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  fileName == null ? 'Default' : 'Custom: $fileName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Tooltip(
                      message: 'Choose a .webp image for ${slot.displayName}',
                      child: OutlinedButton(
                        onPressed: busy ? null : onChoose,
                        child: const Text('Choose image'),
                      ),
                    ),
                    Tooltip(
                      message: 'Reset ${slot.displayName} to the default image',
                      child: TextButton(
                        onPressed: busy ? null : onReset,
                        child: const Text('Reset'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
