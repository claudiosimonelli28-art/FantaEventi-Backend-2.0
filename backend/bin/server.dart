import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:backend/db/db_service.dart';
import 'package:backend/controllers/utente_controller.dart';
import 'package:backend/controllers/evento_controller.dart';
import 'package:backend/controllers/bonus_malus_controller.dart';
import 'package:backend/controllers/votazione_controller.dart';
import 'package:backend/controllers/notifica_controller.dart';
import 'package:backend/controllers/var_controller.dart';
import 'package:backend/controllers/privacy_controller.dart';
import 'package:backend/controllers/segnalazione_controller.dart';
import 'package:backend/controllers/album_controller.dart';
import 'package:backend/utils/auth_token_helper.dart';
import 'package:backend/utils/nickname_helper.dart';

Middleware _corsMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      if (request.method == 'OPTIONS') {
        return Response.ok('', headers: {
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
          'Access-Control-Allow-Headers': 'Origin, Content-Type, Accept, Authorization',
        });
      }
      final response = await innerHandler(request);
      return response.change(headers: {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
        'Access-Control-Allow-Headers': 'Origin, Content-Type, Accept, Authorization',
      });
    };
  };
}

Future<void> _dbRequestQueue = Future.value();

Future<T> _enqueueDbOperation<T>(
  Future<T> Function() action, {
  Duration maxQueueWait = const Duration(seconds: 12),
}) async {
  final completer = Completer<void>();
  final previous = _dbRequestQueue;
  _dbRequestQueue = completer.future;
  try {
    await previous.timeout(maxQueueWait, onTimeout: () {});
  } catch (_) {}
  try {
    return await action();
  } finally {
    if (!completer.isCompleted) {
      completer.complete();
    }
  }
}

bool _isRecoverableDbError(Object error) {
  if (error is TimeoutException || error is SocketException) return true;
  final msg = error.toString();
  return msg.contains('ConnectionException') ||
      msg.contains('connection closed') ||
      msg.contains('Database non connesso') ||
      msg.contains('SocketException') ||
      msg.contains('No master connection') ||
      msg.contains('MongoDartError') ||
      msg.contains('TimeoutException');
}

const int _maxRequestBodyBytes = 8 * 1024 * 1024; // 8 MB max payload

class _RateBucket {
  final List<DateTime> timestamps = [];
}

final Map<String, _RateBucket> _rateBuckets = {};
DateTime _lastRateCleanup = DateTime.now();

String _extractClientIp(Request request) {
  final xff = (request.headers['x-forwarded-for'] ?? request.headers['X-Forwarded-For'] ?? '').trim();
  if (xff.isNotEmpty) {
    final first = xff.split(',').first.trim();
    if (first.isNotEmpty) return first;
  }
  final realIp = (request.headers['x-real-ip'] ?? '').trim();
  if (realIp.isNotEmpty) return realIp;
  try {
    final connInfo = request.context['shelf.io.connection_info'];
    if (connInfo is HttpConnectionInfo) {
      return connInfo.remoteAddress.address;
    }
  } catch (_) {}
  return 'unknown';
}

bool _isRateLimited(String key, {required int maxEvents, required Duration window, bool recordNow = true}) {
  final now = DateTime.now();
  if (now.difference(_lastRateCleanup).inMinutes >= 5) {
    _lastRateCleanup = now;
    _rateBuckets.removeWhere((_, b) {
      b.timestamps.removeWhere((t) => now.difference(t).inMinutes > 30);
      return b.timestamps.isEmpty;
    });
  }
  final bucket = _rateBuckets.putIfAbsent(key, () => _RateBucket());
  bucket.timestamps.removeWhere((t) => now.difference(t) > window);
  if (bucket.timestamps.length >= maxEvents) {
    return true;
  }
  if (recordNow) {
    bucket.timestamps.add(now);
  }
  return false;
}

void _recordRateEvent(String key) {
  final bucket = _rateBuckets.putIfAbsent(key, () => _RateBucket());
  bucket.timestamps.add(DateTime.now());
}

void _clearRateBucket(String key) {
  _rateBuckets.remove(key);
}

const Set<String> _sessionExemptPaths = {
  'api/health',
  'api/login',
  'api/registrazione',
  'api/utenti/check-nickname',
  'api/utenti/imposta-password',
  'api/utenti/richiedi-reset-password',
  'api/utenti/conferma-reset-password',
  'api/utenti/fcm-token/rimuovi',
};

/// Verifica l'autenticazione JWT obbligatoria su tutte le rotte protette e controlla che il dispositivo
/// richiedente sia l'unica sessione attiva del profilo ("1 Profilo = 1 Dispositivo").
Future<Response?> _checkSingleDeviceSession(Request request) async {
  final cleanPath = request.url.path.replaceAll(RegExp(r'^/+|/+$'), '').toLowerCase();
  if (_sessionExemptPaths.contains(cleanPath) || cleanPath.startsWith('privacy') || cleanPath == 'termini') {
    return null;
  }

  final authHeader = (request.headers['authorization'] ?? request.headers['Authorization'] ?? '').trim();
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return Response(
      401,
      body: jsonEncode({
        'sessionDisplaced': true,
        'sessionExpired': true,
        'error': 'La tua sessione è scaduta o richiede un nuovo accesso. Effettua il login per continuare.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  final rawToken = authHeader.substring(7).trim();
  if (rawToken.isEmpty) {
    return Response(
      401,
      body: jsonEncode({
        'sessionDisplaced': true,
        'sessionExpired': true,
        'error': 'La tua sessione è scaduta o richiede un nuovo accesso. Effettua il login per continuare.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  final payload = AuthTokenHelper.verifyToken(rawToken);
  if (payload == null) {
    return Response(
      401,
      body: jsonEncode({
        'sessionDisplaced': true,
        'sessionExpired': true,
        'error': 'La tua sessione è scaduta. Effettua nuovamente l\'accesso.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  final tokenSub = (payload['sub'] ?? '').toString().trim();
  final tokenNick = (payload['nickname'] ?? '').toString().trim();
  final tokenSid = (payload['sid'] ?? '').toString().trim();

  final uDocs = await UtenteController.getCachedUtentiDocs();
  Map<String, dynamic>? matchedUser;
  for (final u in uDocs) {
    final uId = u['_id'] is ObjectId ? (u['_id'] as ObjectId).oid : (u['_id']?.toString() ?? '');
    final uNick = (u['nickname'] ?? u['username'] ?? u['nome'] ?? '').toString().trim();
    if ((tokenSub.isNotEmpty && uId == tokenSub) ||
        (tokenNick.isNotEmpty && NicknameHelper.isSame(uNick, tokenNick, uDocs))) {
      matchedUser = u;
      break;
    }
  }

  if (matchedUser == null) {
    return Response(
      401,
      body: jsonEncode({
        'sessionDisplaced': true,
        'sessionExpired': true,
        'error': 'Profilo non trovato o sessione non più valida. Effettua nuovamente l\'accesso.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  if (matchedUser['isBanned'] == true) {
    return Response.forbidden(
      jsonEncode({
        'isBanned': true,
        'error': 'Account sospeso dall\'Amministrazione.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  final dbActiveSid = (matchedUser['activeSessionId'] ?? '').toString().trim();
  if (dbActiveSid.isNotEmpty && tokenSid != dbActiveSid) {
    return Response(
      401,
      body: jsonEncode({
        'sessionDisplaced': true,
        'error':
            'Hai effettuato l\'accesso a questo profilo su un altro dispositivo. Per sicurezza puoi restare collegato su un solo dispositivo alla volta.',
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  return null;
}

Middleware _mongoDbMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      if (request.url.path == 'api/health' || request.url.path.startsWith('privacy')) {
        return await innerHandler(request);
      }

      final contentLengthHeader = request.headers['content-length'];
      final declaredLength = contentLengthHeader != null ? int.tryParse(contentLengthHeader) : null;
      if (declaredLength != null && declaredLength > _maxRequestBodyBytes) {
        return Response(
          413,
          body: jsonEncode({'error': 'Il contenuto inviato supera la dimensione massima consentita (8 MB).'}),
          headers: {'content-type': 'application/json'},
        );
      }

      String? cachedBody;
      if (request.method != 'GET' && request.method != 'HEAD' && request.method != 'OPTIONS') {
        cachedBody = await request.readAsString().timeout(const Duration(seconds: 15));
        if (cachedBody.length > _maxRequestBodyBytes) {
          return Response(
            413,
            body: jsonEncode({'error': 'Il contenuto inviato supera la dimensione massima consentita (8 MB).'}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      Request buildEffectiveRequest() =>
          cachedBody != null ? request.change(body: cachedBody) : request;

      final cleanPathLower = request.url.path.replaceAll(RegExp(r'^/+|/+$'), '').toLowerCase();
      final clientIp = _extractClientIp(request);
      String? loginRateKey;

      if (request.method == 'POST' && cachedBody != null) {
        if (cleanPathLower == 'api/login') {
          String identKey = '';
          try {
            final parsed = jsonDecode(cachedBody);
            if (parsed is Map) {
              identKey = (parsed['username'] ?? parsed['email'] ?? parsed['nickname'] ?? '')
                  .toString()
                  .trim()
                  .toLowerCase();
            }
          } catch (_) {}
          loginRateKey = 'login_fail|$clientIp|$identKey';
          if (_isRateLimited(
            loginRateKey,
            maxEvents: 15,
            window: const Duration(minutes: 5),
            recordNow: false,
          )) {
            return Response(
              429,
              body: jsonEncode({
                'error': 'Troppi tentativi di accesso errati consecutivi. Attendi 5 minuti e riprova.',
              }),
              headers: {'content-type': 'application/json'},
            );
          }
        } else if (cleanPathLower == 'api/registrazione') {
          if (_isRateLimited(
            'reg|$clientIp',
            maxEvents: 12,
            window: const Duration(minutes: 15),
          )) {
            return Response(
              429,
              body: jsonEncode({
                'error': 'Troppe registrazioni ravvicinate da questa rete. Riprova tra qualche minuto.',
              }),
              headers: {'content-type': 'application/json'},
            );
          }
        } else if (cleanPathLower == 'api/utenti/richiedi-reset-password') {
          if (_isRateLimited(
            'reset_otp|$clientIp',
            maxEvents: 6,
            window: const Duration(minutes: 15),
          )) {
            return Response(
              429,
              body: jsonEncode({
                'error': 'Hai richiesto troppi codici di recupero ravvicinati. Attendi qualche minuto.',
              }),
              headers: {'content-type': 'application/json'},
            );
          }
        }
      }

      return await _enqueueDbOperation<Response>(() async {
        try {
          await DbService.instance.ensureConnected().timeout(const Duration(seconds: 6));
        } catch (e) {
          print('⚠️ Errore ensureConnected, tento reconnect immediato: $e');
          DbService.instance.markConnectionSuspect();
          try {
            await DbService.instance.reconnect().timeout(const Duration(seconds: 10));
          } catch (_) {}
        }

        Response? sessionErrorRes;
        try {
          sessionErrorRes = await _checkSingleDeviceSession(buildEffectiveRequest())
              .timeout(const Duration(seconds: 5));
        } catch (e) {
          if (_isRecoverableDbError(e)) {
            print('🔄 [MongoDB] Timeout/socket in verifica sessione ($e), riconnessione e retry...');
            DbService.instance.markConnectionSuspect();
            try {
              await DbService.instance.reconnect().timeout(const Duration(seconds: 10));
              sessionErrorRes = await _checkSingleDeviceSession(buildEffectiveRequest())
                  .timeout(const Duration(seconds: 5));
            } catch (_) {}
          }
        }

        if (sessionErrorRes != null) {
          DbService.instance.markActive();
          return sessionErrorRes;
        }

        final Duration handlerTimeout = cleanPathLower.startsWith('api/album/')
            ? const Duration(seconds: 20)
            : const Duration(seconds: 8);

        Response response;
        try {
          response = await Future.sync(() => innerHandler(buildEffectiveRequest()))
              .timeout(handlerTimeout);
        } catch (e) {
          if (_isRecoverableDbError(e)) {
            print('🔄 [MongoDB] Timeout/socket su ${request.method} /${request.url.path} ($e), riconnessione immediata...');
            DbService.instance.markConnectionSuspect();
            try {
              await DbService.instance.reconnect().timeout(const Duration(seconds: 10));
              if (request.method == 'GET' || request.method == 'HEAD') {
                final retryRes = await Future.sync(() => innerHandler(buildEffectiveRequest()))
                    .timeout(handlerTimeout);
                if (retryRes.statusCode < 500) {
                  DbService.instance.markActive();
                }
                return retryRes;
              }
            } catch (_) {}
          }
          return Response(
            503,
            body: jsonEncode({
              'error': 'Il server si sta riconnettendo al database. Riprova tra un istante.',
              'reconnecting': true,
            }),
            headers: {'content-type': 'application/json'},
          );
        }

        if (loginRateKey != null) {
          if (response.statusCode == 200) {
            _clearRateBucket(loginRateKey);
          } else if (response.statusCode == 403) {
            _recordRateEvent(loginRateKey);
          }
        }

        if (response.statusCode == 500) {
          final errBody = await response.readAsString();
          final isSocketDrop = errBody.contains('ConnectionException') ||
              errBody.contains('connection closed') ||
              errBody.contains('Database non connesso') ||
              errBody.contains('SocketException') ||
              errBody.contains('No master connection') ||
              errBody.contains('TimeoutException');

          if (isSocketDrop) {
            print('🔄 [MongoDB] Socket chiusa rilevata su ${request.method} /${request.url.path}, riconnessione e retry immediato...');
            DbService.instance.markConnectionSuspect();
            try {
              await DbService.instance.reconnect().timeout(const Duration(seconds: 10));
              final retryRes = await Future.sync(() => innerHandler(buildEffectiveRequest()))
                  .timeout(const Duration(seconds: 8));
              if (retryRes.statusCode < 500) {
                DbService.instance.markActive();
              }
              return retryRes;
            } catch (_) {
              return Response(
                503,
                body: errBody,
                headers: {'content-type': 'application/json'},
              );
            }
          }
          return Response.internalServerError(
            body: errBody,
            headers: {'content-type': 'application/json'},
          );
        }

        DbService.instance.markActive();
        return response;
      });
    };
  };
}

void main() async {
  await DbService.instance.connect();
  try {
    await UtenteController.getCachedUtentiDocs();
  } catch (e) {
    print('⚠️ Pre-caching utenti fallito: $e');
  }

  final app = Router();
  final utenteCtrl = UtenteController();
  final eventoCtrl = EventoController();
  final bonusMalusCtrl = BonusMalusController();
  final votazioneCtrl = VotazioneController();
  final notificaCtrl = NotificaController();
  final varCtrl = VarController();
  final segnalazioneCtrl = SegnalazioneController();
  final albumCtrl = AlbumController();

  // Health Check
  app.get('/api/health', (Request req) => Response.ok('OK v2.10-antideadlock'));

  // Rotte Utenti
  app.post('/api/login', utenteCtrl.login);
  app.post('/api/registrazione', utenteCtrl.creaUtente);
  app.get('/api/utenti/check-nickname', utenteCtrl.checkNickname);
  app.post('/api/utenti/imposta-password', utenteCtrl.impostaPassword);
  app.post('/api/utenti/richiedi-reset-password', utenteCtrl.richiediResetPassword);
  app.post('/api/utenti/conferma-reset-password', utenteCtrl.confermaResetPassword);
  app.post('/api/utenti/avatar', utenteCtrl.aggiornaAvatar);
  app.get('/api/utenti/avatar', utenteCtrl.getAvatar);
  app.post('/api/utenti/fcm-token', utenteCtrl.registraFcmToken);
  app.post('/api/utenti/fcm-token/rimuovi', utenteCtrl.rimuoviFcmToken);
  app.post('/api/utenti/elimina-account', utenteCtrl.eliminaAccount);
  app.get('/api/utenti', utenteCtrl.getUtenti);
  app.post('/api/utenti/blocca', utenteCtrl.bloccaUtente);
  app.post('/api/utenti/sblocca', utenteCtrl.sbloccaUtente);
  app.get('/api/utenti/bloccati', utenteCtrl.getUtentiBloccati);
  app.post('/api/utenti/completa-guida', utenteCtrl.completaGuida);
  app.post('/api/utenti/premio-spot', utenteCtrl.riscattaPremioSpot);
  app.post('/api/utenti/abbonamento-noads', utenteCtrl.aggiornaAbbonamentoNoAds);
  app.post('/api/utenti/store/acquista', utenteCtrl.acquistaOggettoStore);
  app.post('/api/utenti/store/equipaggia', utenteCtrl.equipaggiaOggettoStore);
  app.post('/api/utenti/store/tester', utenteCtrl.azioneTesterStore);
  app.post('/api/utenti/riscatta-bonus-giornaliero', utenteCtrl.riscattaBonusGiornalieroFs);
  app.post('/api/utenti/converti-punti-fanta', utenteCtrl.convertiPuntiFantaInSpicci);
  app.post('/api/utenti/shop/acquista-pacchetto', utenteCtrl.acquistaPacchettoFantaSpicci);
  app.post('/api/utenti/suoni-notifiche', utenteCtrl.aggiornaSuoniNotifiche);
  app.post('/api/utenti/amicizia/richiedi', utenteCtrl.inviaRichiestaAmicizia);
  app.post('/api/utenti/amicizia/rispondi', utenteCtrl.rispondiRichiestaAmicizia);

  // Rotte Segnalazioni & Moderazione (Apple UGC 1.2)
  app.post('/api/segnalazioni/crea', segnalazioneCtrl.creaSegnalazione);
  app.get('/api/segnalazioni', segnalazioneCtrl.getSegnalazioni);
  app.post('/api/segnalazioni/gestisci', segnalazioneCtrl.gestisciSegnalazione);

  // Rotte Eventi
  app.get('/api/eventi', eventoCtrl.getEventi);
  app.post('/api/eventi/crea', eventoCtrl.creaEvento);
  app.post('/api/eventi/partecipa', eventoCtrl.partecipaEvento);
  app.post('/api/eventi/rifiuta', eventoCtrl.rifiutaInvitoEvento);
  app.post('/api/eventi/esci', eventoCtrl.esciEvento);
  app.post('/api/eventi/elimina', eventoCtrl.eliminaEvento);
  app.post('/api/eventi/invita', eventoCtrl.invitaAmici);
  app.post('/api/eventi/copertina', eventoCtrl.aggiornaCopertina);
  app.post('/api/eventi/riconcilia', eventoCtrl.riconciliaEventiETitoli);

  // Rotte Notifiche & Inviti
  app.get('/api/notifiche', notificaCtrl.getNotificheUtente);
  app.post('/api/notifiche/push', notificaCtrl.inviaPush);
  app.post('/api/notifiche/test-push-reale', notificaCtrl.testPushReale);
  app.post('/api/notifiche/rispondi', notificaCtrl.rispondiNotifica);
  app.post('/api/notifiche/segna-letta', notificaCtrl.segnaLetta);
  app.post('/api/notifiche/segna-tutte-lette', notificaCtrl.segnaTutteLette);
  app.post('/api/notifiche/elimina', notificaCtrl.eliminaNotifica);
  app.post('/api/notifiche/elimina-multiple', notificaCtrl.eliminaNotificheMultiple);
  app.post('/api/notifiche/elimina-multiplo', notificaCtrl.eliminaNotificheMultiple);
  app.post('/api/notifiche/elimina-tutte', notificaCtrl.eliminaTutteNotifiche);
  app.post('/api/notifiche/benvenuto', notificaCtrl.assicuraNotificaBenvenuto);

  // Rotte Bonus / Malus
  app.get('/api/bonusmalus', bonusMalusCtrl.getBonusMalus);
  app.post('/api/bonusmalus/crea', bonusMalusCtrl.creaBonusMalus);
  app.post('/api/bonus-malus/proponi', bonusMalusCtrl.creaBonusMalus);
  app.post('/api/bonusmalus/assegna', bonusMalusCtrl.assegnaBonusMalus);
  app.post('/api/bonusmalus/annulla-assegnazione', bonusMalusCtrl.annullaAssegnazioneBonus);
  app.post('/api/bonusmalus/elimina', bonusMalusCtrl.eliminaBonusMalus);

  // Rotte Votazioni
  app.get('/api/votazioni', votazioneCtrl.getVotazioni);
  app.post('/api/votazioni/vota', votazioneCtrl.vota);

  // Rotte VAR (Verifica Assistita da Regia)
  app.post('/api/var/crea', varCtrl.creaRichiestaVar);
  app.get('/api/var/dettaglio', varCtrl.getRichiestaVar);
  app.get('/api/var/evento', varCtrl.getRichiesteVarEvento);
  app.get('/api/var/giudice', varCtrl.getRichiesteVarGiudice);
  app.post('/api/var/vota-testimone', varCtrl.votaTestimonianza);
  app.post('/api/var/decidi', varCtrl.decidiRichiesta);

  // Rotte Album Segreto Evento & Roast AI
  app.post('/api/album/carica', albumCtrl.caricaFoto);
  app.get('/api/album/evento', albumCtrl.getAlbumEvento);
  app.get('/api/album/foto', albumCtrl.getSingolaFoto);
  app.post('/api/album/elimina-foto', albumCtrl.eliminaFotoModerazione);

  // Informativa sulla Privacy & Termini di Servizio (Web endpoint pubblico per Google Play & Apple Store)
  app.get('/privacy', PrivacyController.getPrivacyPolicy);
  app.get('/privacy-policy', PrivacyController.getPrivacyPolicy);
  app.get('/termini', PrivacyController.getPrivacyPolicy);

  final handler = Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(_corsMiddleware())
      .addMiddleware(_mongoDbMiddleware())
      .addHandler(app.call);

  final port = int.parse(Platform.environment['PORT'] ?? '8088');
  final server = await io.serve(handler, InternetAddress.anyIPv4, port);
  print('Server avviato in ascolto su http://${server.address.host}:${server.port}');

  // Scheduler Always-On (ogni 30s) per invio puntuale notifiche push/in-app (-10 min e fine evento)
  // Serializzato nella stessa coda delle richieste HTTP e protetto da timeout anti-deadlock.
  bool isSchedulerTickRunning = false;
  Future<void> runEventSchedulerTick() async {
    if (isSchedulerTickRunning) return;
    isSchedulerTickRunning = true;
    try {
      await _enqueueDbOperation<void>(() async {
        await DbService.instance.ensureConnected().timeout(const Duration(seconds: 6));
        await EventoController.runBackgroundLifecycleTick().timeout(const Duration(seconds: 8));
        DbService.instance.markActive();
      });
    } catch (e) {
      print('⚠️ [Scheduler Eventi] Errore tick periodico ($e), preparo riconnessione pulita...');
      if (_isRecoverableDbError(e)) {
        DbService.instance.markConnectionSuspect();
        try {
          await _enqueueDbOperation<void>(() async {
            await DbService.instance.reconnect().timeout(const Duration(seconds: 10));
          });
        } catch (_) {}
      }
    } finally {
      isSchedulerTickRunning = false;
    }
  }

  Future.delayed(const Duration(seconds: 5), runEventSchedulerTick);
  Timer.periodic(const Duration(seconds: 30), (_) => runEventSchedulerTick());
}
