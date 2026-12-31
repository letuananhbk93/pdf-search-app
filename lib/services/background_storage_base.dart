import 'dart:typed_data';

/// Keeps custom background images on this device. One entry per slot, keyed by the slot id.
abstract interface class BackgroundStorage {
  /// The saved bytes for [key], or null when nothing is saved.
  Future<Uint8List?> read(String key);

  /// Saves [bytes] for [key], replacing any earlier entry.
  Future<void> write(String key, Uint8List bytes);

  /// Removes the entry for [key]. Does nothing when there is none.
  Future<void> delete(String key);
}
