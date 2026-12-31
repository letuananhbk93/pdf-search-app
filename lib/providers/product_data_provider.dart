import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/product_data_models.dart';
import '../services/product_cost_lock.dart';
import '../services/product_data_repository.dart';

/// The imported PRODUCT DATA / PACKAGE DIMS data. Null until the first import.
final productDataProvider = AsyncNotifierProvider<ProductDataNotifier, ProductDataSnapshot?>(
  ProductDataNotifier.new,
);

class ProductDataNotifier extends AsyncNotifier<ProductDataSnapshot?> {
  @override
  Future<ProductDataSnapshot?> build() => ProductDataRepository().load();

  /// Saves the snapshot first; the state changes only after the save succeeded.
  Future<void> replaceAll(ProductDataSnapshot snapshot) async {
    await ProductDataRepository().save(snapshot);
    state = AsyncData(snapshot);
  }
}

enum CostCheck { unlocked, wrong, blocked }

class CostAttemptState {
  const CostAttemptState({this.failures = 0, this.blockedUntil});

  final int failures;
  final DateTime? blockedUntil;
}

/// Counts wrong COST passwords for the whole app session (not per screen), so leaving and re-entering cannot reset it.
/// Kept in memory only: a restart clears it.
final costAttemptProvider = NotifierProvider<CostAttemptNotifier, CostAttemptState>(CostAttemptNotifier.new);

class CostAttemptNotifier extends Notifier<CostAttemptState> {
  @override
  CostAttemptState build() => const CostAttemptState();

  /// Time left in the lockout at [now], or null when another attempt is allowed.
  Duration? lockoutRemaining([DateTime? now]) {
    final until = state.blockedUntil;
    final instant = now ?? DateTime.now();
    if (until == null || !instant.isBefore(until)) return null;
    return until.difference(instant);
  }

  CostCheck submit(String input, {DateTime? now}) {
    final instant = now ?? DateTime.now();
    if (lockoutRemaining(instant) != null) return CostCheck.blocked;

    // Case-sensitive, and no trimming: the password has no spaces
    if (input == costPasswordFor(instant)) {
      state = const CostAttemptState();
      return CostCheck.unlocked;
    }

    final failures = state.failures + 1;
    state = failures >= kCostMaxAttempts
        ? CostAttemptState(blockedUntil: instant.add(kCostLockout))
        : CostAttemptState(failures: failures);
    return CostCheck.wrong;
  }
}

/// The day key of the last successful unlock, or null while COST is locked.
/// autoDispose: the state is dropped when no screen watches it, so leaving PRODUCT DATA locks COST again.
final costUnlockProvider = NotifierProvider.autoDispose<CostUnlockNotifier, String?>(CostUnlockNotifier.new);

class CostUnlockNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void unlock() => state = hcmDayKey(DateTime.now());

  void lock() => state = null;

  /// Locks again when the Ho Chi Minh date has changed since the unlock.
  void expireIfNewDay() {
    if (state != null && !isCostUnlockedNow(state)) state = null;
  }
}
