import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/timeline_service.dart';
import '../models/asana_models.dart';

// Provider for incomplete colors by year
final yearIncompleteColorsProvider = FutureProvider.family<List<IncompleteColor>, int>(
  (ref, year) async {
    final service = TimelineService();
    return service.fetchIncompleteColorsByYear(year);
  },
);

// Provider for incomplete colors by PO
final poIncompleteColorsProvider = FutureProvider.family<List<IncompleteColor>, String>(
  (ref, poKey) async {
    final service = TimelineService();
    return service.fetchIncompleteColorsByPo(poKey);
  },
);

// Provider for metadata about incomplete colors
final incompleteColorsMetadataProvider = FutureProvider.family<Map<String, dynamic>, int>(
  (ref, year) async {
    final service = TimelineService();
    return service.getIncompleteColorsMetadata(year);
  },
);
