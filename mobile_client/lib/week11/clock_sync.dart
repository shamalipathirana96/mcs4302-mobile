import 'api.dart';

/// Lines up the phone clock with the laptop clock, so latency can be measured
/// across two machines (Cristian's algorithm, the idea behind NTP).
/// You do not need to change this file.
class ClockSync {
  /// Add this to phone time to get laptop time.
  int offsetMs = 0;

  /// Best round trip seen; the offset is accurate to about +/- rttMs / 2.
  int rttMs = 0;

  Future<void> sync(Api api, {int samples = 5}) async {
    int? bestRtt;
    for (var i = 0; i < samples; i++) {
      final t0 = DateTime.now().millisecondsSinceEpoch;
      final server = await api.serverTimeMs();
      final t1 = DateTime.now().millisecondsSinceEpoch;
      final rtt = t1 - t0;
      if (bestRtt == null || rtt < bestRtt) {
        bestRtt = rtt;
        offsetMs = server - (t0 + t1) ~/ 2; // assume the reply was made half-way
      }
    }
    rttMs = bestRtt ?? 0;
  }

  /// "Now" on the laptop clock.
  int laptopNowMs() => DateTime.now().millisecondsSinceEpoch + offsetMs;
}
