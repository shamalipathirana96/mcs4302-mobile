import 'dart:convert';

/// One wristband reading, as published by sim/wearable_sim.py:
/// {"seq": 17, "t_ms": 1733565000123, "hr": 74, "acc": 9.81}
class Reading {
  Reading({required this.seq, required this.tMs, required this.hr, required this.acc});

  final int seq; // 0, 1, 2, ... (gaps = lost, repeats = duplicates)
  final int tMs; // when the reading was taken, laptop clock (ms)
  final int hr; // heart rate, beats per minute
  final double acc; // acceleration magnitude, m/s^2

  factory Reading.fromJson(String text) {
    final m = jsonDecode(text) as Map<String, dynamic>;
    return Reading(
      seq: m['seq'] as int,
      tMs: m['t_ms'] as int,
      hr: m['hr'] as int,
      acc: (m['acc'] as num).toDouble(),
    );
  }
}
