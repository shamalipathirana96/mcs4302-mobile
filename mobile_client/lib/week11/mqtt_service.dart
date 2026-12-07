import 'dart:async';

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import 'config.dart';

/// The phone's connection to the broker (the phone acts as the wearable's gateway).
class MqttService {
  MqttServerClient? _client;
  StreamSubscription? _updates;

  bool get connected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  /// Connect to the broker at [kHost]:[kMqttPort], subscribe to [kTopic] at [qos],
  /// and pass the text of every message to [onText].
  Future<void> connect(MqttQos qos, void Function(String text) onText) async {
    await disconnect();

    // TODO 1: connect the phone to the broker and subscribe.
    //   1. Create the client:  MqttServerClient(kHost, kClientId), then set .port = kMqttPort
    //   2. Use MQTT 3.1.1 (setProtocolV311()) and keepAlivePeriod = 20
    //   3. connectionMessage = MqttConnectMessage().withClientIdentifier(kClientId).startClean()
    //   4. await client.connect(); throw an Exception unless
    //      client.connectionStatus?.state == MqttConnectionState.connected
    //   5. _client = client; then _listen(onText);   (listen BEFORE subscribing)
    //   6. Wait for the broker's SUBACK (a sent SUBSCRIBE is not yet a confirmed one):
    //      a. create a Completer<void>;
    //      b. FIRST set client.onSubscribed to complete it when the topic is kTopic;
    //      c. THEN call client.subscribe(kTopic, qos);
    //      d. await the completer's future with a 5 s timeout before returning.
    //      (dart:async is already imported.)
    final client = MqttServerClient(kHost, kClientId)..port = kMqttPort;
    client.setProtocolV311();
    client.keepAlivePeriod = 20;
    client.logging(on: false);
    client.connectionMessage =
        MqttConnectMessage().withClientIdentifier(kClientId).startClean();

    await client.connect();
    if (client.connectionStatus?.state != MqttConnectionState.connected) {
      client.disconnect();
      throw Exception('MQTT connect failed: ${client.connectionStatus}');
    }

    _client = client;
    _listen(onText); // listen BEFORE subscribing, so no early message is missed

    // Wait for the broker's SUBACK: a sent SUBSCRIBE is not yet a confirmed one.
    final subscribed = Completer<void>();
    client.onSubscribed = (String topic) {
      if (topic == kTopic && !subscribed.isCompleted) subscribed.complete();
    };
    client.subscribe(kTopic, qos);
    await subscribed.future.timeout(const Duration(seconds: 5));
  }

  /// Provided: passes the text of every received PUBLISH to [onText].
  void _listen(void Function(String text) onText) {
    _updates = _client!.updates!.listen((batch) {
      for (final m in batch) {
        final msg = m.payload as MqttPublishMessage;
        onText(MqttPublishPayload.bytesToStringAsString(msg.payload.message));
      }
    });
  }

  Future<void> disconnect() async {
    await _updates?.cancel();
    _updates = null;
    _client?.disconnect();
    _client = null;
  }
}
