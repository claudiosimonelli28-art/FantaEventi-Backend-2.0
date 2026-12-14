import 'dart:async';
import 'dart:io';
import 'package:mongo_dart/mongo_dart.dart';

class DbService {
  static DbService? _instance;
  Db? _db;

  DbService._();

  static DbService get instance {
    _instance ??= DbService._();
    return _instance!;
  }

  Db get db {
    if (_db == null || !_db!.isConnected) {
      throw StateError('Database non connesso. Chiamare connect() prima.');
    }
    return _db!;
  }

  DbCollection get utentiCollection => db.collection('Utenti');
  DbCollection get eventiCollection => db.collection('Evento');
  DbCollection get bonusMalusCollection => db.collection('BonusMalus');
  DbCollection get votazioniCollection => db.collection('Votazioni');
  DbCollection get passwordResetCollection => db.collection('PasswordResetTokens');
  DbCollection get richiesteVarCollection => db.collection('RichiesteVar');
  DbCollection get notificheCollection => db.collection('Notifiche');
  DbCollection get segnalazioniCollection => db.collection('Segnalazioni');
  DbCollection get fotoEventoCollection => db.collection('FotoEvento');

  static String get geminiApiKey {
    final key = Platform.environment['GEMINI_API_KEY'];
    if (key != null && key.trim().isNotEmpty) return key.trim();
    final candidates = [
      File('.env'),
      File('../.env'),
      File('C:\\Users\\Claudio\\Desktop\\Antigravity\\Fanta_eventi2.0\\Ai\\backend\\.env'),
    ];
    for (var envFile in candidates) {
      try {
        if (envFile.existsSync()) {
          final lines = envFile.readAsLinesSync();
          for (var line in lines) {
            if (line.startsWith('GEMINI_API_KEY=')) {
              return line.substring('GEMINI_API_KEY='.length).trim();
            }
          }
        }
      } catch (_) {}
    }
    return '';
  }

  static String get brevoApiKey {
    final key = Platform.environment['BREVO_API_KEY'];
    if (key != null && key.trim().isNotEmpty) return key.trim();
    final candidates = [
      File('.env'),
      File('../.env'),
      File('C:\\Users\\Claudio\\Desktop\\Antigravity\\Fanta_eventi2.0\\Ai\\backend\\.env'),
    ];
    for (var envFile in candidates) {
      try {
        if (envFile.existsSync()) {
          final lines = envFile.readAsLinesSync();
          for (var line in lines) {
            if (line.startsWith('BREVO_API_KEY=')) {
              return line.substring('BREVO_API_KEY='.length).trim();
            }
          }
        }
      } catch (_) {}
    }
    return '';
  }

  Future<void>? _connectingFuture;
  DateTime? _lastHealthPingAt;
  bool _connectionSuspect = false;

  void markActive() {
    // Mantenuto per compatibilità con i chiamanti; il ping di salute reale usa _lastHealthPingAt.
  }

  void markConnectionSuspect() {
    _connectionSuspect = true;
    _lastHealthPingAt = null;
  }

  Future<void> ensureConnected() async {
    if (_db == null || !_db!.isConnected || _db!.state != State.open) {
      await reconnect();
      return;
    }

    // Verifica periodica reale della socket MongoDB (ogni 45s o dopo un timeout sospetto),
    // indipendente dal timer Always-On da 30s, così una socket morta lato Atlas viene rigenerata subito.
    final lastPing = _lastHealthPingAt;
    final needsPing = _connectionSuspect ||
        lastPing == null ||
        DateTime.now().difference(lastPing).inSeconds >= 45;

    if (needsPing) {
      try {
        await _db!
            .collection('Utenti')
            .findOne(where.exists('_id').fields(['_id']))
            .timeout(const Duration(seconds: 3));
        _lastHealthPingAt = DateTime.now();
        _connectionSuspect = false;
      } catch (e) {
        print('🔄 [DbService] Socket MongoDB non reattiva ($e), riconnessione immediata...');
        await reconnect();
      }
    }
  }

  Future<void> reconnect() async {
    final oldDb = _db;
    _db = null;
    _connectionSuspect = false;
    if (oldDb != null) {
      try {
        await oldDb.close().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    await connect();
  }

  Future<void> connect() async {
    if (_db != null && _db!.isConnected && _db!.state == State.open) return;
    if (_connectingFuture != null) {
      await _connectingFuture!.timeout(const Duration(seconds: 12));
      return;
    }
    _connectingFuture = _doConnect();
    try {
      await _connectingFuture;
    } finally {
      _connectingFuture = null;
    }
  }

  Future<void> _doConnect() async {
    final oldDb = _db;
    _db = null;
    if (oldDb != null) {
      try {
        await oldDb.close().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }

    String? mongoUri = Platform.environment['MONGODB_URI'];

    if (mongoUri == null || mongoUri.trim().isEmpty) {
      final candidates = [
        File('.env'),
        File('../.env'),
        File('C:\\Users\\Claudio\\Desktop\\Antigravity\\Fanta_eventi2.0\\Ai\\backend\\.env'),
      ];
      for (var envFile in candidates) {
        try {
          if (envFile.existsSync()) {
            final lines = envFile.readAsLinesSync();
            for (var line in lines) {
              if (line.startsWith('MONGODB_URI=')) {
                mongoUri = line.substring('MONGODB_URI='.length).trim();
                break;
              }
            }
            if (mongoUri != null && mongoUri.isNotEmpty) break;
          }
        } catch (_) {}
      }
    }

    if (mongoUri == null || mongoUri.trim().isEmpty) {
      throw StateError('MONGODB_URI non configurato nell\'ambiente o nel file .env');
    }

    if (!mongoUri.contains('safeAtlas=')) {
      mongoUri = mongoUri.contains('?')
          ? '$mongoUri&safeAtlas=true'
          : '$mongoUri?safeAtlas=true';
    }

    print('🔌 Connessione al tuo database MongoDB Atlas in corso...');
    final candidateDb = await Db.create(mongoUri).timeout(const Duration(seconds: 8));
    await candidateDb.open().timeout(const Duration(seconds: 8));
    _db = candidateDb;
    final now = DateTime.now();
    _lastHealthPingAt = now;
    _connectionSuspect = false;
    print('✅ Connessione a MongoDB Atlas effettuata con successo! (Database: FantaEventi)');
  }

  Future<void> close() async {
    await _db?.close();
    print('Connessione a MongoDB chiusa.');
  }
}
