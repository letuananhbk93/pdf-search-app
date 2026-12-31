import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_data_models.dart';

const String _storageKey = 'product_data_snapshot_v1';

/// Stores the imported data as one JSON value, so a save either lands completely or not at all.
class ProductDataRepository {
  Future<ProductDataSnapshot?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return null;
    try {
      return ProductDataSnapshot.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Damaged or unknown data is treated as "no data imported yet"
      return null;
    }
  }

  Future<void> save(ProductDataSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_storageKey, jsonEncode(snapshot.toJson()));
    if (!saved) {
      throw StateError('The data could not be saved on this device.');
    }
  }
}
