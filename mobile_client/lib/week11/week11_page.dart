import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mqtt_client/mqtt_client.dart';

import 'api.dart';
import 'clock_sync.dart';
import 'config.dart';
import 'edge_rule.dart';
import 'mqtt_service.dart';
import 'reading.dart';
import 'run_stats.dart';
import 'summary_buffer.dart';

/// Week 11 screen: the phone as the wristband's gateway, with a measurement panel.
/// You do not need to change this file.
class Week11Page extends StatefulWidget {
  const Week11Page({super.key});

  @override
  State<Week11Page> createState() => _Week11PageState();
}

class _Week11PageState extends State<Week11Page> {
  final _api = Api();
  final _clock = ClockSync();
  final _mqtt = MqttService();
  final _stats = RunStats();
  final _rule = HeartRateRule();
  final _buffer = SummaryBuffer();

  static const _qosLevels = [
    MqttQos.atMostOnce, // 0
    MqttQos.atLeastOnce, // 1
    MqttQos.exactlyOnce, // 2
  ];

  int _qos = 1;
  bool _busy = false;
  String _status = 'Not connected';
  int _alerts = 0;
  int _summaries = 0;
  int _lastHr = 0;
  Timer? _summaryTimer;
  final List<String> _log = [];

  /// New run: reset everything, line up the clocks, connect and subscribe.
  Future<void> _start() async {
    setState(() {
      _busy = true;
      _status = 'Starting...';
    });
    try {
      await _stop(quiet: true);
      _stats.reset();
      _rule.reset();
      _buffer.take();
      _alerts = 0;
      _summaries = 0;
      _lastHr = 0;
      _log.clear();
      await _api.reset();
      await _clock.sync(_api);
      await _mqtt.connect(_qosLevels[_qos], _onText);
      _summaryTimer = Timer.periodic(
          const Duration(seconds: kSummaryEveryS), (_) => _sendSummary());
      _addLog('Subscribed to $kTopic at QoS $_qos');
      _status = 'Connected at QoS $_qos. Now start the wristband simulator.';
    } on UnimplementedError catch (e) {
      _status = e.message ?? 'Not implemented yet';
    } catch (e) {
      _status = 'Error: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _stop({bool quiet = false}) async {
    _summaryTimer?.cancel();
    _summaryTimer = null;
    await _mqtt.disconnect();
    if (!quiet) {
      await _sendSummary(); // flush the last few readings
      if (mounted) setState(() => _status = 'Stopped');
    }
  }

  /// Every message from the broker arrives here.
  void _onText(String text) {
    Reading r;
    try {
      r = Reading.fromJson(text);
    } catch (_) {
      _addLog('Ignored a message that is not a reading');
      return;
    }
    final isNew = _stats.record(r, _clock.laptopNowMs()); // TODO 2
    if (!isNew) {
      _refresh();
      return;
    }
    _lastHr = r.hr;
    _buffer.add(r);
    if (_rule.check(r)) {
      // TODO 3
      _alerts++;
      _addLog('ALERT: heart rate ${r.hr} bpm at seq ${r.seq}');
      _api
          .postAlert({'seq': r.seq, 'hr': r.hr, 't_ms': r.tMs})
          .catchError((Object e) => _addLog('Alert upload failed: $e'));
    }
    _refresh();
  }

  /// Gateway aggregation: one summary to the server every kSummaryEveryS seconds.
  Future<void> _sendSummary() async {
    final s = _buffer.take();
    if (s == null) return;
    try {
      await _api.postSummary(s);
      _summaries++;
    } catch (e) {
      _addLog('Summary upload failed: $e');
    }
    _refresh();
  }

  void _addLog(String line) {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    _log.insert(0, '${two(n.hour)}:${two(n.minute)}:${two(n.second)}  $line');
    if (_log.length > 8) _log.removeLast();
    _refresh();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _summaryTimer?.cancel();
    _mqtt.disconnect();
    super.dispose();
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 16)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      appBar: AppBar(title: const Text('Week 11: phone as wearable gateway')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            const Text('Subscribe at QoS '),
            DropdownButton<int>(
              value: _qos,
              items: [0, 1, 2]
                  .map((q) => DropdownMenuItem<int>(value: q, child: Text('$q')))
                  .toList(),
              onChanged: _busy ? null : (q) => setState(() => _qos = q ?? 1),
            ),
            const Spacer(),
            ElevatedButton(
                onPressed: _busy ? null : _start, child: const Text('New run')),
            const SizedBox(width: 8),
            OutlinedButton(
                onPressed: _busy ? null : () => _stop(), child: const Text('Stop')),
          ]),
          const SizedBox(height: 8),
          Text(_status, style: const TextStyle(fontWeight: FontWeight.bold)),
          const Divider(),
          _row('MQTT connected', _mqtt.connected ? 'yes' : 'no'),
          _row('Clock offset', '${_clock.offsetMs} ms (±${(_clock.rttMs / 2).ceil()} ms)'),
          _row('Received (unique)', '${s.unique}'),
          _row('Highest seq', '${s.maxSeq}'),
          _row('Duplicates', '${s.duplicates}'),
          _row('Missing so far', '${s.missingSoFar}'),
          _row('Latency p50 / p95 / max',
              '${s.percentile(50)} / ${s.percentile(95)} / ${s.maxLatency} ms'),
          _row('Last heart rate', '$_lastHr bpm'),
          _row('Edge alerts', '$_alerts'),
          _row('Summaries sent', '$_summaries'),
          _row('Uplink HTTP requests / readings', '${_api.uplinkRequests} / ${s.unique}'),
          const Divider(),
          const Text('Log', style: TextStyle(fontWeight: FontWeight.bold)),
          ..._log.map((l) => Text(l, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
