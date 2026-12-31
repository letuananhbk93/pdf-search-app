import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_background_slot.dart';
import 'background_storage.dart';
import 'background_storage_base.dart';

/// Largest custom image accepted.
const int kMaxBackgroundBytes = 2 * 1024 * 1024;

/// Decode width for background images. Wider files are scaled down while decoding to save memory.
const int kBackgroundCacheWidth = 1920;

/// A message for the user about a rejected or failed image.
class BackgroundImageException implements Exception {
  const BackgroundImageException(this.message);

  final String message;
}

/// Holds the custom image for each slot and tells screens which image to show. Listeners are notified on each change.
/// Custom images stay on this device only and are never loaded from a URL.
class BackgroundService extends ChangeNotifier {
  BackgroundService._(this._storage);

  static final BackgroundService instance = BackgroundService._(
    createBackgroundStorage(),
  );

  final BackgroundStorage _storage;
  final Map<AppBackgroundSlot, _CustomImage> _custom = {};

  bool isCustom(AppBackgroundSlot slot) => _custom.containsKey(slot);

  String? customFileName(AppBackgroundSlot slot) => _custom[slot]?.fileName;

  /// The slot's custom image if one is saved, otherwise the bundled default.
  ImageProvider imageFor(
    AppBackgroundSlot slot, {
    int cacheWidth = kBackgroundCacheWidth,
  }) {
    final custom = _custom[slot];
    final ImageProvider base = custom != null
        ? MemoryImage(custom.bytes)
        : AssetImage(slot.defaultAsset);
    return ResizeImage(base, width: cacheWidth);
  }

  /// Loads the saved custom images. Start it without awaiting, so the app renders with the defaults meanwhile.
  Future<void> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final slot in AppBackgroundSlot.values) {
        final bytes = await _storage.read(slot.id);
        if (bytes == null) continue;
        _custom[slot] = _CustomImage(
          bytes,
          prefs.getString(_nameKey(slot)) ?? '${slot.id}.webp',
        );
      }
    } on Object {
      // Storage is unavailable: keep the defaults.
    }
    notifyListeners();
  }

  /// Validates and saves [bytes] as the slot's background. Throws [BackgroundImageException] and keeps
  /// the previous background when the file is rejected or cannot be saved.
  Future<void> setCustom(
    AppBackgroundSlot slot,
    Uint8List bytes,
    String fileName,
  ) async {
    final error = validateBackgroundFile(fileName, bytes);
    if (error != null) throw BackgroundImageException(error);
    try {
      await _storage.write(slot.id, bytes);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_nameKey(slot), fileName);
    } on Object {
      throw const BackgroundImageException(
        'Could not save the image on this device. The previous background is kept.',
      );
    }
    _custom[slot] = _CustomImage(bytes, fileName);
    notifyListeners();
  }

  /// Goes back to the default image for [slot].
  Future<void> reset(AppBackgroundSlot slot) async {
    if (!isCustom(slot)) return;
    try {
      await _storage.delete(slot.id);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_nameKey(slot));
    } on Object {
      throw const BackgroundImageException(
        'Could not remove the image. Please try again.',
      );
    }
    _custom.remove(slot);
    notifyListeners();
  }

  /// Goes back to the default image for every slot.
  Future<void> resetAll() async {
    for (final slot in AppBackgroundSlot.values) {
      await reset(slot);
    }
  }

  static String _nameKey(AppBackgroundSlot slot) =>
      'background_name_${slot.id}';
}

/// Checks the extension and the WebP signature (RIFF....WEBP), then the size. Returns a message, or null when valid.
String? validateBackgroundFile(String fileName, Uint8List bytes) {
  final hasWebpName = fileName.toLowerCase().endsWith('.webp');
  final hasWebpSignature =
      bytes.length >= 12 &&
      _hasAscii(bytes, 0, 'RIFF') &&
      _hasAscii(bytes, 8, 'WEBP');
  if (!hasWebpName || !hasWebpSignature) return 'Please choose a .webp image.';
  if (bytes.length > kMaxBackgroundBytes) {
    return 'Image is too large. Please use a .webp under 2 MB (recommended: 1920x1080, under 500 KB).';
  }
  return null;
}

bool _hasAscii(Uint8List bytes, int offset, String text) {
  for (var i = 0; i < text.length; i++) {
    if (bytes[offset + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

class _CustomImage {
  const _CustomImage(this.bytes, this.fileName);

  final Uint8List bytes;
  final String fileName;
}
