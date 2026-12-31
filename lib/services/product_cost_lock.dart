// Password rule for COST: "TLCVIETNAM" + today's date as DDMMYYYY, in Asia/Ho_Chi_Minh time.
// The app has no server for this data, so the check runs on the device. See the lock notes in the summary.

const String kCostPasswordPrefix = 'TLCVIETNAM';
const int kCostMaxAttempts = 5;
const Duration kCostLockout = Duration(minutes: 1);

// Asia/Ho_Chi_Minh is UTC+7 all year (no daylight saving), so a fixed offset is exact
const Duration _hcmOffset = Duration(hours: 7);

/// [instant] as wall-clock time in Asia/Ho_Chi_Minh.
DateTime hcmTime(DateTime instant) => instant.toUtc().add(_hcmOffset);

/// The Ho Chi Minh calendar day as yyyy-MM-dd, used to tell whether an unlock is from today.
String hcmDayKey(DateTime instant) {
  final t = hcmTime(instant);
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}

/// The COST password for the Ho Chi Minh date of [instant]. Example: 1 January 2027 gives TLCVIETNAM01012027.
String costPasswordFor(DateTime instant) {
  final t = hcmTime(instant);
  return '$kCostPasswordPrefix${_two(t.day)}${_two(t.month)}${t.year}';
}

/// True when [unlockedDay] (from [hcmDayKey]) is today's day in Ho Chi Minh.
bool isCostUnlockedNow(String? unlockedDay) => unlockedDay != null && unlockedDay == hcmDayKey(DateTime.now());

String _two(int value) => value.toString().padLeft(2, '0');
