import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:mongo_dart/mongo_dart.dart';
import '../db/db_service.dart';
import '../controllers/utente_controller.dart';
import '../utils/nickname_helper.dart';

class FcmService {
  FcmService._();
  static final FcmService instance = FcmService._();

  Map<String, dynamic>? _serviceAccountMap;
  String? _cachedAccessToken;
  DateTime? _tokenExpiry;
  final Set<String> _verifiedValidTokens = {};
  final Map<String, DateTime> _recentPushFingerprints = {};
  String lastDeliveryError = '';

  String _getChannelIdForType(String? tipo) {
    final t = (tipo ?? '').toLowerCase().trim();
    if (t.startsWith('var')) return 'fantaeventi_var';
    if (t.contains('invito') || t.contains('amicizia')) return 'fantaeventi_invites';
    if (t == 'bonus_approvato' ||
        t == 'malus_approvato' ||
        t == 'regola_approvata' ||
        t == 'regola_rifiutata' ||
        t.contains('approvat')) {
      return 'fantaeventi_rules';
    }
    if (t == 'bonus_malus' || t.contains('proposta') || t.contains('vota')) {
      return 'fantaeventi_channel';
    }
    if (t.contains('malus')) return 'fantaeventi_malus';
    if (t.contains('bonus')) return 'fantaeventi_bonus';
    return 'fantaeventi_channel';
  }

  Future<Map<String, dynamic>?> _loadServiceAccount() async {
    if (_serviceAccountMap != null) return _serviceAccountMap;

    // 1. Variabile d'ambiente FIREBASE_SERVICE_ACCOUNT (JSON o Base64)
    final envSa = Platform.environment['FIREBASE_SERVICE_ACCOUNT'];
    if (envSa != null && envSa.trim().isNotEmpty) {
      try {
        final raw = envSa.trim();
        final decoded = raw.startsWith('{') ? raw : utf8.decode(base64Decode(raw));
        _serviceAccountMap = jsonDecode(decoded) as Map<String, dynamic>;
        return _serviceAccountMap;
      } catch (e) {
        print('⚠️ Errore parsing FIREBASE_SERVICE_ACCOUNT da env: $e');
      }
    }

    // 2. Fallback: lettura server-side dalla collection AppConfig di MongoDB Atlas
    try {
      final doc = await DbService.instance.db
          .collection('AppConfig')
          .findOne(where.eq('chiave', 'firebase_service_account'));
      if (doc != null && doc['config'] != null) {
        _serviceAccountMap = Map<String, dynamic>.from(doc['config'] as Map);
        return _serviceAccountMap;
      }
    } catch (e) {
      print('⚠️ Errore lettura firebase_service_account da MongoDB AppConfig: $e');
    }
    return null;
  }

  Future<String?> _getAccessToken() async {
    try {
      final now = DateTime.now();
      if (_cachedAccessToken != null &&
          _tokenExpiry != null &&
          now.isBefore(_tokenExpiry!.subtract(const Duration(minutes: 2)))) {
        return _cachedAccessToken;
      }

      final sa = await _loadServiceAccount();
      if (sa == null) return null;

      final credentials = ServiceAccountCredentials.fromJson(sa);
      final client = await clientViaServiceAccount(credentials, [
        'https://www.googleapis.com/auth/firebase.messaging',
      ]).timeout(const Duration(seconds: 10));

      _cachedAccessToken = client.credentials.accessToken.data;
      _tokenExpiry = client.credentials.accessToken.expiry;
      client.close();
      return _cachedAccessToken;
    } catch (e) {
      print('❌ Errore autenticazione OAuth2 FCM v1 su Backend: $e');
      return null;
    }
  }

  Future<List<String>> getTokensForUsers(List<String> nicknames) async {
    if (nicknames.isEmpty) return [];
    final Set<String> allTokens = {};
    try {
      final uDocs = await UtenteController.getCachedUtentiDocs();
      final resolvedTargets = nicknames.map((n) => NicknameHelper.resolve(n, uDocs)).toSet();

      for (var u in uDocs) {
        final raw = (u['nickname'] ?? u['username'] ?? u['nome'] ?? '').toString();
        for (var target in resolvedTargets) {
          if (NicknameHelper.isSame(raw, target, uDocs)) {
            final tokens = List<String>.from(u['fcmTokens'] ?? []);
            allTokens.addAll(tokens.where((t) => t.trim().isNotEmpty));
          }
        }
      }
    } catch (e) {
      print('⚠️ Errore recupero token FCM per $nicknames: $e');
    }
    return allTokens.toList();
  }

  Future<int> inviaPushAUtenti(
    List<String> destinatariNicknames, {
    required String titolo,
    required String messaggio,
    Map<String, dynamic>? data,
  }) async {
    if (destinatariNicknames.isEmpty) return 0;

    final channelId = _getChannelIdForType(data?['tipo']?.toString());
    final Map<String, String> tokenToApnsSound = {};

    try {
      final uDocs = await UtenteController.getCachedUtentiDocs();
      final resolvedTargets = destinatariNicknames.map((n) => NicknameHelper.resolve(n, uDocs)).toSet();

      for (final u in uDocs) {
        final raw = (u['nickname'] ?? u['username'] ?? u['nome'] ?? '').toString();
        for (final target in resolvedTargets) {
          if (NicknameHelper.isSame(raw, target, uDocs)) {
            final tokens = List<String>.from(u['fcmTokens'] ?? []).where((t) => t.trim().isNotEmpty);
            String userSound = 'default';
            if (u['customNotificationSounds'] is Map) {
              final sMap = u['customNotificationSounds'] as Map;
              final candidate = (sMap[channelId] ?? '').toString().trim();
              if (candidate.isNotEmpty) {
                userSound = candidate;
              }
            }
            for (final tk in tokens) {
              tokenToApnsSound[tk.trim()] = userSound;
            }
          }
        }
      }
    } catch (e) {
      print('⚠️ Errore recupero destinatari push per $destinatariNicknames: $e');
    }

    if (tokenToApnsSound.isEmpty) return 0;

    int sentCount = 0;
    for (final entry in tokenToApnsSound.entries) {
      final ok = await _sendFcmV1(
        token: entry.key,
        titolo: titolo,
        messaggio: messaggio,
        data: data ?? {},
        apnsSound: entry.value,
      );
      if (ok) sentCount++;
    }
    return sentCount;
  }

  /// Invia un segnale data-only silenzioso (senza suoni né banner nella tendina) ai token specificati,
  /// usato ad esempio per scollegare in tempo reale il vecchio dispositivo quando si accede su uno nuovo.
  Future<void> inviaDataSilenziosaATokens(
    List<String> tokens,
    Map<String, String> data,
  ) async {
    final cleanTokens = tokens.map((t) => t.trim()).where((t) => t.isNotEmpty).toSet().toList();
    if (cleanTokens.isEmpty) return;

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) return;

      final sa = await _loadServiceAccount();
      final projectId = sa?['project_id'] ?? 'fantaeventi-dd26a';
      final url = 'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

      for (final token in cleanTokens) {
        try {
          await http
              .post(
                Uri.parse(url),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $accessToken',
                },
                body: jsonEncode({
                  'message': {
                    'token': token,
                    'data': data,
                    'android': {
                      'priority': 'high',
                    },
                    'apns': {
                      'headers': {
                        'apns-push-type': 'background',
                        'apns-priority': '5',
                      },
                      'payload': {
                        'aps': {
                          'content-available': 1,
                        },
                      },
                    },
                  },
                }),
              )
              .timeout(const Duration(seconds: 6));
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Verifica con dry-run (validate_only: true) su Google FCM se un token dispositivo è realmente valido
  /// e non è rimasto bloccato in stato UNREGISTERED nella cache locale di Google Play Services.
  Future<bool> isTokenValidOnFcm(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) return false;
    if (_verifiedValidTokens.contains(cleanToken)) return true;

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        // Se momentaneamente non possiamo interrogare OAuth2, non blocchiamo la registrazione
        return true;
      }
      final sa = await _loadServiceAccount();
      final projectId = sa?['project_id'] ?? 'fantaeventi-dd26a';
      final url = 'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

      final response = await http
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({
              'validate_only': true,
              'message': {
                'token': cleanToken,
                'notification': {'title': 'Check', 'body': 'Check'},
              },
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        _verifiedValidTokens.add(cleanToken);
        return true;
      }

      if (response.statusCode == 404 ||
          response.body.contains('UNREGISTERED') ||
          response.body.contains('NotRegistered') ||
          response.body.contains('INVALID_ARGUMENT')) {
        _verifiedValidTokens.remove(cleanToken);
        print('⚠️ [FCM Backend] Token rifiutato da Google FCM (${response.statusCode}): verrà richiesto rinnovo al telefono.');
        return false;
      }

      return true;
    } catch (e) {
      print('⚠️ [FCM Backend] Errore temporaneo validate_only: $e');
      return true;
    }
  }

  Future<bool> _sendFcmV1({
    required String token,
    required String titolo,
    required String messaggio,
    required Map<String, dynamic> data,
    String apnsSound = 'default',
  }) async {
    try {
      // Guardia anti-duplicato (12 secondi) nel caso in cui sia il server sia il client richiedano il push
      final now = DateTime.now();
      _recentPushFingerprints.removeWhere((_, ts) => now.difference(ts).inSeconds > 12);
      final tipoKey = (data['tipo'] ?? '').toString().toLowerCase();
      final evKey = (data['eventoId'] ?? '').toString().toLowerCase();
      final bmKey = (data['bonusId'] ?? '').toString().toLowerCase();
      final varKey = (data['varId'] ?? '').toString().toLowerCase();
      final fingerprint = ((tipoKey.isNotEmpty && (evKey.isNotEmpty || bmKey.isNotEmpty || varKey.isNotEmpty))
              ? '$token|$tipoKey|$evKey|$bmKey|$varKey'
              : '$token|${titolo.toLowerCase()}|${messaggio.toLowerCase()}')
          .trim();
      if (_recentPushFingerprints.containsKey(fingerprint)) {
        return true;
      }
      _recentPushFingerprints[fingerprint] = now;

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) return false;

      final sa = await _loadServiceAccount();
      final projectId = sa?['project_id'] ?? 'fantaeventi-dd26a';
      final url = 'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';

      final Map<String, String> stringData = {};
      data.forEach((k, v) {
        if (v != null) stringData[k] = v.toString();
      });
      stringData['titolo'] = titolo;
      stringData['messaggio'] = messaggio;
      stringData['click_action'] = 'FLUTTER_NOTIFICATION_CLICK';

      final channelId = _getChannelIdForType(data['tipo']?.toString());

      final payload = {
        'message': {
          'token': token,
          'notification': {
            'title': titolo,
            'body': messaggio,
          },
          'data': stringData,
          'android': {
            'priority': 'high',
            'notification': {
              'channel_id': channelId,
              'default_vibrate_timings': true,
              'notification_priority': 'PRIORITY_MAX',
              'visibility': 'PUBLIC',
            },
          },
          'apns': {
            'headers': {
              'apns-push-type': 'alert',
              'apns-priority': '10',
            },
            'payload': {
              'aps': {
                'alert': {
                  'title': titolo,
                  'body': messaggio,
                },
                'sound': apnsSound.isNotEmpty ? apnsSound : 'default',
                'badge': 1,
              },
            },
          },
        },
      };

      final response = await http
          .post(
            Uri.parse(url),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        lastDeliveryError = '';
        return true;
      } else {
        lastDeliveryError = 'HTTP ${response.statusCode}: ${response.body}';
        print('❌ [FCM Backend] Errore consegna push (${response.statusCode}): ${response.body}');
        if (response.statusCode == 404 ||
            response.body.contains('UNREGISTERED') ||
            response.body.contains('NotRegistered')) {
          _verifiedValidTokens.remove(token);
          print('🧹 [FCM Backend] Rimozione token non più valido: $token');
          unawaited(
            DbService.instance.utentiCollection
                .update(
                  where.eq('fcmTokens', token),
                  modify.pull('fcmTokens', token),
                  multiUpdate: true,
                )
                .then((_) => UtenteController.invalidateCache()),
          );
        }
        return false;
      }
    } catch (e) {
      lastDeliveryError = e.toString();
      print('⚠️ Errore invio FCM v1 su Backend: $e');
      return false;
    }
  }

  /// Esegue un test reale end-to-end (con eventuale ritardo per testare a schermo bloccato) e restituisce diagnostica precisa
  Future<Map<String, dynamic>> inviaTestPushConDiagnostica(
    String targetNickname, {
    int delaySeconds = 4,
    String channelType = 'invito',
  }) async {
    final uDocs = await UtenteController.getCachedUtentiDocs(forceRefresh: true);
    final resolved = NicknameHelper.resolve(targetNickname, uDocs);
    List<String> tokens = [];
    String userSound = 'default';
    final chId = _getChannelIdForType(channelType);

    for (final u in uDocs) {
      final raw = (u['nickname'] ?? u['username'] ?? u['nome'] ?? '').toString();
      if (NicknameHelper.isSame(raw, resolved, uDocs)) {
        tokens = List<String>.from(u['fcmTokens'] ?? []).where((t) => t.trim().isNotEmpty).toList();
        if (u['customNotificationSounds'] is Map) {
          final sMap = u['customNotificationSounds'] as Map;
          final cand = (sMap[chId] ?? '').toString().trim();
          if (cand.isNotEmpty) userSound = cand;
        }
        break;
      }
    }

    if (tokens.isEmpty) {
      return {
        'success': false,
        'tokensCount': 0,
        'error': 'Nessun token push registrato sul server per @$resolved. Attendi 3 secondi o riapri l\'app.',
      };
    }

    final accessToken = await _getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      return {
        'success': false,
        'tokensCount': tokens.length,
        'error': 'Credenziali OAuth2 Firebase mancanti sul server.',
      };
    }

    final sa = await _loadServiceAccount();
    final projectId = sa?['project_id'] ?? 'fantaeventi-dd26a';
    final url = 'https://fcm.googleapis.com/v1/projects/$projectId/messages:send';
    final tk = tokens.first.trim();

    final dryRunRes = await http
        .post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({
            'validate_only': true,
            'message': {
              'token': tk,
              'notification': {
                'title': '🔔 Test Push Reale FantaEventi',
                'body': 'Connessione Push Server + Apple APNs attiva al 100%!',
              },
              'apns': {
                'headers': {
                  'apns-push-type': 'alert',
                  'apns-priority': '10',
                },
                'payload': {
                  'aps': {
                    'sound': userSound,
                    'badge': 1,
                  },
                },
              },
            },
          }),
        )
        .timeout(const Duration(seconds: 8));

    if (dryRunRes.statusCode != 200) {
      return {
        'success': false,
        'tokensCount': tokens.length,
        'httpStatus': dryRunRes.statusCode,
        'error': 'FCM/APNs (${dryRunRes.statusCode}): ${dryRunRes.body}',
      };
    }

    unawaited(
      Future.delayed(Duration(seconds: delaySeconds < 0 ? 0 : delaySeconds), () async {
        _recentPushFingerprints.clear();
        await _sendFcmV1(
          token: tk,
          titolo: '🚀 Push Reale Server Attiva!',
          messaggio: 'Le notifiche push in tempo reale funzionano anche a telefono bloccato!',
          data: {
            'tipo': channelType,
            'testTs': DateTime.now().millisecondsSinceEpoch.toString(),
          },
          apnsSound: userSound,
        );
      }),
    );

    return {
      'success': true,
      'tokensCount': tokens.length,
      'soundUsed': userSound,
      'delaySeconds': delaySeconds,
    };
  }
}
