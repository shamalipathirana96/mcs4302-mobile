import 'reading.dart';

/// Gateway aggregation: the phone collects readings and sends ONE summary every
/// few seconds instead of forwarding every reading to the server.
/// You do not need to change this file.
class SummaryBuffer {
  int _count = 0, _sumHr = 0, _maxHr = 0, _fromSeq = -1, _toSeq = -1;

  void add(Reading r) {
    if (_count == 0) _fromSeq = r.seq;
    _toSeq = r.seq;
    _count++;
    _sumHr += r.hr;
    if (r.hr > _maxHr) _maxHr = r.hr;
  }

  /// Returns the summary and empties the buffer (null if nothing arrived).
  Map<String, dynamic>? take() {
    if (_count == 0) return null;
    final s = {
      'from_seq': _fromSeq,
      'to_seq': _toSeq,
      'count': _count,
      'avg_hr': _sumHr / _count,
      'max_hr': _maxHr,
    };
    _count = 0;
    _sumHr = 0;
    _maxHr = 0;
    return s;
  }
}
