/// Week 11 settings.
///
/// Emulator: 10.0.2.2 is your laptop (Mosquitto and the backend run there).
/// Physical phone: put your laptop's IP address here instead.
const String kHost = '10.0.2.2';
const int kMqttPort = 1883;
const String kTopic = 'mcs4302/w11/band/readings';
const String kClientId = 'mcs4302-w11-phone';
const String kBaseUrl = 'http://$kHost:8000/w11';

/// Edge rule (TODO 3): heart rate above kHrLimit for kHrCount readings in a row.
const int kHrLimit = 120;
const int kHrCount = 3;

/// Gateway aggregation: one summary to the backend every kSummaryEveryS seconds.
const int kSummaryEveryS = 5;
