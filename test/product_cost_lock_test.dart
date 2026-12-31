import 'package:flutter_test/flutter_test.dart';
import 'package:pdf_search_app/providers/product_data_provider.dart';
import 'package:pdf_search_app/services/product_cost_lock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  test('password is TLCVIETNAM + Ho Chi Minh date as DDMMYYYY', () {
    // 1 Jan 2027 07:30 in Ho Chi Minh
    expect(costPasswordFor(DateTime.utc(2027, 1, 1, 0, 30)), 'TLCVIETNAM01012027');
    // Midnight in Ho Chi Minh is 17:00 UTC the day before
    expect(costPasswordFor(DateTime.utc(2026, 12, 31, 17, 0)), 'TLCVIETNAM01012027');
    // One minute earlier it is still 31 Dec in Ho Chi Minh
    expect(costPasswordFor(DateTime.utc(2026, 12, 31, 16, 59)), 'TLCVIETNAM31122026');
  });

  test('yesterday password is rejected; password is case-sensitive and not trimmed', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final attempts = container.read(costAttemptProvider.notifier);
    final now = DateTime.utc(2027, 1, 1, 3);

    expect(attempts.submit('TLCVIETNAM31122026', now: now), CostCheck.wrong);
    expect(attempts.submit('tlcvietnam01012027', now: now), CostCheck.wrong);
    expect(attempts.submit('TLCVIETNAM01012027 ', now: now), CostCheck.wrong);
    expect(attempts.submit('TLCVIETNAM01012027', now: now), CostCheck.unlocked);
  });

  test('five wrong attempts block everything for one minute', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final attempts = container.read(costAttemptProvider.notifier);
    final now = DateTime.utc(2027, 1, 1, 3);

    for (var i = 0; i < kCostMaxAttempts; i++) {
      expect(attempts.submit('wrong', now: now), CostCheck.wrong);
    }
    // Even the right password is refused during the lockout
    expect(attempts.submit('TLCVIETNAM01012027', now: now), CostCheck.blocked);
    expect(attempts.lockoutRemaining(now), const Duration(minutes: 1));

    final afterLockout = now.add(const Duration(minutes: 1, seconds: 1));
    expect(attempts.lockoutRemaining(afterLockout), isNull);
    expect(attempts.submit('TLCVIETNAM01012027', now: afterLockout), CostCheck.unlocked);
  });

  test('an unlock from an earlier Ho Chi Minh day is no longer valid', () {
    final yesterday = hcmDayKey(DateTime.now().subtract(const Duration(days: 2)));
    expect(isCostUnlockedNow(yesterday), isFalse);
    expect(isCostUnlockedNow(null), isFalse);
    expect(isCostUnlockedNow(hcmDayKey(DateTime.now())), isTrue);
  });
}
