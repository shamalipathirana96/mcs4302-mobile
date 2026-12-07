import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

/// Week 11 endpoints under /w11 (the phone as a gateway to the server).
/// You do not need to change this file.
class Api {
  final http.Client _client = http.Client();
  static const _timeout = Duration(seconds: 5);

  /// HTTP requests sent to the server for this run (summaries + alerts).
  int uplinkRequests = 0;

  Uri _u(String path) => Uri.parse('$kBaseUrl$path');

  /// The laptop's clock in milliseconds.
  Future<int> serverTimeMs() async {
    final r = await _client.get(_u('/time')).timeout(_timeout);
    if (r.statusCode != 200) throw Exception('/time -> HTTP ${r.statusCode}');
    return (jsonDecode(r.body) as Map<String, dynamic>)['t_ms'] as int;
  }

  Future<void> postSummary(Map<String, dynamic> summary) => _post('/summary', summary);

  Future<void> postAlert(Map<String, dynamic> alert) => _post('/alerts', alert);

  /// Start of a run: clear the server's summaries and alerts.
  Future<void> reset() async {
    uplinkRequests = 0;
    final r = await _client.post(_u('/reset')).timeout(_timeout);
    if (r.statusCode != 200) throw Exception('/reset -> HTTP ${r.statusCode}');
  }

  Future<void> _post(String path, Map<String, dynamic> body) async {
    uplinkRequests++;
    final r = await _client
        .post(_u(path),
            headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(_timeout);
    if (r.statusCode >= 400) throw Exception('$path -> HTTP ${r.statusCode}');
  }
}
