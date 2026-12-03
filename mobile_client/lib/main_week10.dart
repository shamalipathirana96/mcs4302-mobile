// Week 10 entry point: a launcher with a button that opens the offload lab screen.
//   flutter run --profile -t lib/main_week10.dart
import 'package:flutter/material.dart';

import 'w10/offload_lab_screen.dart';

void main() => runApp(const Week10App());

class Week10App extends StatelessWidget {
  const Week10App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Week 10',
        theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
        home: const _Home(),
      );
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Running system Â· Week 10')),
        body: Center(
          child: FilledButton.icon(
            icon: const Icon(Icons.cloud_upload),
            label: const Text('Offload lab'),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const OffloadLabScreen())),
          ),
        ),
      );
}