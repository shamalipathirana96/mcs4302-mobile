// MCS4302 Week 9 Lab - SECURED APP (fixes for the findings in the starter app)
//
// Fixes:
//  - access token in flutter_secure_storage (Keystore-backed), not SharedPreferences
//  - the password is never stored; logout clears all session data
//  - no print() of credentials, tokens or keys
//  - password field: obscureText, no suggestions, no autocorrect
//  - no hard-coded API key, signing secret or API URL in the app: the token no
//    longer depends on them (a real server would sign tokens)
//  - notes have an owner column and every query is filtered by the signed-in user
//
// Run on the Android emulator:  flutter run

import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

const _secure = FlutterSecureStorage();

void main() => runApp(const SecureLabApp());

class SecureLabApp extends StatelessWidget {
  const SecureLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Secure Lab',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: const LoginScreen(),
    );
  }
}

/// Simulated server login. Returns a JWT-shaped token without needing a
/// backend, so the lab works offline. No network traffic is sent.
/// The app holds no API key or signing secret: in a real system only the
/// server has them and signs the token. Here the "signature" is random.
Future<String> fakeLogin(String user, String password) async {
  await Future.delayed(const Duration(milliseconds: 300));
  String b64(Map<String, dynamic> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final header = b64({'alg': 'none', 'typ': 'JWT'});
  final payload = b64({'sub': user, 'role': 'student'});
  final rnd = Random.secure();
  final sig = base64Url
      .encode(List<int>.generate(16, (_) => rnd.nextInt(256)))
      .replaceAll('=', '');
  return '$header.$payload.SIM$sig';
}

/// Local notes database (the Week 7 offline store), one owner per note.
class NotesDb {
  static Database? _db;

  static Future<Database> open() async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'notes.db');
    _db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        // No sample notes: each user starts with an empty list.
        await db.execute('CREATE TABLE notes(id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'owner TEXT NOT NULL, body TEXT NOT NULL)');
      },
    );
    return _db!;
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _user = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    final user = _user.text.trim();
    final token = await fakeLogin(user, _password.text);
    _password.clear(); // the password is never stored

    if (kDebugMode) debugPrint('Login succeeded'); // no user, password or token

    await _secure.write(key: 'access_token', value: token);
    await _secure.write(key: 'username', value: user);

    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => NotesScreen(username: user)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Secure Lab: Login')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: _user,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _login,
              child: Text(_busy ? 'Signing in...' : 'Sign in'),
            ),
          ],
        ),
      ),
    );
  }
}

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, required this.username});
  final String username;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _note = TextEditingController();
  List<Map<String, Object?>> _notes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await NotesDb.open();
    final rows = await db.query('notes',
        where: 'owner = ?', whereArgs: [widget.username], orderBy: 'id DESC');
    if (!mounted) return;
    setState(() => _notes = rows);
  }

  Future<void> _add() async {
    if (_note.text.trim().isEmpty) return;
    final db = await NotesDb.open();
    await db.insert('notes', {'owner': widget.username, 'body': _note.text.trim()});
    _note.clear();
    await _load();
  }

  Future<void> _logout() async {
    await _secure.deleteAll(); // token and username: all session data
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Notes for ${widget.username}'),
        actions: [
          IconButton(
              onPressed: _logout,
              tooltip: 'Sign out',
              icon: const Icon(Icons.logout)),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _note,
                    decoration:
                        const InputDecoration(labelText: 'New private note'),
                  ),
                ),
                IconButton(
                    onPressed: _add, tooltip: 'Add note', icon: const Icon(Icons.add)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final n in _notes)
                  ListTile(
                    leading: const Icon(Icons.lock),
                    title: Text('${n['body']}'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
