import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import '../db/db_service.dart';
import '../models/utente.dart';
import '../services/fcm_service.dart';
import '../utils/auth_token_helper.dart';
import '../utils/fanta_store_items.dart';
import '../utils/italian_time.dart';
import '../utils/nickname_helper.dart';


String _legacyHashPassword(String password) {
  const salt = 'FantaEventi2026_Secure_Salt_#99';
  final bytes = utf8.encode('$password$salt');
  return sha256.convert(bytes).toString();
}

String _computeSaltedIteratedHash(String password, String saltHex, int iterations) {
  final saltBytes = <int>[];
  for (int i = 0; i < saltHex.length; i += 2) {
    saltBytes.add(int.parse(saltHex.substring(i, i + 2), radix: 16));
  }
  final hmac = Hmac(sha256, utf8.encode('FE26_Pepper#$password'));
  List<int> block = hmac.convert(saltBytes).bytes;
  List<int> u = List<int>.from(block);
  for (int i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (int j = 0; j < block.length; j++) {
      block[j] ^= u[j];
    }
  }
  return block.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) return false;
  int diff = 0;
  for (int i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

/// Genera un hash crittografico robusto con sale casuale univoco per singolo utente (PBKDF2-HMAC-SHA256)
String hashPassword(String password) {
  const iterations = 10000;
  final rnd = Random.secure();
  final saltHex = List<int>.generate(16, (_) => rnd.nextInt(256))
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  final digestHex = _computeSaltedIteratedHash(password, saltHex, iterations);
  return 's2\$$iterations\$$saltHex\$$digestHex';
}

/// Verifica la password supportando sia il nuovo formato con sale univoco (s2$) sia il formato precedente
bool verifyPassword(String password, String storedHash) {
  if (storedHash.isEmpty) return false;
  if (storedHash.startsWith('s2\$')) {
    final parts = storedHash.split('\$');
    if (parts.length != 4) return false;
    final iterations = int.tryParse(parts[1]) ?? 10000;
    final saltHex = parts[2];
    final expectedHex = parts[3];
    if (saltHex.isEmpty || expectedHex.isEmpty) return false;
    final computedHex = _computeSaltedIteratedHash(password, saltHex, iterations);
    return _constantTimeEquals(computedHex, expectedHex);
  }
  return _constantTimeEquals(_legacyHashPassword(password), storedHash);
}

Future<bool> sendResetEmail({
  required String recipientEmail,
  required String recipientName,
  required String code,
}) async {
  final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <style>
    body { font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; background-color: #121212; color: #FFFFFF; margin: 0; padding: 20px; }
    .card { background-color: #1E1E1E; border-radius: 16px; border: 1px solid #333333; max-width: 500px; margin: 0 auto; padding: 32px; box-shadow: 0 4px 20px rgba(0,0,0,0.5); text-align: center; }
    .logo { font-size: 28px; font-weight: bold; color: #E5A93C; letter-spacing: 1px; margin-bottom: 8px; }
    .subtitle { font-size: 15px; color: #AAAAAA; margin-bottom: 24px; }
    .code-box { background-color: #2A2A2A; border: 2px dashed #E5A93C; border-radius: 12px; padding: 18px 24px; font-size: 32px; font-weight: bold; letter-spacing: 8px; color: #FFD56B; margin: 24px 0; display: inline-block; }
    .info { font-size: 13px; color: #888888; line-height: 1.6; margin-top: 16px; }
    .footer { margin-top: 32px; font-size: 12px; color: #555555; }
  </style>
</head>
<body>
  <div class="card">
    <div class="logo">🎉 FANTA-EVENTI</div>
    <div class="subtitle">Recupero della Password</div>
    <p style="color: #DDDDDD; font-size: 16px;">Ciao <b>$recipientName</b>,</p>
    <p style="color: #BBBBBB; font-size: 14px;">Abbiamo ricevuto una richiesta di reimpostazione della tua password. Usa il seguente codice a 6 cifre per procedere:</p>
    <div class="code-box">$code</div>
    <p class="info">Questo codice scadr&agrave; tra <b>15 minuti</b>.<br>Se non hai richiesto tu il recupero, puoi tranquillamente ignorare questa email.</p>
    <div class="footer">&copy; 2026 Fanta-Eventi. Tutti i diritti riservati.</div>
  </div>
</body>
</html>
''';

  // 1. Invio primario tramite Brevo API (recapito illimitato a tutti i destinatari)
  final brevoKey = DbService.brevoApiKey;
  if (brevoKey.isNotEmpty) {
    final client = HttpClient();
    try {
      final request = await client.postUrl(Uri.parse('https://api.brevo.com/v3/smtp/email'));
      request.headers.set('api-key', brevoKey);
      request.headers.set('Content-Type', 'application/json');
      request.headers.set('Accept', 'application/json');

      final payload = {
        'sender': {
          'name': 'Fanta-Eventi',
          'email': 'claudio.simonelli28@gmail.com',
        },
        'to': [
          {'email': recipientEmail, 'name': recipientName}
        ],
        'subject': '🔑 Il tuo codice di recupero Fanta-Eventi: $code',
        'htmlContent': htmlContent,
      };

      request.add(utf8.encode(jsonEncode(payload)));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      print('📧 [Brevo] Invio email a $recipientEmail - Status: ${response.statusCode} - Body: $body');
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
    } catch (e) {
      print('❌ [Brevo] Errore invio: $e');
    } finally {
      client.close();
    }
  }

  return false;
}


class UtenteController {
  static List<Map<String, dynamic>>? _cachedUtentiDocs;
  static DateTime? _lastUtentiFetch;
  static const _cacheDuration = Duration(minutes: 2);
  static final Map<String, String> _cachedAvatars = {};
  static bool _avatarsLoaded = false;

  static void invalidateCache() {
    _cachedUtentiDocs = null;
    _lastUtentiFetch = null;
  }

  static Future<void> _ensureAvatarsLoaded() async {
    if (_avatarsLoaded) return;
    try {
      final avatarDocs = await DbService.instance.utentiCollection
          .find(
            where.fields(['avatarUrl', 'foto']),
          )
          .toList()
          .timeout(const Duration(seconds: 6));
      for (var d in avatarDocs) {
        final idHex = d['_id'] is ObjectId
            ? (d['_id'] as ObjectId).oid
            : (d['_id']?.toString() ?? '');
        final av = (d['avatarUrl'] ?? d['foto'] ?? '').toString().trim();
        if (idHex.isNotEmpty && av.isNotEmpty) {
          _cachedAvatars[idHex] = av;
        }
      }
      _avatarsLoaded = true;
    } catch (e) {
      if (e is TimeoutException) {
        DbService.instance.markConnectionSuspect();
      }
      print('⚠️ [UtenteController] Errore precaricamento avatar: $e');
    }
  }

  static Future<List<Map<String, dynamic>>> getCachedUtentiDocs({bool forceRefresh = false}) async {
    final now = DateTime.now();
    if (!forceRefresh &&
        _cachedUtentiDocs != null &&
        _lastUtentiFetch != null &&
        now.difference(_lastUtentiFetch!) < _cacheDuration) {
      for (var d in _cachedUtentiDocs!) {
        final idHex = d['_id'] is ObjectId
            ? (d['_id'] as ObjectId).oid
            : (d['_id']?.toString() ?? '');
        if (idHex.isNotEmpty && _cachedAvatars.containsKey(idHex)) {
          d['avatarUrl'] = _cachedAvatars[idHex];
        }
      }
      return _cachedUtentiDocs!;
    }
    await _ensureAvatarsLoaded();
    final docs = await DbService.instance.utentiCollection.find(
      where.excludeFields(['avatarUrl', 'foto']),
    ).toList();
    for (var d in docs) {
      final idHex = d['_id'] is ObjectId
          ? (d['_id'] as ObjectId).oid
          : (d['_id']?.toString() ?? '');
      if (idHex.isNotEmpty && _cachedAvatars.containsKey(idHex)) {
        d['avatarUrl'] = _cachedAvatars[idHex];
      }
    }
    _cachedUtentiDocs = docs;
    _lastUtentiFetch = now;
    return docs;
  }

  // POST /api/login
  Future<Response> login(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final identifier = (data['username'] ?? data['email'] ?? data['nickname'])?.toString().trim();
      final password = data['password']?.toString().trim() ?? '';
      final loginFcmToken = (data['fcmToken'] ?? '').toString().trim();

      print('📥 [HTTP POST /api/login] Login per "$identifier"');

      if (identifier == null || identifier.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Inserisci il tuo Username, Nickname o Email'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final rawIdentifier = identifier;
      final cleanIdentifierLower = rawIdentifier.toLowerCase();
      final isEmailLogin = rawIdentifier.contains('@');

      final allDocs = await getCachedUtentiDocs();
      Map<String, dynamic>? doc;

      for (var d in allDocs) {
        final actualNick = (d['nickname'] ?? d['username'] ?? '').toString().trim();
        final actualUser = (d['username'] ?? '').toString().trim();
        final actualNome = (d['nome'] ?? '').toString().trim();
        final actualEmail = (d['email'] ?? '').toString().trim();

        final primaryNick = actualNick.isNotEmpty ? actualNick : (actualUser.isNotEmpty ? actualUser : actualNome);

        if (isEmailLogin) {
          if (actualEmail.toLowerCase() == cleanIdentifierLower) {
            doc = d;
            break;
          }
        } else {
          if (rawIdentifier == primaryNick ||
              rawIdentifier == actualUser ||
              rawIdentifier == actualNome ||
              (cleanIdentifierLower == 'claudio' && (primaryNick.toLowerCase() == 'cloud' || actualEmail.toLowerCase().contains('claudio.simonelli')))) {
            doc = d;
            break;
          } else if (cleanIdentifierLower == primaryNick.toLowerCase() ||
                     cleanIdentifierLower == actualUser.toLowerCase() ||
                     cleanIdentifierLower == actualNome.toLowerCase()) {
            doc = d;
            break;
          }
        }
      }

      if (doc == null) {
        print('⚠️ Utente "$rawIdentifier" non trovato nel database MongoDB.');
        return Response.notFound(
          jsonEncode({
            'error': 'Nessun utente trovato per "$rawIdentifier"',
            'notFound': true,
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final existingPassword = (doc['password'] ?? doc['passwordHash'] ?? '').toString().trim();
      final actualUsername = (doc['nome'] ?? doc['username'] ?? doc['nickname'] ?? 'Utente').toString();
      final actualEmail = (doc['email'] ?? '').toString();

      // Riconoscimento Primo Accesso: l'utente esiste ma non ha ancora una password impostata
      if (existingPassword.isEmpty) {
        print('🔑 Utente "$actualUsername" non ha ancora una password impostata. Richiedo setup iniziale.');
        return Response.ok(
          jsonEncode({
            'needsPasswordSetup': true,
            'username': actualUsername,
            'email': actualEmail,
            'message': 'Questo account richiede l\'impostazione di una password per il primo accesso.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      // Se l'utente ha la password, verifica che sia stata fornita
      if (password.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Inserisci la tua password per accedere'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (!verifyPassword(password, existingPassword)) {
        print('⛔ Password errata per l\'utente "$actualUsername"');
        return Response.forbidden(
          jsonEncode({'error': 'Password non corretta. Riprova!'}),
          headers: {'content-type': 'application/json'},
        );
      }
      final bool needsHashUpgrade = !existingPassword.startsWith('s2\$');

      // Recupera la foto profilo reale dell'utente se esclusa dalla cache
      if ((doc['avatarUrl'] == null || doc['avatarUrl'].toString().isEmpty) && doc['_id'] != null) {
        try {
          final fullDoc = await DbService.instance.utentiCollection.findOne(
            where.id(doc['_id'] as ObjectId).fields(['avatarUrl', 'foto']),
          );
          if (fullDoc != null) {
            doc['avatarUrl'] = fullDoc['avatarUrl'] ?? fullDoc['foto'] ?? '';
          }
        } catch (_) {}
      }

      final utente = Utente.fromMap(doc);
      if (utente.isBanned) {
        print('⛔ Utente "${utente.username}" è sospeso/bannato.');
        return Response.forbidden(
          jsonEncode({
            'error': 'Account sospeso. Questo profilo è stato bloccato per violazione delle linee guida della community.',
            'isBanned': true,
          }),
          headers: {'content-type': 'application/json'},
        );
      }
      print('✅ Login riuscito con password per utente: ${utente.username}');
      final sessionId = AuthTokenHelper.generateSessionId();
      final oldTokens = List<String>.from(doc['fcmTokens'] ?? [])
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty && t != loginFcmToken)
          .toList();

      // Regola "1 Profilo = 1 Dispositivo":
      // 1) Se il dispositivo corrente ha già un fcmToken, staccalo da qualunque altro profilo su cui fosse rimasto
      if (loginFcmToken.isNotEmpty) {
        await DbService.instance.utentiCollection.update(
          where.eq('fcmTokens', loginFcmToken),
          modify.pull('fcmTokens', loginFcmToken),
          multiUpdate: true,
        );
      }

      // 2) Salva il nuovo activeSessionId esclusivo, sostituisci i vecchi fcmTokens ed esegui upgrade trasparente hash con sale unico
      final newTokensList = loginFcmToken.isNotEmpty ? <String>[loginFcmToken] : <String>[];
      if (doc['_id'] is ObjectId) {
        var mod = modify.set('activeSessionId', sessionId).set('fcmTokens', newTokensList);
        if (needsHashUpgrade) {
          final upgradedHash = hashPassword(password);
          mod = mod.set('password', upgradedHash).set('passwordHash', upgradedHash);
        }
        await DbService.instance.utentiCollection.update(
          where.id(doc['_id'] as ObjectId),
          mod,
        );
      }
      invalidateCache();

      // 3) Avvisa silenziosamente in tempo reale eventuali vecchi dispositivi rimasti con l'app aperta
      if (oldTokens.isNotEmpty) {
        unawaited(
          FcmService.instance.inviaDataSilenziosaATokens(
            oldTokens,
            {
              'tipo': 'session_displaced',
              'utente': utente.nickname,
              'newSessionId': sessionId,
            },
          ),
        );
      }

      final token = AuthTokenHelper.generateToken(
        id: utente.id,
        nickname: utente.nickname,
        sessionId: sessionId,
      );
      final userJson = utente.toJson();
      userJson['fcmTokens'] = newTokensList;

      return Response.ok(
        jsonEncode({
          'message': 'Login effettuato con successo',
          'token': token,
          'sessionId': sessionId,
          'utente': userJson,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore login: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // GET /api/utenti
  Future<Response> getUtenti(Request request) async {
    try {
      print('📥 [HTTP GET /api/utenti] Recupero lista utenti dal database...');
      final docs = await getCachedUtentiDocs();
      print('📦 [MongoDB] Trovati ${docs.length} utenti nel database.');
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      final verifiedNick = AuthTokenHelper.getVerifiedNickname(request) ?? '';

      final utenti = docs.map((d) {
        final u = Utente.fromMap(d);
        final json = u.toJson();
        // Espone dati privati (email reale, cognome, lista bloccati, storico e token push) SOLO al proprietario del profilo
        final isSelf = (verifiedSub.isNotEmpty && u.id == verifiedSub) ||
            (verifiedNick.isNotEmpty && NicknameHelper.isSame(u.nickname, verifiedNick, docs));
        if (!isSelf) {
          json['fcmTokens'] = <String>[];
          json['email'] = '@${u.nickname}';
          json['cognome'] = '';
          json['utentiBloccati'] = <String>[];
          json['richiesteAmicizia'] = <Map<String, dynamic>>[];
          json['storicoVoti'] = <String>[];
          json['inventarioStore'] = <String>[];
          json['fantaSpicci'] = 0;
          json['rewardedAdsToday'] = 0;
        }
        return json;
      }).toList();

      return Response.ok(
        jsonEncode(utenti),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore recupero utenti: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/registrazione oppure POST /api/utenti
  Future<Response> creaUtente(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      
      final username = (data['username'] ?? data['nickname'] ?? data['nome'])?.toString().trim() ?? '';
      final email = data['email']?.toString().trim() ?? '';
      final password = data['password']?.toString().trim() ?? '';

      print('📥 [HTTP POST /api/registrazione] Creazione utente "$username" ($email)...');

      if (username.length < 3) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Il Nickname deve contenere almeno 3 caratteri'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (password.length < 6) {
        return Response.badRequest(
          body: jsonEncode({'error': 'La password deve contenere almeno 6 caratteri'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final formattedEmail = email.isNotEmpty ? email : '${username.toLowerCase().replaceAll(' ', '')}@fantaeventi.it';

      final allDocs = await DbService.instance.utentiCollection.find(where.excludeFields(['avatarUrl'])).toList();
      final existingLower = <String>{};
      for (var d in allDocs) {
        final uNick = (d['nickname'] ?? d['username'] ?? '').toString().trim().toLowerCase();
        final uUser = (d['username'] ?? '').toString().trim().toLowerCase();
        final uName = (d['nome'] ?? '').toString().trim().toLowerCase();
        final uEmail = (d['email'] ?? '').toString().trim().toLowerCase();
        if (uNick.isNotEmpty) existingLower.add(uNick);
        if (uUser.isNotEmpty) existingLower.add(uUser);
        if (uName.isNotEmpty) existingLower.add(uName);
        if (formattedEmail.isNotEmpty && uEmail == formattedEmail.toLowerCase()) {
          return Response.badRequest(
            body: jsonEncode({'error': 'Un account con questa Email esiste già'}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      if (existingLower.contains(username.toLowerCase())) {
        final suggestions = <String>[];
        final candidates = [
          '${username}1234',
          '${username}2026',
          '${username}99',
          '$username${username[username.length - 1]}',
          '${username}_fanta',
          'il_$username',
        ];
        for (var c in candidates) {
          if (!existingLower.contains(c.toLowerCase()) && !suggestions.contains(c)) {
            suggestions.add(c);
            if (suggestions.length >= 3) break;
          }
        }

        return Response.badRequest(
          body: jsonEncode({
            'error': 'Nome utente già utilizzato',
            'suggerimenti': suggestions,
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final hashedPassword = hashPassword(password);
      final now = DateTime.now();
      final dateFormatted = '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
      final nickClean = username.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
      final codePrefix = nickClean.length >= 3 ? nickClean.substring(0, 3) : 'FE';
      final friendCode = 'FE-$codePrefix${1000 + Random().nextInt(9000)}';
      final avatar = (data['avatarUrl'] ?? '').toString().trim();
      final sessionId = AuthTokenHelper.generateSessionId();

      final utenteMap = <String, dynamic>{
        'nome': (data['nome'] ?? '').toString().trim().isNotEmpty ? data['nome'].toString().trim() : username,
        'cognome': (data['cognome'] ?? '').toString().trim(),
        'nickname': username,
        'username': username,
        'email': formattedEmail,
        'password': hashedPassword,
        'passwordHash': hashedPassword,
        'ruolo': 'partecipante',
        'avatarUrl': avatar,
        'livello': 1,
        'xp': 100,
        'xpProssimoLivello': 2000,
        'xpTotali': 100,
        'puntiTotali': 0,
        'puntiEsperienza': 100,
        'badgeList': ['🎉 Partecipante FantaEventi'],
        'storicoVoti': <String>[],
        'codiceAmico': friendCode,
        'amici': <String>[],
        'richiesteAmicizia': <Map<String, dynamic>>[],
        'badgeVincitore': <Map<String, dynamic>>[],
        'countGiudice': 0,
        'countReMalus': 0,
        'countFantasma': 0,
        'countSbirro': 0,
        'countGiustiziere': 0,
        'haVistoGuida': false,
        'fcmTokens': <String>[],
        'activeSessionId': sessionId,
        'dataRegistrazione': dateFormatted,
        'createdAt': now.toIso8601String(),
      };

      final res = await DbService.instance.utentiCollection.insertOne(utenteMap);
      final salvato = await DbService.instance.utentiCollection.findOne(where.id(res.id as ObjectId));
      if (res.id is ObjectId && avatar.isNotEmpty) {
        _cachedAvatars[(res.id as ObjectId).oid] = avatar;
      }

      // Crea immediatamente la Notifica Ufficiale di Benvenuto alla nascita dell'account
      try {
        await DbService.instance.notificheCollection.insertOne({
          'mittente': 'Redazione FantaEventi 👑',
          'destinatario': username,
          'titolo': 'Benvenuto in FantaEventi! 🎉',
          'messaggio':
              'Ciao $username! Benvenuto nella community ufficiale di FantaEventi. Da qui riceverai tutti gli inviti ad eventi dei tuoi amici, le notifiche del F.E.A.R. e gli aggiornamenti di classifica. Puoi eliminare qualsiasi notifica toccando la \'X\' in alto a destra nella card!',
          'tipo': 'benvenuto',
          'stato': 'in_attesa',
          'letto': false,
          'data': now.toIso8601String(),
        });
      } catch (e) {
        print('⚠️ Errore creazione notifica di benvenuto iniziale per $username: $e');
      }

      invalidateCache();

      print('✅ [MongoDB] NUOVO UTENTE REGISTRATO CON PASSWORD! ID: ${res.id}');

      final nuovoUtente = Utente.fromMap(salvato!);
      final token = AuthTokenHelper.generateToken(
        id: nuovoUtente.id,
        nickname: nuovoUtente.nickname,
        sessionId: sessionId,
      );
      return Response.ok(
        jsonEncode({
          'message': 'Nuovo utente salvato automaticamente nel database MongoDB!',
          'token': token,
          'sessionId': sessionId,
          'utente': nuovoUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore creazione utente: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/imposta-password
  Future<Response> impostaPassword(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final username = (data['username'] ?? data['nickname'] ?? data['identifier'])?.toString().trim() ?? '';
      final password = data['password']?.toString().trim() ?? '';

      print('📥 [HTTP POST /api/utenti/imposta-password] Setup password per "$username"');

      if (username.isEmpty || password.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Username e password sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (password.length < 6) {
        return Response.badRequest(
          body: jsonEncode({'error': 'La password deve contenere almeno 6 caratteri'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final hashedPassword = hashPassword(password);

      final selector = where.eq('username', username)
          .or(where.eq('nickname', username))
          .or(where.eq('nome', username))
          .or(where.eq('email', username));

      final doc = await DbService.instance.utentiCollection.findOne(selector);
      if (doc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // Sicurezza critica: imposta-password è consentito SOLO ai profili storici che non hanno ancora una password.
      // Se una password è già presente, il cambio può avvenire esclusivamente tramite codice OTP email (Brevo).
      final existingPassword = (doc['password'] ?? doc['passwordHash'] ?? '').toString().trim();
      if (existingPassword.isNotEmpty) {
        return Response.forbidden(
          jsonEncode({
            'error': 'Questo profilo ha già una password impostata. Usa "Password dimenticata?" per reimpostarla via email.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final sessionId = AuthTokenHelper.generateSessionId();
      final oldTokens = List<String>.from(doc['fcmTokens'] ?? [])
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      await DbService.instance.utentiCollection.update(
        where.id(doc['_id'] as ObjectId),
        modify
            .set('password', hashedPassword)
            .set('passwordHash', hashedPassword)
            .set('activeSessionId', sessionId)
            .set('fcmTokens', <String>[]),
      );
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(doc['_id'] as ObjectId));
      final utente = Utente.fromMap(updatedDoc!);

      if (oldTokens.isNotEmpty) {
        unawaited(
          FcmService.instance.inviaDataSilenziosaATokens(
            oldTokens,
            {
              'tipo': 'session_displaced',
              'utente': utente.nickname,
              'newSessionId': sessionId,
            },
          ),
        );
      }

      final token = AuthTokenHelper.generateToken(
        id: utente.id,
        nickname: utente.nickname,
        sessionId: sessionId,
      );

      print('✅ Password impostata con successo per utente "$username"');
      return Response.ok(
        jsonEncode({
          'message': 'Password impostata con successo!',
          'token': token,
          'sessionId': sessionId,
          'utente': utente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore impostazione password: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }
  Future<Response> aggiornaAvatar(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final requestedName = (data['utente'] ?? data['username'] ?? data['nickname'])?.toString().trim() ?? '';
      final utenteName = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (requestedName.isNotEmpty ? requestedName : (verifiedCaller ?? ''));
      final avatarUrl = data['avatarUrl']?.toString().trim() ?? '';

      print('📥 [HTTP POST /api/utenti/avatar] Aggiornamento foto profilo per "$utenteName"');

      if (utenteName.isEmpty || avatarUrl.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Utente ed avatarUrl sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      final uDocs = await getCachedUtentiDocs();
      final resolvedNick = NicknameHelper.resolve(utenteName, uDocs);
      bool updatedById = false;

      for (var d in uDocs) {
        final dNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        final dIdHex = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final matchesOwner = (!isAdmin && verifiedSub.isNotEmpty && dIdHex == verifiedSub) ||
            NicknameHelper.isSame(dNick, resolvedNick, uDocs);
        if (matchesOwner && d['_id'] is ObjectId) {
          final uId = d['_id'] as ObjectId;
          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('avatarUrl', avatarUrl).set('foto', avatarUrl),
          );
          _cachedAvatars[uId.oid] = avatarUrl;
          d['avatarUrl'] = avatarUrl;
          updatedById = true;
          break;
        }
      }

      if (!updatedById) {
        final cleanName = utenteName.toLowerCase();
        final isClaudio = cleanName == 'cloud' || cleanName == 'claudio';
        final selector = isClaudio
            ? where.eq('nickname', 'Cloud').or(where.eq('nome', 'Claudio'))
            : where.eq('username', utenteName)
                 .or(where.eq('nickname', utenteName))
                 .or(where.eq('nome', utenteName));

        final targetDoc = await DbService.instance.utentiCollection.findOne(selector.fields(['_id']));
        if (targetDoc != null && targetDoc['_id'] is ObjectId) {
          final uId = targetDoc['_id'] as ObjectId;
          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('avatarUrl', avatarUrl).set('foto', avatarUrl),
          );
          _cachedAvatars[uId.oid] = avatarUrl;
        }
      }

      invalidateCache();

      print('📸 [MongoDB] Avatar salvato permanentemente in MongoDB Atlas per l\'utente "$resolvedNick"!');
      return Response.ok(
        jsonEncode({
          'success': true,
          'message': 'Avatar salvato permanentemente in MongoDB Atlas!',
          'utente': resolvedNick,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore salvataggio avatar: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // GET /api/utenti/avatar?utente=...
  Future<Response> getAvatar(Request request) async {
    try {
      final utente = (request.url.queryParameters['utente'] ?? request.url.queryParameters['nick'] ?? '').trim();
      if (utente.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'parametro utente mancante'}),
          headers: {'content-type': 'application/json'},
        );
      }
      final uDocs = await getCachedUtentiDocs();
      final resolvedNick = NicknameHelper.resolve(utente, uDocs);
      for (var d in uDocs) {
        final dNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(dNick, resolvedNick, uDocs) && d['_id'] is ObjectId) {
          final uId = d['_id'] as ObjectId;
          final cachedAv = _cachedAvatars[uId.oid];
          if (cachedAv != null && cachedAv.isNotEmpty) {
            return Response.ok(
              jsonEncode({'avatarUrl': cachedAv}),
              headers: {'content-type': 'application/json'},
            );
          }
          final fullDoc = await DbService.instance.utentiCollection.findOne(
            where.id(uId).fields(['avatarUrl', 'foto']),
          );
          final avatar = (fullDoc?['avatarUrl'] ?? fullDoc?['foto'] ?? '').toString().trim();
          if (avatar.isNotEmpty) {
            _cachedAvatars[uId.oid] = avatar;
          }
          return Response.ok(
            jsonEncode({'avatarUrl': avatar}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      final clean = utente.toLowerCase();
      final isClaudio = clean == 'claudio' || clean == 'cloud';
      final selector = isClaudio
          ? where.eq('nickname', 'Cloud').or(where.eq('nome', 'Claudio'))
          : where.eq('nickname', utente).or(where.eq('nome', utente));
      final doc = await DbService.instance.utentiCollection.findOne(
        selector.fields(['avatarUrl', 'foto', 'nickname', 'nome']),
      );
      final avatar = (doc?['avatarUrl'] ?? doc?['foto'] ?? '').toString().trim();
      if (doc != null && doc['_id'] is ObjectId && avatar.isNotEmpty) {
        _cachedAvatars[(doc['_id'] as ObjectId).oid] = avatar;
      }
      return Response.ok(
        jsonEncode({'avatarUrl': avatar}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/fcm-token
  Future<Response> registraFcmToken(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawName = (data['utente'] ?? data['username'] ?? data['nickname'])?.toString().trim() ?? '';
      final utenteName = (verifiedCaller != null && verifiedCaller.isNotEmpty) ? verifiedCaller : rawName;
      final token = data['token']?.toString().trim() ?? '';

      if (utenteName.isEmpty || token.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'utente e token obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs();
      final cleanName = NicknameHelper.resolve(utenteName, uDocs);
      Map<String, dynamic>? targetUserDoc;
      for (var u in uDocs) {
        final uNick = (u['nickname'] ?? u['username'] ?? u['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanName, uDocs)) {
          targetUserDoc = u;
          break;
        }
      }

      // Guardia "1 Profilo = 1 Dispositivo": impedisce a un vecchio dispositivo scollegato di ri-registrare il proprio token push
      if (targetUserDoc != null) {
        final dbActiveSid = (targetUserDoc['activeSessionId'] ?? '').toString().trim();
        if (dbActiveSid.isNotEmpty) {
          final reqSid = AuthTokenHelper.getVerifiedSessionId(request) ?? '';
          if (reqSid != dbActiveSid) {
            return Response(
              401,
              body: jsonEncode({
                'success': false,
                'sessionDisplaced': true,
                'error':
                    'Hai effettuato l\'accesso a questo profilo su un altro dispositivo. Per sicurezza un profilo può restare collegato su un solo dispositivo alla volta.',
              }),
              headers: {'content-type': 'application/json'},
            );
          }
        }
      }

      // Verifica dry-run con Google FCM: se il token è UNREGISTERED (es. rimasto nella cache locale del telefono),
      // lo rimuoviamo dal DB e rispondiamo 409 così l'app forza la rigenerazione di un nuovo token valido!
      final isValid = await FcmService.instance.isTokenValidOnFcm(token);
      if (!isValid) {
        await DbService.instance.utentiCollection.update(
          where.eq('fcmTokens', token),
          modify.pull('fcmTokens', token),
          multiUpdate: true,
        );
        invalidateCache();
        return Response(
          409,
          body: jsonEncode({
            'success': false,
            'tokenInvalid': true,
            'error': 'FCM token UNREGISTERED: richiesto rinnovo sul dispositivo',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      // 1) Stacca questo token fisico da qualsiasi altro utente (cambio account sullo stesso telefono)
      await DbService.instance.utentiCollection.update(
        where.eq('fcmTokens', token),
        modify.pull('fcmTokens', token),
        multiUpdate: true,
      );

      // 2) Imposta esclusivamente questo singolo token per il profilo corrente ("1 Profilo = 1 Dispositivo")
      if (targetUserDoc != null && targetUserDoc['_id'] is ObjectId) {
        await DbService.instance.utentiCollection.update(
          where.id(targetUserDoc['_id'] as ObjectId),
          modify.set('fcmTokens', <String>[token]),
        );
      }
      invalidateCache();
      return Response.ok(
        jsonEncode({'success': true, 'message': 'FCM token registrato e verificato con successo'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/fcm-token/rimuovi
  Future<Response> rimuoviFcmToken(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final token = data['token']?.toString().trim() ?? '';

      if (token.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'token obbligatorio'}),
          headers: {'content-type': 'application/json'},
        );
      }

      await DbService.instance.utentiCollection.update(
        where.eq('fcmTokens', token),
        modify.pull('fcmTokens', token),
        multiUpdate: true,
      );
      invalidateCache();
      return Response.ok(
        jsonEncode({'success': true, 'message': 'FCM token rimosso con successo'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/richiedi-reset-password
  Future<Response> richiediResetPassword(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final identifier = (data['identifier'] ?? data['email'] ?? data['username'] ?? data['nickname'])?.toString().trim();

      print('📥 [HTTP POST /api/utenti/richiedi-reset-password] Richiesta per "$identifier"');

      if (identifier == null || identifier.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Inserisci il tuo Nickname o la tua Email'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final cleanIdent = identifier.toLowerCase();
      final docs = await DbService.instance.utentiCollection.find(
      where.excludeFields(['avatarUrl', 'foto']),
    ).toList();
      Map<String, dynamic>? doc;

      for (var d in docs) {
        final uNick = (d['nickname'] ?? d['username'] ?? '').toString().trim().toLowerCase();
        final uUser = (d['username'] ?? '').toString().trim().toLowerCase();
        final uName = (d['nome'] ?? '').toString().trim().toLowerCase();
        final uEmail = (d['email'] ?? '').toString().trim().toLowerCase();
        final isClaudioAlias = (cleanIdent == 'claudio' && (uNick == 'cloud' || uName == 'cloud' || uEmail.contains('claudio.simonelli')));
        if (uNick == cleanIdent || uUser == cleanIdent || uName == cleanIdent || uEmail == cleanIdent || isClaudioAlias) {
          doc = d;
          break;
        }
      }

      if (doc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Nessun account trovato per "$identifier".'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final email = (doc['email'] ?? '').toString().trim();
      final username = (doc['nome'] ?? doc['username'] ?? doc['nickname'] ?? 'Utente').toString();

      if (email.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Nessuna email associata a questo profilo.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // Generazione codice casuale a 6 cifre (100000 - 999999)
      final random = Random.secure();
      final code = (100000 + random.nextInt(900000)).toString();
      final expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 15));

      // Salvataggio nel database temporaneo PasswordResetTokens
      await DbService.instance.passwordResetCollection.update(
        where.eq('email', email),
        {
          'email': email,
          'username': username,
          'codice': code,
          'scadenza': expiresAt.toIso8601String(),
          'tentativi': 0,
          'creatoIl': DateTime.now().toUtc().toIso8601String(),
        },
        upsert: true,
      );

      print('🔑 Codice $code generato per $username ($email). Invio email via Brevo...');

      // Invio email via Brevo
      final inviata = await sendResetEmail(
        recipientEmail: email,
        recipientName: username,
        code: code,
      );

      if (!inviata) {
        return Response.internalServerError(
          body: jsonEncode({'error': 'Errore durante l\'invio dell\'email. Riprova più tardi.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // Oscuramento parziale dell'email per la privacy (es. cla****@gmail.com)
      final parts = email.split('@');
      String maskedEmail = email;
      if (parts.length == 2) {
        final local = parts[0];
        if (local.length > 3) {
          maskedEmail = '${local.substring(0, 3)}****@${parts[1]}';
        } else {
          maskedEmail = '${local[0]}****@${parts[1]}';
        }
      }

      return Response.ok(
        jsonEncode({
          'message': 'Codice inviato con successo!',
          'email': username,
          'maskedEmail': maskedEmail,
          'username': username,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore richiediResetPassword: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/conferma-reset-password
  Future<Response> confermaResetPassword(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final emailOrIdentifier = (data['email'] ?? data['identifier'] ?? data['username'])?.toString().trim() ?? '';
      final codice = data['codice']?.toString().trim() ?? '';
      final nuovaPassword = data['nuovaPassword']?.toString().trim() ?? '';

      print('📥 [HTTP POST /api/utenti/conferma-reset-password] Verifica codice per "$emailOrIdentifier"');

      if (emailOrIdentifier.isEmpty || codice.isEmpty || nuovaPassword.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Email, codice e nuova password sono obbligatori.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (nuovaPassword.length < 6) {
        return Response.badRequest(
          body: jsonEncode({'error': 'La password deve contenere almeno 6 caratteri.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final resetToken = await DbService.instance.passwordResetCollection.findOne(
        where.eq('email', emailOrIdentifier).or(where.eq('username', emailOrIdentifier)),
      );

      if (resetToken == null) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Nessuna richiesta di recupero attiva. Richiedi un nuovo codice.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final scadenzaStr = resetToken['scadenza']?.toString() ?? '';
      final scadenza = DateTime.tryParse(scadenzaStr);
      if (scadenza == null || DateTime.now().toUtc().isAfter(scadenza)) {
        await DbService.instance.passwordResetCollection.remove(where.id(resetToken['_id'] as ObjectId));
        return Response.badRequest(
          body: jsonEncode({'error': 'Il codice di verifica è scaduto. Richiedine uno nuovo.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final tentativi = (resetToken['tentativi'] ?? 0) as int;
      if (tentativi >= 5) {
        await DbService.instance.passwordResetCollection.remove(where.id(resetToken['_id'] as ObjectId));
        return Response.badRequest(
          body: jsonEncode({'error': 'Troppi tentativi falliti. Per sicurezza richiedi un nuovo codice.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final codiceSalvato = (resetToken['codice'] ?? '').toString().trim();
      if (codiceSalvato != codice) {
        await DbService.instance.passwordResetCollection.update(
          where.id(resetToken['_id'] as ObjectId),
          modify.inc('tentativi', 1),
        );
        return Response.badRequest(
          body: jsonEncode({'error': 'Codice di verifica non corretto. Riprova.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // Codice verificato con successo! Aggiornamento password
      final targetEmail = resetToken['email']?.toString() ?? emailOrIdentifier;
      final targetUsername = resetToken['username']?.toString() ?? emailOrIdentifier;
      final hashedPassword = hashPassword(nuovaPassword);

      final userDoc = await DbService.instance.utentiCollection.findOne(
        where
            .eq('email', targetEmail)
            .or(where.eq('username', targetUsername))
            .or(where.eq('nickname', targetUsername))
            .or(where.eq('nome', targetUsername)),
      );

      if (userDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Profilo utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final newSessionId = AuthTokenHelper.generateSessionId();
      final oldTokens = List<String>.from(userDoc['fcmTokens'] ?? [])
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      await DbService.instance.utentiCollection.update(
        where.id(userDoc['_id'] as ObjectId),
        modify
            .set('password', hashedPassword)
            .set('passwordHash', hashedPassword)
            .set('activeSessionId', newSessionId)
            .set('fcmTokens', <String>[]),
      );
      invalidateCache();

      if (oldTokens.isNotEmpty) {
        final targetNick = (userDoc['nickname'] ?? userDoc['username'] ?? userDoc['nome'] ?? '').toString().trim();
        unawaited(
          FcmService.instance.inviaDataSilenziosaATokens(
            oldTokens,
            {
              'tipo': 'session_displaced',
              'utente': targetNick,
              'newSessionId': newSessionId,
            },
          ),
        );
      }

      // Elimina il token monouso
      await DbService.instance.passwordResetCollection.remove(where.id(resetToken['_id'] as ObjectId));

      print('✅ Password reimpostata con successo per l\'utente "${userDoc['username']}"!');
      return Response.ok(
        jsonEncode({
          'message': 'Password reimpostata con successo! Ora puoi accedere con la nuova password.',
          'username': userDoc['username'] ?? userDoc['nome'] ?? '',
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore confermaResetPassword: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // GET /api/utenti/check-nickname
  Future<Response> checkNickname(Request request) async {
    try {
      final nick = request.url.queryParameters['nick']?.trim() ?? request.url.queryParameters['nickname']?.trim() ?? '';
      if (nick.length < 3) {
        return Response.ok(
          jsonEncode({
            'disponibile': false,
            'messaggio': 'Il nickname deve contenere almeno 3 caratteri.',
            'suggerimenti': <String>[],
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final docs = await DbService.instance.utentiCollection.find(
      where.excludeFields(['avatarUrl', 'foto']),
    ).toList();
      final existingLower = <String>{};
      for (var d in docs) {
        final uNick = (d['nickname'] ?? d['username'] ?? '').toString().trim().toLowerCase();
        final uUser = (d['username'] ?? '').toString().trim().toLowerCase();
        final uName = (d['nome'] ?? '').toString().trim().toLowerCase();
        if (uNick.isNotEmpty) existingLower.add(uNick);
        if (uUser.isNotEmpty) existingLower.add(uUser);
        if (uName.isNotEmpty) existingLower.add(uName);
      }

      if (existingLower.contains(nick.toLowerCase())) {
        final base = nick.replaceAll(RegExp(r'\d+$'), '');
        final random = Random();
        final suggerimenti = <String>[];
        while (suggerimenti.length < 3) {
          final candidate = '${base}_${random.nextInt(90) + 10}';
          if (!existingLower.contains(candidate.toLowerCase()) && !suggerimenti.contains(candidate)) {
            suggerimenti.add(candidate);
          }
        }
        return Response.ok(
          jsonEncode({
            'disponibile': false,
            'messaggio': 'Nome utente già in uso.',
            'suggerimenti': suggerimenti,
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      return Response.ok(
        jsonEncode({
          'disponibile': true,
          'messaggio': 'Nome utente disponibile! ✨',
          'suggerimenti': <String>[],
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/utenti/elimina-account
  Future<Response> eliminaAccount(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final utenteId = data['utenteId']?.toString();
      final nickname = (data['nickname'] ?? data['username'])?.toString();
      final nome = data['nome']?.toString();

      final cleanNick = (nickname ?? '').trim().toLowerCase();
      final cleanName = (nome ?? '').trim().toLowerCase();

      final allUsers = await getCachedUtentiDocs();
      Map<String, dynamic>? targetUser;

      for (var u in allUsers) {
        final uIdStr = u['_id'] is ObjectId ? (u['_id'] as ObjectId).oid : u['_id']?.toString() ?? '';
        final uNick = (u['nickname'] ?? u['username'] ?? '').toString().trim().toLowerCase();
        final uNome = (u['nome'] ?? '').toString().trim().toLowerCase();

        if (utenteId != null && utenteId.isNotEmpty && uIdStr == utenteId) {
          targetUser = u;
          break;
        }
        if (cleanNick.isNotEmpty && (uNick == cleanNick || uNome == cleanNick)) {
          targetUser = u;
          break;
        }
        if (cleanName.isNotEmpty && (uNome == cleanName || uNick == cleanName)) {
          targetUser = u;
          break;
        }
      }

      if (targetUser != null) {
        final uId = targetUser['_id'] as ObjectId;
        final targetIdHex = uId.oid;
        final targetNick = (targetUser['nickname'] ?? targetUser['username'] ?? targetUser['nome'] ?? '').toString().trim();

        final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
        final verifiedNick = AuthTokenHelper.getVerifiedNickname(request) ?? '';
        final isAdmin = AuthTokenHelper.isAdminRequest(request);
        final isOwner = (verifiedSub.isNotEmpty && verifiedSub == targetIdHex) ||
            (verifiedNick.isNotEmpty && NicknameHelper.isSame(verifiedNick, targetNick, allUsers));

        if (!isOwner && !isAdmin) {
          return Response.forbidden(
            jsonEncode({'error': 'Non sei autorizzato a eliminare un account diverso dal tuo.'}),
            headers: {'content-type': 'application/json'},
          );
        }

        await DbService.instance.utentiCollection.remove(where.id(uId));

        final matchNames = <String>{};
        if (cleanNick.isNotEmpty) matchNames.add(cleanNick);
        if (cleanName.isNotEmpty) matchNames.add(cleanName);
        final tn = (targetUser['nickname'] ?? targetUser['username'] ?? '').toString();
        final tm = (targetUser['nome'] ?? '').toString();
        if (tn.isNotEmpty) matchNames.add(tn);
        if (tm.isNotEmpty) matchNames.add(tm);

        for (var name in matchNames) {
          try {
            await DbService.instance.notificheCollection.remove(
              where.eq('destinatario', name).or(where.eq('mittente', name)),
            );
          } catch (_) {}
        }
      }

      invalidateCache();
      return Response.ok(
        jsonEncode({'message': 'Account eliminato con successo'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Blocca un utente, rimuovendolo dagli amici e inviando la notifica
  Future<Response> bloccaUtente(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;

      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawUtente = (data['utente'] ?? data['bloccante'] ?? data['sbloccante'] ?? '').toString().trim();
      final utente = (verifiedCaller != null && verifiedCaller.isNotEmpty) ? verifiedCaller : rawUtente;
      final target = (data['target'] ?? data['bloccato'] ?? data['sbloccato'] ?? '').toString().trim();

      if (utente.isEmpty || target.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'utente e target obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs();
      final cleanUtente = NicknameHelper.resolve(utente, uDocs);
      final cleanTarget = NicknameHelper.resolve(target, uDocs);

      // 0. Verifica anti-conflitto: non è possibile bloccare un giocatore mentre si è entrambi nello stesso evento attivo (in_programma o in_corso)
      final now = ItalianTime.now();
      final evDocs = await DbService.instance.eventiCollection.find().toList();
      for (final ev in evDocs) {
        final rawStato = (ev['stato'] ?? 'in_programma').toString().trim().toLowerCase();
        if (rawStato == 'concluso' || rawStato == 'annullato') continue;

        final dtStart = ev['data'] is DateTime
            ? ev['data'] as DateTime
            : (ev['data'] != null ? DateTime.tryParse(ev['data'].toString()) ?? now : now);
        final dtEnd = ev['dataFine'] is DateTime
            ? ev['dataFine'] as DateTime
            : (ev['dataFine'] != null
                ? DateTime.tryParse(ev['dataFine'].toString()) ?? dtStart.add(const Duration(hours: 4))
                : dtStart.add(const Duration(hours: 4)));

        if (now.isAfter(dtEnd)) continue;

        final rawCreator = (ev['propostoDa'] ?? ev['creatore'] ?? '').toString().trim();
        final creatorNick = rawCreator.isNotEmpty ? NicknameHelper.resolve(rawCreator, uDocs) : '';
        final rawPart = (ev['partecipanti'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
        final rawInv = (ev['invitati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
        final rawRifiutati = (ev['rifiutati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];

        final bool haAltriPartecipanti = rawPart.any((p) =>
            p.isNotEmpty &&
            (creatorNick.isEmpty || !NicknameHelper.isSame(p, creatorNick, uDocs)) &&
            !rawRifiutati.any((r) => NicknameHelper.isSame(r, p, uDocs)));
        if (now.isAfter(dtStart) && !haAltriPartecipanti) {
          // Evento auto-annullato per mancanza partecipanti all'avvio
          continue;
        }

        bool isUserInEvent(String candidateNick) {
          if (rawRifiutati.any((r) => NicknameHelper.isSame(r, candidateNick, uDocs))) {
            return false;
          }
          if (creatorNick.isNotEmpty && NicknameHelper.isSame(creatorNick, candidateNick, uDocs)) {
            return true;
          }
          if (rawPart.any((p) => NicknameHelper.isSame(p, candidateNick, uDocs))) {
            return true;
          }
          if (!now.isAfter(dtStart) && rawInv.any((i) => NicknameHelper.isSame(i, candidateNick, uDocs))) {
            return true;
          }
          return false;
        }

        if (isUserInEvent(cleanUtente) && isUserInEvent(cleanTarget)) {
          final evTitolo = (ev['titolo'] ?? ev['nome'] ?? 'Evento').toString().trim();
          return Response(
            409,
            body: jsonEncode({
              'success': false,
              'sameEventConflict': true,
              'eventoTitolo': evTitolo,
              'error':
                  'Al momento siete entrambi nello stesso evento ("$evTitolo"), quindi non puoi bloccarlo. Una volta concluso l\'evento potrai bloccarlo.',
            }),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      // 1. Aggiorna l'utente bloccante: aggiungi a utentiBloccati e rimuovi dagli amici
      for (var uDoc in uDocs) {
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanUtente, uDocs)) {
          final uId = uDoc['_id'] as ObjectId;
          final currentBloccati = List<String>.from((uDoc['utentiBloccati'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          if (!currentBloccati.any((b) => NicknameHelper.isSame(b, cleanTarget, uDocs))) {
            currentBloccati.add(cleanTarget);
          }
          final currentAmici = List<String>.from((uDoc['amici'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          currentAmici.removeWhere((a) => NicknameHelper.isSame(a, cleanTarget, uDocs));

          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('utentiBloccati', currentBloccati).set('amici', currentAmici),
          );
          break;
        }
      }

      // 2. Rimuovi l'utente bloccante dalla lista amici del target
      for (var uDoc in uDocs) {
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanTarget, uDocs)) {
          final uId = uDoc['_id'] as ObjectId;
          final currentAmici = List<String>.from((uDoc['amici'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          currentAmici.removeWhere((a) => NicknameHelper.isSame(a, cleanUtente, uDocs));

          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('amici', currentAmici),
          );
          break;
        }
      }

      // 3. Rimuovi eventuali richieste amicizia pendenti
      try {
        final nots = await DbService.instance.notificheCollection.find(
          where.eq('tipo', 'richiesta_amicizia'),
        ).toList();
        for (var n in nots) {
          final m = (n['mittente'] ?? '').toString().trim();
          final d = (n['destinatario'] ?? '').toString().trim();
          if ((NicknameHelper.isSame(m, cleanUtente, uDocs) && NicknameHelper.isSame(d, cleanTarget, uDocs)) ||
              (NicknameHelper.isSame(m, cleanTarget, uDocs) && NicknameHelper.isSame(d, cleanUtente, uDocs))) {
            await DbService.instance.notificheCollection.remove(where.id(n['_id'] as ObjectId));
          }
        }
      } catch (_) {}

      // 4. Invia notifica di blocco al target
      final blockMsg =
          '$cleanUtente ti ha bloccato. Momentaneamente non siete più amici fino a quando $cleanUtente non ti sbloccherà.';
      final nowIso = ItalianTime.now().toIso8601String();
      await DbService.instance.notificheCollection.insertOne({
        'tipo': 'blocco_utente',
        'titolo': '🚫 Sei stato bloccato',
        'messaggio': blockMsg,
        'mittente': cleanUtente,
        'destinatario': cleanTarget,
        'data': nowIso,
        'timestamp': nowIso,
        'letto': false,
      });

      unawaited(
        FcmService.instance.inviaPushAUtenti(
          [cleanTarget],
          titolo: '🚫 Sei stato bloccato',
          messaggio: blockMsg,
          data: {'tipo': 'blocco_utente'},
        ),
      );

      invalidateCache();
      return Response.ok(
        jsonEncode({'success': true, 'message': 'Utente bloccato con successo'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Sblocca un utente precedentemente bloccato e invia la notifica
  Future<Response> sbloccaUtente(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;

      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawUtente = (data['utente'] ?? data['bloccante'] ?? data['sbloccante'] ?? '').toString().trim();
      final utente = (verifiedCaller != null && verifiedCaller.isNotEmpty) ? verifiedCaller : rawUtente;
      final target = (data['target'] ?? data['bloccato'] ?? data['sbloccato'] ?? '').toString().trim();

      if (utente.isEmpty || target.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'utente e target obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs();
      final cleanUtente = NicknameHelper.resolve(utente, uDocs);
      final cleanTarget = NicknameHelper.resolve(target, uDocs);

      // 1. Rimuovi da utentiBloccati di cleanUtente e ripristina cleanTarget tra gli amici
      for (var uDoc in uDocs) {
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanUtente, uDocs)) {
          final uId = uDoc['_id'] as ObjectId;
          final currentBloccati = List<String>.from((uDoc['utentiBloccati'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          currentBloccati.removeWhere((b) => NicknameHelper.isSame(b, cleanTarget, uDocs));

          final currentAmici = List<String>.from((uDoc['amici'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          if (!currentAmici.any((a) => NicknameHelper.isSame(a, cleanTarget, uDocs))) {
            currentAmici.add(cleanTarget);
          }

          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('utentiBloccati', currentBloccati).set('amici', currentAmici),
          );
          break;
        }
      }

      // 2. Ripristina cleanUtente tra gli amici di cleanTarget
      for (var uDoc in uDocs) {
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanTarget, uDocs)) {
          final uId = uDoc['_id'] as ObjectId;
          final currentAmici = List<String>.from((uDoc['amici'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          if (!currentAmici.any((a) => NicknameHelper.isSame(a, cleanUtente, uDocs))) {
            currentAmici.add(cleanUtente);
          }

          await DbService.instance.utentiCollection.update(
            where.id(uId),
            modify.set('amici', currentAmici),
          );
          break;
        }
      }

      // 3. Invia notifica di sblocco al target
      final unblockMsg = '$cleanUtente ti ha sbloccato. Siete di nuovo amici!';
      final nowIso = ItalianTime.now().toIso8601String();
      await DbService.instance.notificheCollection.insertOne({
        'tipo': 'sblocco_utente',
        'titolo': '🤝 Sei stato sbloccato',
        'messaggio': unblockMsg,
        'mittente': cleanUtente,
        'destinatario': cleanTarget,
        'data': nowIso,
        'timestamp': nowIso,
        'letto': false,
      });

      unawaited(
        FcmService.instance.inviaPushAUtenti(
          [cleanTarget],
          titolo: '🤝 Sei stato sbloccato',
          messaggio: unblockMsg,
          data: {'tipo': 'sblocco_utente'},
        ),
      );

      invalidateCache();
      return Response.ok(
        jsonEncode({'success': true, 'message': 'Utente sbloccato con successo'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Restituisce la lista degli utenti bloccati da un utente
  Future<Response> getUtentiBloccati(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final queryUtente = (request.url.queryParameters['utente'] ?? '').toString().trim();
      final utente = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (queryUtente.isNotEmpty ? queryUtente : (verifiedCaller ?? ''));
      if (utente.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Parametro utente obbligatorio'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs();
      final cleanUtente = NicknameHelper.resolve(utente, uDocs);

      List<String> bloccati = [];
      for (var uDoc in uDocs) {
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanUtente, uDocs)) {
          bloccati = List<String>.from((uDoc['utentiBloccati'] as List<dynamic>?)?.map((e) => e.toString()) ?? []);
          break;
        }
      }

      return Response.ok(
        jsonEncode({'bloccati': bloccati}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Segna il tutorial / guida regole come completata e accredita +100 XP una tantum (anti-farming)
  Future<Response> completaGuida(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawNick = (verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (data['utente'] ?? data['nickname'] ?? data['username'] ?? '').toString().trim();
      final bool awardXp = data['awardXp'] != false;

      if (rawNick.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'utente obbligatorio'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      final cleanNick = NicknameHelper.resolve(rawNick, uDocs);
      Map<String, dynamic>? targetDoc;
      for (var d in uDocs) {
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanNick, uDocs)) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final bool alreadyRedeemed = targetDoc['tutorialPremioRiscattato'] == true ||
          targetDoc['tutorialV3Completato'] == true ||
          targetDoc['haVistoGuida'] == true;
      final bool shouldAward = awardXp && !alreadyRedeemed;

      final curLiv = (targetDoc['livello'] as num?)?.toInt() ?? 1;
      final curXp = (targetDoc['xp'] as num?)?.toInt() ?? 100;
      final curTot = (targetDoc['xpTotali'] as num?)?.toInt() ??
          XpProgression.calcolaXpTotaliDaLivello(curLiv, curXp);

      final prog = shouldAward
          ? XpProgression.aggiungiXp(
              livelloAttuale: curLiv,
              xpLivelloAttuale: curXp,
              deltaXp: 100,
              xpTotaliAttuali: curTot,
            )
          : XpProgression.calcolaProgressione(xpTotali: curTot > 0 ? curTot : curXp);

      final badge = curLiv >= 2 ? '🎓 Pioniero FantaEventi' : '🌱 Recluta FantaEventi';

      final List<String> cleanedStorico = List<dynamic>.from(targetDoc['storicoVoti'] ?? [])
          .map((e) => e.toString())
          .where((s) => !s.toLowerCase().contains('festa di benvenuto'))
          .toList();
      if (shouldAward) {
        final now = ItalianTime.now();
        final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        cleanedStorico.insert(0, '[${now.toIso8601String().substring(0, 10)} $timeStr] Completato Tutorial Guidato (+100 XP)');
      }

      await DbService.instance.utentiCollection.update(
        where.id(uId),
        modify
          .set('haVistoGuida', true)
          .set('tutorialV3Completato', true)
          .set('tutorialPremioRiscattato', true)
          .set('livello', prog.livello)
          .set('xp', prog.xp)
          .set('xpProssimoLivello', prog.xpProssimoLivello)
          .set('xpTotali', prog.xpTotali)
          .set('storicoVoti', cleanedStorico)
          .addToSet('badgeList', badge),
      );

      // Pulizia automatica dell'evento simulato del tutorial ("Festa di Benvenuto 🎉") e relative regole di prova
      try {
        final allEv = await DbService.instance.eventiCollection.find().toList();
        for (final ev in allEv) {
          final evCreator = (ev['propostoDa'] ?? ev['creatore'] ?? '').toString().trim();
          final evTitolo = (ev['titolo'] ?? ev['nome'] ?? '').toString().trim().toLowerCase();
          final bool isTutorialEv = ev['isTutorial'] == true || evTitolo.contains('festa di benvenuto');
          if (isTutorialEv && NicknameHelper.isSame(evCreator, cleanNick, uDocs)) {
            final evObjId = ev['_id'] is ObjectId ? ev['_id'] as ObjectId : null;
            final evIdStr = evObjId != null ? evObjId.oid : (ev['_id']?.toString() ?? '');
            if (evObjId != null) {
              await DbService.instance.eventiCollection.remove(where.id(evObjId));
            }
            if (evIdStr.isNotEmpty) {
              final bmDocs = await DbService.instance.bonusMalusCollection.find(where.eq('eventoId', evIdStr)).toList();
              for (final bm in bmDocs) {
                final bmHex = bm['_id'] is ObjectId ? (bm['_id'] as ObjectId).oid : '';
                if (bmHex.isNotEmpty) {
                  await DbService.instance.votazioniCollection.remove(
                    where.eq('votazioneId', bmHex).or(where.eq('bonusId', bmHex)),
                  );
                }
              }
              await DbService.instance.votazioniCollection.remove(where.eq('eventoId', evIdStr));
              await DbService.instance.bonusMalusCollection.remove(where.eq('eventoId', evIdStr));
              await DbService.instance.notificheCollection.remove(where.eq('eventoId', evIdStr));
            }
          }
        }
      } catch (e) {
        print('⚠️ Notice pulizia evento tutorial per $cleanNick: $e');
      }

      invalidateCache();
      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      return Response.ok(
        jsonEncode({
          'success': true,
          'alreadyRedeemed': alreadyRedeemed,
          if (updatedDoc != null) 'utente': Utente.fromMap(updatedDoc).toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Accredita +10 FantaSpicci per la visione volontaria di uno spot video nel FantaStore (massimo 5 volte al giorno = 50 FantaSpicci/giorno)
  Future<Response> riscattaPremioSpot(Request request) async {
    try {
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawNick = (verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (data['utente'] ?? data['nickname'] ?? '').toString().trim();

      if (rawNick.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Utente non identificato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      final cleanNick = NicknameHelper.resolve(rawNick, uDocs);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanNick, uDocs)) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      const int maxDailyVideos = 5;
      const int rewardFsPerVideo = 10;

      final now = ItalianTime.now();
      final todayStr = now.toIso8601String().substring(0, 10);
      final savedDate = (targetDoc['dailySpotFsDate'] ?? '').toString().trim();
      final int currentCount = (savedDate == todayStr)
          ? ((targetDoc['dailySpotFsCount'] as num?)?.toInt() ?? 0)
          : 0;

      if (currentCount >= maxDailyVideos) {
        return Response(
          429,
          body: jsonEncode({
            'success': false,
            'limitReached': true,
            'rewardedAdsToday': currentCount,
            'error': 'Hai già ottenuto tutti i 5 bonus video di oggi (+50 FantaSpicci). Torna domani!',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final int curRealFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
      final int newRealFs = curRealFs + rewardFsPerVideo;

      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final logVoce = '[$todayStr $timeStr] 🪙 Spot Video FantaStore completato (+$rewardFsPerVideo FantaSpicci)';
      final currentStorico = (targetDoc['storicoVoti'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final updatedStorico = <String>[logVoce, ...currentStorico];
      if (updatedStorico.length > 80) {
        updatedStorico.removeRange(80, updatedStorico.length);
      }

      final newCount = currentCount + 1;
      var mod = modify
          .set('fantaSpicciReali', newRealFs)
          .set('fantaSpicci', newRealFs)
          .set('dailySpotFsDate', todayStr)
          .set('dailySpotFsCount', newCount)
          .set('storicoVoti', updatedStorico);
      if (targetDoc['isStoreTesterActive'] == true) {
        final curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
        mod = mod.set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + rewardFsPerVideo);
      }
      await DbService.instance.utentiCollection.update(where.id(uId), mod);

      invalidateCache();
      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }
      final updatedUtente = updatedDoc != null ? Utente.fromMap(updatedDoc) : null;

      return Response.ok(
        jsonEncode({
          'success': true,
          'deltaFantaSpicci': rewardFsPerVideo,
          'fantaSpicci': updatedUtente?.fantaSpicci ?? newRealFs,
          'rewardedAdsToday': newCount,
          'remainingToday': maxDailyVideos - newCount,
          if (updatedUtente != null) 'utente': updatedUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Sincronizza lo stato dell'abbonamento mensile "VIP No-Ads" (2,49 €/mese) e accredita +250 FantaSpicci 1 volta al mese
  Future<Response> aggiornaAbbonamentoNoAds(Request request) async {
    try {
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawNick = (verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (data['utente'] ?? data['nickname'] ?? '').toString().trim();

      if (rawNick.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Utente non identificato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final bool attivo = data['attivo'] == true;
      final String productId = (data['productId'] ?? 'no_ads_monthly').toString().trim();
      final String platform = (data['platform'] ?? '').toString().trim();
      final String purchaseId = (data['purchaseId'] ?? '').toString().trim();

      if (platform == 'admin_preview' && !AuthTokenHelper.isTesterRequest(request)) {
        return Response.forbidden(
          jsonEncode({'error': 'Modalità Tester VIP riservata esclusivamente a Cloud e Zio Gab.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      final cleanNick = NicknameHelper.resolve(rawNick, uDocs);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, cleanNick, uDocs)) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final now = ItalianTime.now();
      final nowIso = now.toIso8601String();
      final currentMonthKey = nowIso.substring(0, 7); // YYYY-MM
      final todayStr = nowIso.substring(0, 10);
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      const vipBadge = '👑 VIP No-Ads';
      const int vipMonthlyBonusFs = 250;

      final int realFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
      final List<String> realInv = Utente.extractRealInventarioFromMap(targetDoc);

      bool vipBonusGrantedNow = false;
      var mod = modify
          .set('isNoAds', attivo)
          .set('noAdsProductId', productId)
          .set('noAdsPlatform', platform)
          .set('noAdsUpdatedAt', nowIso)
          .set('fantaSpicciReali', realFs)
          .set('inventarioStoreReale', realInv);
      if (purchaseId.isNotEmpty) {
        mod = mod.set('noAdsPurchaseId', purchaseId);
      }

      if (platform == 'admin_preview') {
        // Interruttore Tester VIP (Cloud & Zio Gab): +250 FS attivi solo finché l'interruttore VIP è ON
        mod = mod.set('vipPreviewBonusFs', attivo ? vipMonthlyBonusFs : 0);
        if (attivo) {
          mod = mod.addToSet('badgeList', vipBadge);
          vipBonusGrantedNow = true;
        } else {
          mod = mod.pull('badgeList', vipBadge);
        }
      } else {
        // Abbonamento reale App Store / Google Play (2,49 €/mese)
        mod = mod.set('vipPreviewBonusFs', 0);
        if (attivo) {
          mod = mod.addToSet('badgeList', vipBadge);
          final String curEquippedTag = (targetDoc['targhettaEquipaggiata'] ?? '').toString().trim();
          if (curEquippedTag.isEmpty && FantaStoreItems.founderTagIdForNickname(cleanNick) == null) {
            mod = mod
                .set('targhettaEquipaggiata', 'tag_vip_club')
                .set('targhettaInitialized', true);
          }

          final lastGrantMonth = (targetDoc['lastVipFsGrantMonth'] ?? '').toString().trim();
          if (lastGrantMonth != currentMonthKey) {
            final int updatedRealFs = realFs + vipMonthlyBonusFs;
            final currentStorico = (targetDoc['storicoVoti'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                <String>[];
            final updatedStorico = <String>[
              '[$todayStr $timeStr] 👑 Tesoretto Mensile VIP accreditato (+$vipMonthlyBonusFs FantaSpicci 🪙)',
              ...currentStorico,
            ];
            if (updatedStorico.length > 80) {
              updatedStorico.removeRange(80, updatedStorico.length);
            }
            mod = mod
                .set('fantaSpicciReali', updatedRealFs)
                .set('fantaSpicci', updatedRealFs)
                .set('lastVipFsGrantMonth', currentMonthKey)
                .set('storicoVoti', updatedStorico);
            vipBonusGrantedNow = true;
          }
        } else {
          mod = mod.pull('badgeList', vipBadge);
        }
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'isNoAds': attivo,
          'vipBonusGranted': vipBonusGrantedNow,
          'vipBonusAmount': vipBonusGrantedNow ? vipMonthlyBonusFs : 0,
          if (updatedDoc != null) 'utente': Utente.fromMap(updatedDoc).toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Acquisto definitivo di un oggetto nel FantaStore (POST /api/utenti/store/acquista)
  Future<Response> acquistaOggettoStore(Request request) async {
    try {
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';

      if (verifiedCaller.isEmpty && verifiedSub.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String itemId = (data['itemId'] ?? '').toString().trim();
      final bool autoEquip = data['autoEquip'] == true;
      final item = FantaStoreItems.byId[itemId];
      if (item == null) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Oggetto non valido o non presente nel FantaStore.'}),
          headers: {'content-type': 'application/json'},
        );
      }
      if (item.founderOnly) {
        return Response.forbidden(
          jsonEncode({'error': 'Questa targhetta esclusiva è riservata ai Fondatori di FantaEventi.'}),
          headers: {'content-type': 'application/json'},
        );
      }
      if (item.vipOnly) {
        return Response.forbidden(
          jsonEncode({'error': 'Questo oggetto esclusivo si sblocca automaticamente con l\'abbonamento VIP No-Ads!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Profilo utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final utenteObj = Utente.fromMap(targetDoc);

      if (utenteObj.inventarioStore.contains(itemId)) {
        return Response(
          409,
          body: jsonEncode({'error': 'Possiedi già "${item.nome}" nel tuo Armadietto!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final bool isTesterModeActive =
          AuthTokenHelper.isTesterRequest(request) && utenteObj.isStoreTesterActive;

      if (!isTesterModeActive && utenteObj.livello < item.livelloRichiesto) {
        return Response.forbidden(
          jsonEncode({'error': 'Si sblocca al Livello ${item.livelloRichiesto}! Gioca eventi per salire di livello.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (utenteObj.fantaSpicci < item.prezzo) {
        final mancanti = item.prezzo - utenteObj.fantaSpicci;
        return Response.badRequest(
          body: jsonEncode({
            'error': isTesterModeActive
                ? 'FantaSpicci di test insufficienti! Ti mancano $mancanti FS (usa "+500 FS" nel box Tester).'
                : 'FantaSpicci insufficienti! Ti mancano ancora $mancanti FantaSpicci.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      var mod = modify;
      int nuovoSaldo = utenteObj.fantaSpicci - item.prezzo;
      if (nuovoSaldo < 0) nuovoSaldo = 0;

      if (isTesterModeActive) {
        final List<String> testerInv = (targetDoc['testerInventarioStore'] as List<dynamic>?)
                ?.map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toSet()
                .toList() ??
            <String>[];
        if (!testerInv.contains(itemId)) testerInv.add(itemId);
        mod = mod
            .set('testerFantaSpicci', nuovoSaldo)
            .set('testerInventarioStore', testerInv);
      } else {
        int realFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
        final String noAdsPlat = (targetDoc['noAdsPlatform'] ?? '').toString().trim();
        int vipPrevFs = utenteObj.isNoAds
            ? ((targetDoc['vipPreviewBonusFs'] as num?)?.toInt() ??
                (noAdsPlat == 'admin_preview' ? 250 : 0))
            : 0;
        if (realFs >= item.prezzo) {
          realFs -= item.prezzo;
        } else {
          final int rem = item.prezzo - realFs;
          realFs = 0;
          vipPrevFs = (vipPrevFs - rem) < 0 ? 0 : (vipPrevFs - rem);
        }

        final List<String> realInv = Utente.extractRealInventarioFromMap(targetDoc);
        if (!realInv.contains(itemId)) realInv.add(itemId);

        final now = ItalianTime.now();
        final todayStr = now.toIso8601String().substring(0, 10);
        final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        final currentStorico = List<String>.from(utenteObj.storicoVoti);
        currentStorico.insert(
          0,
          '[$todayStr $timeStr] 🛍️ Sbloccato "${item.nome}" nel FantaStore (-${item.prezzo} FantaSpicci)',
        );
        if (currentStorico.length > 80) {
          currentStorico.removeRange(80, currentStorico.length);
        }

        mod = mod
            .set('fantaSpicciReali', realFs)
            .set('vipPreviewBonusFs', vipPrevFs)
            .set('fantaSpicci', realFs + vipPrevFs)
            .set('inventarioStoreReale', realInv)
            .set('inventarioStore', realInv)
            .set('storicoVoti', currentStorico);
      }

      if (autoEquip) {
        if (item.categoria == 'accessorio') mod = mod.set('accessorioEquipaggiato', itemId);
        if (item.categoria == 'cornice') mod = mod.set('corniceEquipaggiata', itemId);
        if (item.categoria == 'targhetta') {
          mod = mod
              .set('targhettaEquipaggiata', itemId)
              .set('targhettaInitialized', true);
        }
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }
      final updatedUtente = updatedDoc != null ? Utente.fromMap(updatedDoc) : null;

      return Response.ok(
        jsonEncode({
          'success': true,
          'itemId': itemId,
          'fantaSpicci': updatedUtente?.fantaSpicci ?? nuovoSaldo,
          if (updatedUtente != null) 'utente': updatedUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Indossa o toglie un oggetto dall'Armadietto (POST /api/utenti/store/equipaggia)
  Future<Response> equipaggiaOggettoStore(Request request) async {
    try {
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';

      if (verifiedCaller.isEmpty && verifiedSub.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String categoria = (data['categoria'] ?? '').toString().trim().toLowerCase();
      final String itemId = (data['itemId'] ?? '').toString().trim();

      if (categoria != 'accessorio' && categoria != 'cornice' && categoria != 'targhetta') {
        return Response.badRequest(
          body: jsonEncode({'error': 'Categoria non valida.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Profilo utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final utenteObj = Utente.fromMap(targetDoc);

      if (itemId.isNotEmpty) {
        final item = FantaStoreItems.byId[itemId];
        if (item == null || item.categoria != categoria) {
          return Response.badRequest(
            body: jsonEncode({'error': 'Oggetto non compatibile con questa categoria.'}),
            headers: {'content-type': 'application/json'},
          );
        }
        if (item.founderOnly &&
            FantaStoreItems.founderTagIdForNickname(utenteObj.nickname) != itemId) {
          return Response.forbidden(
            jsonEncode({'error': 'Questa targhetta appartiene a un altro Fondatore.'}),
            headers: {'content-type': 'application/json'},
          );
        }
        if (item.vipOnly && !utenteObj.isNoAds) {
          return Response.forbidden(
            jsonEncode({'error': 'Oggetto riservato agli abbonati VIP attivi!'}),
            headers: {'content-type': 'application/json'},
          );
        }
        if (!utenteObj.inventarioStore.contains(itemId)) {
          return Response.forbidden(
            jsonEncode({'error': 'Devi prima sbloccare questo oggetto nel Negozio!'}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      String fieldName = 'accessorioEquipaggiato';
      if (categoria == 'cornice') fieldName = 'corniceEquipaggiata';
      if (categoria == 'targhetta') fieldName = 'targhettaEquipaggiata';

      var mod = modify.set(fieldName, itemId);
      if (categoria == 'targhetta') {
        mod = mod.set('targhettaInitialized', true);
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'categoria': categoria,
          'itemId': itemId,
          if (updatedDoc != null) 'utente': Utente.fromMap(updatedDoc).toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Comandi esclusivi Tester Ufficiali per Cloud e Zio Gab (POST /api/utenti/store/tester)
  Future<Response> azioneTesterStore(Request request) async {
    try {
      if (!AuthTokenHelper.isTesterRequest(request)) {
        return Response.forbidden(
          jsonEncode({'error': 'Funzione riservata esclusivamente ai Tester Ufficiali (Cloud e Zio Gab).'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String azione = (data['azione'] ?? 'toggle_tester').toString().trim().toLowerCase();
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Profilo Tester non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final int realFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
      final List<String> realInv = Utente.extractRealInventarioFromMap(targetDoc);
      final int curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;

      var mod = modify
          .set('fantaSpicciReali', realFs)
          .set('inventarioStoreReale', realInv);

      if (azione == 'toggle_tester') {
        final bool attivo = data['attivo'] == true;
        mod = mod.set('isStoreTesterActive', attivo);
        if (attivo && !targetDoc.containsKey('testerFantaSpicci')) {
          mod = mod.set('testerFantaSpicci', 500);
        }
      } else if (azione == 'sblocca_tutto') {
        final allPurchasableIds = FantaStoreItems.purchasableItems.map((e) => e.id).toList();
        mod = mod
            .set('isStoreTesterActive', true)
            .set('testerUnlockAll', true)
            .set('testerInventarioStore', allPurchasableIds);
      } else if (azione == 'ricarica_spicci') {
        mod = mod
            .set('isStoreTesterActive', true)
            .set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + 500);
      } else if (azione == 'reset_store' || azione == 'reset_tester') {
        mod = mod
            .set('testerUnlockAll', false)
            .set('testerInventarioStore', <String>[])
            .set('testerFantaSpicci', 500);
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'azione': azione,
          if (updatedDoc != null) 'utente': Utente.fromMap(updatedDoc).toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  static const Map<String, int> officialShopPacksFs = {
    'fs_pack_200': 200,
    'fs_pack_1500': 1500,
    'fs_pack_3000': 3000,
    'fs_pack_7000': 7000,
    'fs_pack_20000': 20000,
  };

  /// Riscatto gratuito giornaliero (+20 FantaSpicci ogni giorno dopo la mezzanotte italiana 00:00)
  /// POST /api/utenti/riscatta-bonus-giornaliero
  Future<Response> riscattaBonusGiornalieroFs(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      if (verifiedCaller.isEmpty && verifiedSub.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      const int dailyFreeAmount = 20;
      final now = ItalianTime.now();
      final todayStr = now.toIso8601String().substring(0, 10);
      final lastClaimDate = (targetDoc['lastDailyFreeFsDate'] ?? '').toString().trim();

      if (lastClaimDate == todayStr) {
        return Response(
          409,
          body: jsonEncode({
            'success': false,
            'alreadyClaimed': true,
            'error': 'Hai già riscattato i tuoi +20 FantaSpicci gratuiti di oggi! Torna dopo la mezzanotte.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;
      final int curRealFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
      final int newRealFs = curRealFs + dailyFreeAmount;
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final currentStorico = (targetDoc['storicoVoti'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final updatedStorico = <String>[
        '[$todayStr $timeStr] 🎁 Bonus Giornaliero riscattato (+$dailyFreeAmount FantaSpicci 🪙)',
        ...currentStorico,
      ];
      if (updatedStorico.length > 80) {
        updatedStorico.removeRange(80, updatedStorico.length);
      }

      var mod = modify
          .set('fantaSpicciReali', newRealFs)
          .set('fantaSpicci', newRealFs)
          .set('lastDailyFreeFsDate', todayStr)
          .set('storicoVoti', updatedStorico);
      if (targetDoc['isStoreTesterActive'] == true) {
        final curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
        mod = mod.set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + dailyFreeAmount);
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }
      final updatedUtente = updatedDoc != null ? Utente.fromMap(updatedDoc) : null;

      return Response.ok(
        jsonEncode({
          'success': true,
          'deltaFantaSpicci': dailyFreeAmount,
          'fantaSpicci': updatedUtente?.fantaSpicci ?? newRealFs,
          if (updatedUtente != null) 'utente': updatedUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Conversione Punti Fanta in FantaSpicci al tasso 20 Punti Fanta = 1 FantaSpiccio (con scalata effettiva di puntiTotali)
  /// POST /api/utenti/converti-punti-fanta
  Future<Response> convertiPuntiFantaInSpicci(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      if (verifiedCaller.isEmpty && verifiedSub.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final int? requestedBlocchi = (data['blocchi'] as num?)?.toInt();

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final int curPunti = (targetDoc['puntiTotali'] as num?)?.toInt() ?? 0;
      final int maxBlocchi = curPunti >= 20 ? (curPunti ~/ 20) : 0;
      if (maxBlocchi <= 0) {
        return Response.badRequest(
          body: jsonEncode({
            'error':
                'Servono almeno 20 Punti Fanta positivi per ottenere 1 FantaSpiccio (attualmente hai $curPunti Punti Fanta).',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final int blocchiDaConvertire =
          (requestedBlocchi != null && requestedBlocchi > 0 && requestedBlocchi <= maxBlocchi)
              ? requestedBlocchi
              : maxBlocchi;
      final int puntiSpesi = blocchiDaConvertire * 20;
      final int spicciOttenuti = blocchiDaConvertire;
      final int nuoviPunti = curPunti - puntiSpesi;

      final uId = targetDoc['_id'] as ObjectId;
      final int curRealFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
      final int newRealFs = curRealFs + spicciOttenuti;

      final now = ItalianTime.now();
      final todayStr = now.toIso8601String().substring(0, 10);
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final currentStorico = (targetDoc['storicoVoti'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          <String>[];
      final updatedStorico = <String>[
        '[$todayStr $timeStr] 🔄 Convertiti $puntiSpesi Punti Fanta in +$spicciOttenuti FantaSpicci 🪙',
        ...currentStorico,
      ];
      if (updatedStorico.length > 80) {
        updatedStorico.removeRange(80, updatedStorico.length);
      }

      var mod = modify
          .set('puntiTotali', nuoviPunti)
          .set('fantaSpicciReali', newRealFs)
          .set('fantaSpicci', newRealFs)
          .set('storicoVoti', updatedStorico);
      if (targetDoc['isStoreTesterActive'] == true) {
        final curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
        mod = mod.set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + spicciOttenuti);
      }

      await DbService.instance.utentiCollection.update(where.id(uId), mod);
      invalidateCache();

      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }
      final updatedUtente = updatedDoc != null ? Utente.fromMap(updatedDoc) : null;

      return Response.ok(
        jsonEncode({
          'success': true,
          'puntiSpesi': puntiSpesi,
          'spicciOttenuti': spicciOttenuti,
          'nuoviPuntiTotali': nuoviPunti,
          if (updatedUtente != null) 'utente': updatedUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Accredita un pacchetto acquistato nello Shop dei FantaSpicci (In-App Purchase Consumabile o Test per Cloud & Zio Gab)
  /// POST /api/utenti/shop/acquista-pacchetto
  Future<Response> acquistaPacchettoFantaSpicci(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final verifiedSub = AuthTokenHelper.getVerifiedUserId(request) ?? '';
      if (verifiedCaller.isEmpty && verifiedSub.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String productId = (data['productId'] ?? '').toString().trim();
      final String platform = (data['platform'] ?? '').toString().trim();
      final String purchaseId = (data['purchaseId'] ?? '').toString().trim();

      final int? packAmount = officialShopPacksFs[productId];
      if (packAmount == null) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Pacchetto FantaSpicci non valido ($productId).'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final bool isTesterSim = platform == 'tester_preview';
      if (isTesterSim && !AuthTokenHelper.isTesterRequest(request)) {
        return Response.forbidden(
          jsonEncode({'error': 'Simulazione pacchetti riservata esclusivamente a Cloud e Zio Gab.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs(forceRefresh: true);
      Map<String, dynamic>? targetDoc;
      for (final d in uDocs) {
        final dId = d['_id'] is ObjectId ? (d['_id'] as ObjectId).oid : '';
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if ((verifiedSub.isNotEmpty && dId == verifiedSub) ||
            (verifiedCaller.isNotEmpty && NicknameHelper.isSame(uNick, verifiedCaller, uDocs))) {
          targetDoc = d;
          break;
        }
      }

      if (targetDoc == null || targetDoc['_id'] is! ObjectId) {
        return Response.notFound(
          jsonEncode({'error': 'Utente non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uId = targetDoc['_id'] as ObjectId;

      if (isTesterSim) {
        if (targetDoc['isStoreTesterActive'] != true) {
          return Response.forbidden(
            jsonEncode({'error': 'Attiva prima l\'interruttore Modalità Tester Negozio per simulare gli acquisti!'}),
            headers: {'content-type': 'application/json'},
          );
        }
        final int curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
        final int newTesterFs = (curTesterFs < 0 ? 0 : curTesterFs) + packAmount;
        await DbService.instance.utentiCollection.update(
          where.id(uId),
          modify.set('testerFantaSpicci', newTesterFs),
        );
      } else {
        // Acquisto reale da Apple App Store o Google Play Store: protezione anti-doppio accredito tramite purchaseId
        final List<String> processedIds = (targetDoc['processedIapPurchaseIds'] as List<dynamic>?)
                ?.map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList() ??
            <String>[];
        if (purchaseId.isNotEmpty && processedIds.contains(purchaseId)) {
          final alreadyUser = Utente.fromMap(targetDoc);
          return Response.ok(
            jsonEncode({
              'success': true,
              'alreadyProcessed': true,
              'deltaFantaSpicci': 0,
              'utente': alreadyUser.toJson(),
            }),
            headers: {'content-type': 'application/json'},
          );
        }

        if (purchaseId.isNotEmpty) {
          processedIds.insert(0, purchaseId);
          if (processedIds.length > 100) {
            processedIds.removeRange(100, processedIds.length);
          }
        }

        final int curRealFs = Utente.extractRealFantaSpicciFromMap(targetDoc);
        final int newRealFs = curRealFs + packAmount;
        final now = ItalianTime.now();
        final todayStr = now.toIso8601String().substring(0, 10);
        final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

        final currentStorico = (targetDoc['storicoVoti'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            <String>[];
        final updatedStorico = <String>[
          '[$todayStr $timeStr] 🪙 Pacchetto Shop FantaSpicci accreditato (+$packAmount FantaSpicci)',
          ...currentStorico,
        ];
        if (updatedStorico.length > 80) {
          updatedStorico.removeRange(80, updatedStorico.length);
        }

        var mod = modify
            .set('fantaSpicciReali', newRealFs)
            .set('fantaSpicci', newRealFs)
            .set('processedIapPurchaseIds', processedIds)
            .set('storicoVoti', updatedStorico);
        if (targetDoc['isStoreTesterActive'] == true) {
          final curTesterFs = (targetDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
          mod = mod.set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + packAmount);
        }
        await DbService.instance.utentiCollection.update(where.id(uId), mod);
      }

      invalidateCache();
      final updatedDoc = await DbService.instance.utentiCollection.findOne(where.id(uId));
      if (updatedDoc != null && _cachedAvatars.containsKey(uId.oid)) {
        updatedDoc['avatarUrl'] = _cachedAvatars[uId.oid];
      }
      final updatedUtente = updatedDoc != null ? Utente.fromMap(updatedDoc) : null;

      return Response.ok(
        jsonEncode({
          'success': true,
          'deltaFantaSpicci': packAmount,
          if (updatedUtente != null) 'utente': updatedUtente.toJson(),
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Invia una richiesta di amicizia tramite codiceAmico o nickname (POST /api/utenti/amicizia/richiedi)
  Future<Response> inviaRichiestaAmicizia(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final rawMittente = (verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (data['mittente'] ?? data['utente'] ?? '').toString().trim();
      final cleanCode = (data['codiceAmico'] ?? data['target'] ?? '').toString().trim().toUpperCase();

      if (rawMittente.isEmpty || cleanCode.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'mittente e codiceAmico sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await getCachedUtentiDocs();
      final mittenteNick = NicknameHelper.resolve(rawMittente, uDocs);
      Utente? mittenteUser;
      Utente? targetUser;

      for (var d in uDocs) {
        final u = Utente.fromMap(d);
        if (NicknameHelper.isSame(u.nickname, mittenteNick, uDocs)) {
          mittenteUser = u;
        }
        if (u.codiceAmico.toUpperCase() == cleanCode ||
            u.nickname.toLowerCase() == cleanCode.toLowerCase() ||
            NicknameHelper.isSame(u.nickname, cleanCode, uDocs)) {
          targetUser = u;
        }
      }

      if (targetUser == null) {
        return Response.notFound(
          jsonEncode({'error': 'Nessun utente trovato con il codice "$cleanCode"'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (NicknameHelper.isSame(targetUser.nickname, mittenteNick, uDocs)) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Non puoi inviare una richiesta di amicizia a te stesso!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (mittenteUser != null &&
          mittenteUser.amici.any((a) => NicknameHelper.isSame(a, targetUser!.nickname, uDocs))) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Siete già amici!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      // Controllo bidirezionale utenti bloccati
      final bool targetBlockedSender =
          targetUser.utentiBloccati.any((b) => NicknameHelper.isSame(b, mittenteNick, uDocs));
      final bool senderBlockedTarget = mittenteUser != null &&
          mittenteUser.utentiBloccati.any((b) => NicknameHelper.isSame(b, targetUser!.nickname, uDocs));
      if (targetBlockedSender || senderBlockedTarget) {
        return Response.badRequest(
          body: jsonEncode({
            'error': senderBlockedTarget
                ? 'Nessun utente trovato disponibile: hai bloccato questo utente. Sbloccalo prima dall\'Area Riservata!'
                : 'Nessun utente trovato disponibile per ricevere richieste di amicizia.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final nowIso = ItalianTime.now().toIso8601String();
      final pendingDocs = await DbService.instance.notificheCollection.find(
        where.eq('tipo', 'richiesta_amicizia').and(where.eq('stato', 'in_attesa')),
      ).toList();

      Map<String, dynamic>? existingPending;
      for (final p in pendingDocs) {
        final pMitt = (p['mittente'] ?? '').toString().trim();
        final pDest = (p['destinatario'] ?? '').toString().trim();
        if (NicknameHelper.isSame(pMitt, mittenteNick, uDocs) &&
            NicknameHelper.isSame(pDest, targetUser.nickname, uDocs)) {
          existingPending = p;
          break;
        }
      }

      if (existingPending != null && existingPending['_id'] is ObjectId) {
        await DbService.instance.notificheCollection.update(
          where.id(existingPending['_id'] as ObjectId),
          modify.set('letto', false).set('data', nowIso),
        );
      } else {
        await DbService.instance.notificheCollection.insertOne({
          'mittente': mittenteNick,
          'destinatario': targetUser.nickname,
          'titolo': '👥 Nuova Richiesta di Amicizia',
          'messaggio': '$mittenteNick vuole aggiungerti agli amici!',
          'eventoId': '',
          'tipo': 'richiesta_amicizia',
          'stato': 'in_attesa',
          'letto': false,
          'codiceAmico': mittenteUser?.codiceAmico ?? '',
          'data': nowIso,
        });
      }

      unawaited(
        FcmService.instance.inviaPushAUtenti(
          [targetUser.nickname],
          titolo: '👥 Nuova Richiesta di Amicizia',
          messaggio: '$mittenteNick vuole aggiungerti agli amici!',
          data: {'tipo': 'richiesta_amicizia'},
        ),
      );

      return Response.ok(
        jsonEncode({
          'success': true,
          'targetNickname': targetUser.nickname,
          'mittente': mittenteNick,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Risponde a una richiesta di amicizia (POST /api/utenti/amicizia/rispondi)
  Future<Response> rispondiRichiestaAmicizia(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final notificaId = (data['notificaId'] ?? '').toString().trim();
      final rawMittente = (data['mittente'] ?? '').toString().trim();
      final rawDestinatario = (data['destinatario'] ?? data['utente'] ?? '').toString().trim();
      final bool accetta = data['accetta'] == true || data['azione'] == 'accetta';

      final uDocs = await getCachedUtentiDocs();
      final mittente = NicknameHelper.resolve(rawMittente, uDocs);
      final destinatario = NicknameHelper.resolve(rawDestinatario, uDocs);

      if (notificaId.isNotEmpty) {
        ObjectId? objId;
        try { objId = ObjectId.fromHexString(notificaId); } catch (_) {}
        final selector = objId != null ? where.id(objId) : where.eq('_id', notificaId);
        await DbService.instance.notificheCollection.update(
          selector,
          modify.set('stato', accetta ? 'accettato' : 'rifiutato').set('letto', true),
        );
      }

      if (accetta && mittente.isNotEmpty && destinatario.isNotEmpty) {
        for (var d in uDocs) {
          final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
          final uId = d['_id'] as ObjectId;
          if (NicknameHelper.isSame(uNick, destinatario, uDocs)) {
            final List<dynamic> amici = List.from(d['amici'] ?? []);
            if (!amici.any((a) => NicknameHelper.isSame(a.toString(), mittente, uDocs))) {
              amici.add(mittente);
              await DbService.instance.utentiCollection.update(where.id(uId), modify.set('amici', amici));
            }
          }
          if (NicknameHelper.isSame(uNick, mittente, uDocs)) {
            final List<dynamic> amici = List.from(d['amici'] ?? []);
            if (!amici.any((a) => NicknameHelper.isSame(a.toString(), destinatario, uDocs))) {
              amici.add(destinatario);
              await DbService.instance.utentiCollection.update(where.id(uId), modify.set('amici', amici));
            }
          }
        }

        final acceptMsg = '$destinatario ha accettato la tua richiesta di amicizia! Ora siete amici.';
        await DbService.instance.notificheCollection.insertOne({
          'mittente': destinatario,
          'destinatario': mittente,
          'titolo': '👥 Richiesta di Amicizia Accettata!',
          'messaggio': acceptMsg,
          'eventoId': '',
          'tipo': 'amicizia_accettata',
          'stato': 'consegnato',
          'letto': false,
          'data': ItalianTime.now().toIso8601String(),
        });

        unawaited(
          FcmService.instance.inviaPushAUtenti(
            [mittente],
            titolo: '👥 Richiesta di Amicizia Accettata!',
            messaggio: acceptMsg,
            data: {'tipo': 'amicizia_accettata'},
          ),
        );

        invalidateCache();
      }

      return Response.ok(
        jsonEncode({'success': true, 'accetta': accetta}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// Salva la mappa dei suoni notifica personalizzati (es. file .caf su iOS in Library/Sounds) per categoria
  Future<Response> aggiornaSuoniNotifiche(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final verifiedNick = AuthTokenHelper.getVerifiedNickname(request);
      final rawNick = (verifiedNick != null && verifiedNick.isNotEmpty)
          ? verifiedNick
          : (data['utente'] ?? data['nickname'] ?? '').toString().trim();

      if (rawNick.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Utente obbligatorio'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final rawSounds = data['suoni'] is Map ? Map<String, dynamic>.from(data['suoni'] as Map) : <String, dynamic>{};
      final Map<String, String> cleanSounds = {};
      rawSounds.forEach((k, v) {
        final key = k.toString().trim();
        final val = (v ?? '').toString().trim();
        if (key.isNotEmpty && val.isNotEmpty && val != 'default') {
          cleanSounds[key] = val;
        }
      });

      final uDocs = await getCachedUtentiDocs();
      final resolvedNick = NicknameHelper.resolve(rawNick, uDocs);
      for (final d in uDocs) {
        final uNick = (d['nickname'] ?? d['username'] ?? d['nome'] ?? '').toString().trim();
        if (NicknameHelper.isSame(uNick, resolvedNick, uDocs) && d['_id'] is ObjectId) {
          await DbService.instance.utentiCollection.update(
            where.id(d['_id'] as ObjectId),
            modify.set('customNotificationSounds', cleanSounds),
          );
          invalidateCache();
          break;
        }
      }

      return Response.ok(
        jsonEncode({'success': true, 'suoni': cleanSounds}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }
}

