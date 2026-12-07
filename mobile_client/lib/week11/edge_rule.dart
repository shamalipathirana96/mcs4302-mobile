import 'config.dart';
import 'reading.dart';

/// Edge rule on the phone: alert when heart rate stays above [kHrLimit]
/// for [kHrCount] readings in a row. One alert per episode.
class HeartRateRule {
  int above = 0; // consecutive readings above the limit
  bool alerted = false; // already alerted for this episode?

  void reset() {
    above = 0;
    alerted = false;
  }

  /// Called for every NEW reading (duplicates are filtered out before this).
  /// Return true exactly when an alert should be raised.
  bool check(Reading r) {
    if (r.hr > kHrLimit) {
      above++;
      if (above >= kHrCount && !alerted) {
        alerted = true;
        return true;
      }
      return false;
    }
    above = 0; // back to normal: a later episode can alert again
    alerted = false;
    return false;
  }
}
