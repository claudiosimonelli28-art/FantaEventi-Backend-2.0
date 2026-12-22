import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import '../models/evento.dart';
import '../models/votazione.dart';
import '../views/event_detail_view.dart';
import '../views/vote_view.dart';
import '../views/notifications_modal.dart';
import '../views/profile_view.dart';
import '../views/login_view.dart';
import '../views/var_decision_modal.dart';
import '../views/var_witness_modal.dart';

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  debugPrint('FantaEventi FCM Background Message ID: ${message.messageId}');
}

class PushNotificationService {
  PushNotificationService._internal();
  static final PushNotificationService instance = PushNotificationService._internal();

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// Dati della notifica cliccata quando l'utente non era ancora autenticato (in attesa di login)
  static Map<String, dynamic>? pendingNotificationData;

  /// Callback invocato alla ricezione di una notifica push in primo piano
  VoidCallback? onNotificationReceived;

  /// Callback registrato dalla HomeView per cambiare tab (0=Eventi, 1=Bonus/Malus, 2=Votazioni Live)
  void Function(int tabIndex)? onSwitchHomeTab;

  /// Callback registrato dalla HomeView per forzare un refresh dati al rientro da push
  VoidCallback? onRefreshHomeData;

  static String? _lastClickFingerprint;
  static DateTime? _lastClickTimestamp;

  static bool _isShowingBanModal = false;
  static bool _isHandlingSessionDisplaced = false;

  /// Scollega automaticamente il dispositivo quando il profilo viene aperto su un altro smartphone ("1 Profilo = 1 Dispositivo")
  static Future<void> enforceSessionDisplaced([String? customMessage]) async {
    if (_isHandlingSessionDisplaced || _isShowingBanModal) return;
    if (ApiService().currentUser == null) return;
    _isHandlingSessionDisplaced = true;

    final String msg = (customMessage != null && customMessage.trim().isNotEmpty)
        ? customMessage.trim()
        : 'Hai effettuato l\'accesso a questo profilo su un altro dispositivo. Per sicurezza puoi usare un solo dispositivo alla volta.';

    try {
      await ApiService().logout(unregisterRemoteToken: false);
    } catch (_) {}

    final navState = navigatorKey.currentState;
    if (navState != null) {
      navState.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => LoginView(initialNoticeMessage: msg),
        ),
        (route) => false,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isHandlingSessionDisplaced = false;
    });
  }

  /// Espelle immediatamente l'utente bannato dalla sessione attiva e mostra un avviso bloccante
  static Future<void> enforceAccountSuspension() async {
    if (_isShowingBanModal) return;
    if (ApiService().currentUser == null) return;
    _isShowingBanModal = true;

    try {
      await ApiService().logout();
    } catch (_) {}

    final navState = navigatorKey.currentState;
    if (navState != null) {
      navState.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginView()),
        (route) => false,
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = navigatorKey.currentContext;
      if (ctx == null) {
        _isShowingBanModal = false;
        return;
      }
      showDialog(
        context: ctx,
        barrierDismissible: false,
        builder: (dialogCtx) => AlertDialog(
          backgroundColor: const Color(0xFF1B1433),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFFF5C6C), width: 1.5),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5C6C).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.gavel_rounded, color: Color(0xFFFF5C6C), size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Account Sospeso',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Il tuo account è stato sospeso dall\'Amministrazione per violazione delle linee guida della community di FantaEventi.\n\nLa sessione attiva è stata terminata. Per maggiori informazioni o chiarimenti contatta l\'Amministratore.',
            style: GoogleFonts.inter(
              color: const Color(0xFFD8D2EE),
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  _isShowingBanModal = false;
                  Navigator.of(dialogCtx).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5C6C),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(
                  'HO CAPITO',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ).then((_) => _isShowingBanModal = false);
    });
  }

  FirebaseMessaging? _messaging;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  static const MethodChannel _settingsMethodChannel = MethodChannel('com.fantaeventi.mobile/settings');

  final Map<String, String> _iosCustomSoundFiles = {};
  final Map<String, String> _iosCustomSoundLabels = {};

  String? getCustomIosSoundFile(String channelId) => _iosCustomSoundFiles[channelId];
  String? getCustomIosSoundLabel(String channelId) => _iosCustomSoundLabels[channelId];

  Future<void> _loadSavedIosCustomSounds() async {
    if (!Platform.isIOS) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawFiles = prefs.getString('ios_custom_sounds_files_v1');
      final rawLabels = prefs.getString('ios_custom_sounds_labels_v1');
      if (rawFiles != null && rawFiles.isNotEmpty) {
        final decoded = jsonDecode(rawFiles) as Map<String, dynamic>;
        _iosCustomSoundFiles
          ..clear()
          ..addAll(decoded.map((k, v) => MapEntry(k, v.toString())));
      }
      if (rawLabels != null && rawLabels.isNotEmpty) {
        final decoded = jsonDecode(rawLabels) as Map<String, dynamic>;
        _iosCustomSoundLabels
          ..clear()
          ..addAll(decoded.map((k, v) => MapEntry(k, v.toString())));
      }
      if (_iosCustomSoundFiles.isNotEmpty) {
        unawaited(_syncIosCustomSoundsToBackend());
      }
    } catch (_) {}
  }

  Future<void> _persistIosCustomSounds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('ios_custom_sounds_files_v1', jsonEncode(_iosCustomSoundFiles));
      await prefs.setString('ios_custom_sounds_labels_v1', jsonEncode(_iosCustomSoundLabels));
    } catch (_) {}
    unawaited(_syncIosCustomSoundsToBackend());
  }

  Future<void> _syncIosCustomSoundsToBackend() async {
    if (!Platform.isIOS) return;
    final cur = ApiService().currentUser;
    if (cur == null) return;
    for (final url in ApiService().baseUrls) {
      try {
        final res = await http
            .post(
              Uri.parse('$url/utenti/suoni-notifiche'),
              headers: ApiService().defaultHeaders,
              body: jsonEncode({
                'utente': cur.nickname.isNotEmpty ? cur.nickname : cur.nome,
                'suoni': _iosCustomSoundFiles,
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) break;
      } catch (_) {}
    }
  }

  /// Seleziona e converte in .caf un file audio dall'iPhone salvandolo in Library/Sounds
  Future<String?> pickCustomIosSound(String channelId) async {
    if (!Platform.isIOS) return null;
    final res = await _settingsMethodChannel.invokeMethod<dynamic>('pickCustomNotificationSound', {
      'channelId': channelId,
    });
    if (res is Map) {
      final fileName = (res['fileName'] ?? '').toString().trim();
      final displayName = (res['displayName'] ?? fileName).toString().trim();
      if (fileName.isNotEmpty) {
        _iosCustomSoundFiles[channelId] = fileName;
        _iosCustomSoundLabels[channelId] = displayName;
        await _persistIosCustomSounds();
        return displayName;
      }
    }
    return null;
  }

  /// Ripristina il suono predefinito di iPhone per una specifica categoria
  Future<void> resetCustomIosSound(String channelId) async {
    if (!Platform.isIOS) return;
    try {
      await _settingsMethodChannel.invokeMethod('resetCustomNotificationSound', {
        'channelId': channelId,
      });
    } catch (_) {}
    _iosCustomSoundFiles.remove(channelId);
    _iosCustomSoundLabels.remove(channelId);
    await _persistIosCustomSounds();
  }

  /// Forza la sincronizzazione del token push e invia una vera push remota dal server Render (con ritardo di 4s per chiudere/bloccare lo schermo)
  Future<Map<String, dynamic>> testServerRemotePush({int delaySeconds = 4, String channelType = 'invito'}) async {
    String clientDiag = '';
    if (Platform.isIOS) {
      try {
        await _settingsMethodChannel.invokeMethod('registerAPNs');
      } catch (_) {}
    }

    await syncCurrentDeviceToken(forceRefresh: false);

    if (Platform.isIOS) {
      try {
        final nativeDiag = await _settingsMethodChannel.invokeMethod<dynamic>('getPushDiagnostics');
        if (nativeDiag is Map) {
          final hasApns = nativeDiag['hasApnsToken'] == true;
          final apnsErr = (nativeDiag['apnsError'] ?? '').toString().trim();
          String? fcmErr;
          String? localTk;
          try {
            localTk = await _messaging?.getToken();
          } catch (e) {
            fcmErr = e.toString();
          }
          if (!hasApns || localTk == null || localTk.isEmpty) {
            clientDiag = ' [APNs=${hasApns ? "OK" : "NO"}'
                '${apnsErr.isNotEmpty ? ", apnsErr=$apnsErr" : ""}'
                '${fcmErr != null ? ", fcmErr=$fcmErr" : ""}]';
          }
        }
      } catch (_) {}
    }

    final cur = ApiService().currentUser;
    if (cur == null) {
      return {'success': false, 'error': 'Utente non autenticato$clientDiag'};
    }
    for (final url in ApiService().baseUrls) {
      try {
        final res = await http
            .post(
              Uri.parse('$url/notifiche/test-push-reale'),
              headers: ApiService().defaultHeaders,
              body: jsonEncode({
                'utente': cur.nickname.isNotEmpty ? cur.nickname : cur.nome,
                'delaySeconds': delaySeconds,
                'tipo': channelType,
              }),
            )
            .timeout(const Duration(seconds: 12));
        if (res.body.isNotEmpty) {
          final map = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
          if (map['success'] != true && clientDiag.isNotEmpty) {
            map['error'] = '${map['error'] ?? 'Errore push'}$clientDiag';
          }
          return map;
        }
      } catch (e) {
        return {'success': false, 'error': '$e$clientDiag'};
      }
    }
    return {'success': false, 'error': 'Server non raggiungibile$clientDiag'};
  }

  /// Canali di notifica nativi Android categorizzati (permettono la personalizzazione del suono nel sistema)
  static const AndroidNotificationChannel channelBonus = AndroidNotificationChannel(
    'fantaeventi_bonus',
    '🏆 Assegnazione Bonus',
    description: 'Suono e notifiche quando ricevi un bonus o punti positivi',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelMalus = AndroidNotificationChannel(
    'fantaeventi_malus',
    '💀 Assegnazione Malus',
    description: 'Suono e notifiche quando ricevi un malus o penalità',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelVar = AndroidNotificationChannel(
    'fantaeventi_var',
    '⚖️ F.E.A.R. & Giudice Arbitro',
    description: 'Suono e notifiche per verifiche F.E.A.R., testimonianze e sentenze',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelInvites = AndroidNotificationChannel(
    'fantaeventi_invites',
    '🎉 Inviti & Amicizie',
    description: 'Notifiche per nuovi inviti ad eventi o richieste di amicizia',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelRules = AndroidNotificationChannel(
    'fantaeventi_rules',
    '📜 Nuove Regole Approvate',
    description: 'Suono quando una proposta supera il quorum ed entra nel catalogo',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelGeneral = AndroidNotificationChannel(
    'fantaeventi_channel',
    '🗳️ Nuove Proposte & Votazioni',
    description: 'Suono quando un partecipante propone un nuovo Bonus/Malus da votare',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static const AndroidNotificationChannel channelAllOther = AndroidNotificationChannel(
    'fantaeventi_general',
    '🔔 Generali',
    description: 'Tutti gli altri tipi di notifiche',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  /// Ritorna il canale nativo Android appropriato in base alla tipologia di notifica
  static AndroidNotificationChannel getChannelForType(String? tipo) {
    final t = (tipo ?? '').toLowerCase().trim();
    // 1. VAR & Giudice Arbitro (richieste, testimonianze ed esito VAR)
    if (t.startsWith('var')) return channelVar;
    // 2. Inviti ad eventi & Richieste di Amicizia
    if (t.contains('invito') || t.contains('amicizia')) return channelInvites;
    // 3. Nuove Regole Approvate / Rifiutate
    if (t == 'bonus_approvato' ||
        t == 'malus_approvato' ||
        t == 'regola_approvata' ||
        t == 'regola_rifiutata' ||
        t.contains('approvat')) {
      return channelRules;
    }
    // 4. Nuove Proposte e Votazioni live da votare
    if (t == 'bonus_malus' || t.contains('proposta') || t.contains('vota')) {
      return channelGeneral;
    }
    // 5. Assegnazione Malus (penalità assegnate a un giocatore)
    if (t.contains('malus')) return channelMalus;
    // 6. Assegnazione Bonus (punti assegnati a un giocatore)
    if (t.contains('bonus')) return channelBonus;
    // 7. Generali (ultimi 10 minuti, evento concluso, benvenuto e tutti gli altri avvisi)
    return channelAllOther;
  }

  /// Inizializza Firebase Messaging e le notifiche locali
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      try {
        await Firebase.initializeApp();
      } catch (e) {
        debugPrint('Firebase initializeApp notice: $e');
      }

      try {
        _messaging = FirebaseMessaging.instance;
      } catch (e) {
        debugPrint('FirebaseMessaging instance notice: $e');
      }

      // Registra il gestore in background se messaging è disponibile
      if (_messaging != null) {
        try {
          FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
        } catch (e) {
          debugPrint('Notice onBackgroundMessage: $e');
        }
      }

      // Registra tutti i canali di notifica su Android
      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        try {
          await androidPlugin.deleteNotificationChannel(channelId: 'fantaeventi_bonus_channel');
          await androidPlugin.deleteNotificationChannel(channelId: 'fantaeventi_malus_channel');
          await androidPlugin.deleteNotificationChannel(channelId: 'fantaeventi_bonus_channel_v2');
          await androidPlugin.deleteNotificationChannel(channelId: 'fantaeventi_malus_channel_v2');
        } catch (_) {}

        await androidPlugin.createNotificationChannel(channelBonus);
        await androidPlugin.createNotificationChannel(channelMalus);
        await androidPlugin.createNotificationChannel(channelVar);
        await androidPlugin.createNotificationChannel(channelInvites);
        await androidPlugin.createNotificationChannel(channelRules);
        await androidPlugin.createNotificationChannel(channelGeneral);
        await androidPlugin.createNotificationChannel(channelAllOther);
      }

      // Configurazione iniziale di flutter_local_notifications
      const AndroidInitializationSettings initAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
      const DarwinInitializationSettings initDarwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const InitializationSettings initSettings = InitializationSettings(
        android: initAndroid,
        iOS: initDarwin,
      );

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final payloadStr = response.payload;
          if (payloadStr != null && payloadStr.isNotEmpty) {
            try {
              final data = jsonDecode(payloadStr) as Map<String, dynamic>;
              handleNotificationClick(data);
            } catch (_) {}
          }
        },
      );

      // Carica eventuali suoni personalizzati salvati su iOS
      await _loadSavedIosCustomSounds();

      // Richiede i permessi di sistema (Android 13+ e iOS)
      await requestPermissions();

      // 1. Notifiche in PRIMO PIANO (App aperta e attiva) e guardie di sessione
      ApiService.onCurrentUserBanned = () {
        enforceAccountSuspension();
      };
      ApiService.onSessionDisplaced = (msg) {
        enforceSessionDisplaced(msg);
      };

      try {
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          final tipoMsg = (message.data['tipo'] ?? '').toString().toLowerCase().trim();
          if (tipoMsg == 'session_displaced') {
            final newSid = (message.data['newSessionId'] ?? '').toString().trim();
            final targetUser = (message.data['utente'] ?? '').toString().trim();
            final curUser = ApiService().currentUser;
            final curSid = ApiService().currentSessionId;
            final isSameUser = curUser != null &&
                (targetUser.isEmpty ||
                    ApiService().isSamePerson(curUser.nickname, targetUser) ||
                    ApiService().isSamePerson(curUser.nome, targetUser));
            final isAlreadyNewSession = newSid.isNotEmpty && curSid.isNotEmpty && newSid == curSid;
            if (isSameUser && !isAlreadyNewSession) {
              enforceSessionDisplaced();
            }
            return;
          }
          _showForegroundNotification(message);
          if (tipoMsg == 'ban_utente') {
            enforceAccountSuspension();
            return;
          }
          onNotificationReceived?.call();
        });

        // 2. Notifica cliccata con App in BACKGROUND
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          handleNotificationClick(message.data);
        });

        // 3. Notifica cliccata con App CHIUSA / TERMINATA (FCM remota o notifica locale Android)
        if (_messaging != null) {
          final initialMessage = await _messaging!.getInitialMessage();
          if (initialMessage != null && initialMessage.data.isNotEmpty) {
            handleNotificationClick(initialMessage.data);
          }

          // Ascolta eventuali rinnovi del token FCM
          _messaging!.onTokenRefresh.listen((newToken) {
            syncCurrentDeviceToken(overrideToken: newToken);
          });
        }

        try {
          final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
          if (launchDetails?.didNotificationLaunchApp == true) {
            final payloadStr = launchDetails?.notificationResponse?.payload;
            if (payloadStr != null && payloadStr.isNotEmpty) {
              final data = jsonDecode(payloadStr) as Map<String, dynamic>;
              handleNotificationClick(data);
            }
          }
        } catch (_) {}
      } catch (e) {
        debugPrint('Notice ascoltatori FirebaseMessaging: $e');
      }

      // Rimuove eventuale vecchia copia locale del service account dal dispositivo per sicurezza
      unawaited(SharedPreferences.getInstance().then((prefs) => prefs.remove('cached_firebase_service_account_v1')));

      _isInitialized = true;
      debugPrint('PushNotificationService inizializzato con successo (Server-Side FCM v1).');
    } catch (e) {
      debugPrint('PushNotificationService initialize notice: $e');
    }
  }

  /// Richiede all'utente i permessi di notifica
  Future<void> requestPermissions() async {
    try {
      if (_messaging != null) {
        final settings = await _messaging!.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        if (Platform.isIOS) {
          await _messaging!.setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );
          if (settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional) {
            try {
              await _settingsMethodChannel.invokeMethod('registerAPNs');
            } catch (_) {}
            unawaited(syncCurrentDeviceToken());
          }
        }
      }

      await _localNotifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Notice richiesta permessi push: $e');
    }
  }

  /// Mostra la notifica heads-up nella tendina quando l'app è in primo piano
  void _showForegroundNotification(RemoteMessage message) {
    // Su iOS la presentazione nativa APNs (alert + badge + suono .caf) è già attiva tramite setForegroundNotificationPresentationOptions
    if (Platform.isIOS) return;

    final notification = message.notification;
    final title = notification?.title ?? message.data['titolo'] ?? 'FantaEventi';
    final body = notification?.body ?? message.data['messaggio'] ?? '';

    if (body.isEmpty) return;

    final targetChannel = getChannelForType(message.data['tipo']);

    _localNotifications.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          targetChannel.id,
          targetChannel.name,
          channelDescription: targetChannel.description,
          icon: '@mipmap/ic_launcher',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          color: const Color(0xFFCEFF32),
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  /// Apre le impostazioni native di sistema Android per un canale di notifica (o per l'app)
  Future<void> openChannelSettings([String? channelId]) async {
    try {
      await _settingsMethodChannel.invokeMethod('openNotificationSettings', {
        'channelId': channelId,
      });
    } catch (e) {
      debugPrint('Errore apertura impostazioni canale $channelId: $e');
    }
  }

  /// Invia una notifica di test istantanea su un canale specifico per verificare suoni e vibrazione
  Future<void> triggerTestNotification({
    required String channelId,
    required String title,
    required String body,
  }) async {
    AndroidNotificationChannel ch = channelAllOther;
    if (channelId == channelGeneral.id) ch = channelGeneral;
    if (channelId == channelBonus.id) ch = channelBonus;
    if (channelId == channelMalus.id) ch = channelMalus;
    if (channelId == channelVar.id) ch = channelVar;
    if (channelId == channelInvites.id) ch = channelInvites;
    if (channelId == channelRules.id) ch = channelRules;

    final iosSoundFile = Platform.isIOS ? _iosCustomSoundFiles[ch.id] : null;

    await _localNotifications.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          ch.id,
          ch.name,
          channelDescription: ch.description,
          icon: '@mipmap/ic_launcher',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          color: const Color(0xFFCEFF32),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          sound: (iosSoundFile != null && iosSoundFile.isNotEmpty) ? iosSoundFile : null,
        ),
      ),
      payload: jsonEncode({'tipo': 'test', 'channelId': ch.id}),
    );
  }

  /// Sincronizza il token FCM dell'utente loggato su MongoDB Atlas (protetto da coda seriale contro race condition)
  Future<void> _syncTokenQueue = Future.value();
  String? _lastVerifiedUserTokenKey;

  Future<void> syncCurrentDeviceToken({String? overrideToken, bool forceRefresh = false}) {
    final completer = Completer<void>();
    final prev = _syncTokenQueue;
    _syncTokenQueue = completer.future;

    return () async {
      try {
        await prev;
      } catch (_) {}
      try {
        await _doSyncCurrentDeviceToken(overrideToken: overrideToken, forceRefresh: forceRefresh);
      } finally {
        completer.complete();
      }
    }();
  }

  Future<void> _doSyncCurrentDeviceToken({String? overrideToken, bool forceRefresh = false}) async {
    try {
      if (_messaging == null) {
        try {
          _messaging = FirebaseMessaging.instance;
        } catch (_) {}
      }
      if (_messaging == null) return;

      final cur = ApiService().currentUser;
      if (cur == null) return;

      final prefs = await SharedPreferences.getInstance();

      if (forceRefresh) {
        try {
          _lastVerifiedUserTokenKey = null;
          await _messaging!.deleteToken();
          await Future.delayed(const Duration(milliseconds: 1200));
          debugPrint('FCM Token resettato su richiesta esplicita');
        } catch (e) {
          debugPrint('Notice deleteToken: $e');
        }
      }

      String? token = overrideToken;
      if (token == null || token.isEmpty) {
        if (Platform.isIOS) {
          // Su iOS attendiamo che Apple consegni il token APNs prima di chiedere il token FCM
          try {
            await _settingsMethodChannel.invokeMethod('registerAPNs');
          } catch (_) {}
          for (int i = 0; i < 10; i++) {
            try {
              final apns = await _messaging!.getAPNSToken();
              if (apns != null && apns.isNotEmpty) break;
            } catch (_) {}
            await Future.delayed(const Duration(milliseconds: 700));
          }
        }

        for (int attempt = 0; attempt < 4; attempt++) {
          try {
            token = await _messaging!.getToken();
            if (token != null && token.isNotEmpty) break;
          } catch (e) {
            debugPrint('Attesa emissione token FCM (tentativo ${attempt + 1}): $e');
          }
          await Future.delayed(const Duration(milliseconds: 1000));
        }
      }

      if (Platform.isIOS && _iosCustomSoundFiles.isNotEmpty) {
        unawaited(_syncIosCustomSoundsToBackend());
      }

      if (token != null && token.isNotEmpty) {
        final userKey = '${cur.nickname.toLowerCase()}|$token';
        if (!forceRefresh && _lastVerifiedUserTokenKey == userKey) {
          return;
        }

        final accepted = await ApiService().salvaFcmToken(token);
        if (accepted) {
          _lastVerifiedUserTokenKey = userKey;
          await prefs.setString('cached_fcm_token', token);
          debugPrint('✅ FCM Token registrato e verificato per ${cur.nickname}: $token');
        } else {
          // Il server ha rilevato che Google FCM considera questo token UNREGISTERED (404)!
          // Auto-guarigione immediata: forziamo Google Play Services ad emettere un nuovo token pulito!
          debugPrint('🔄 Token FCM locale obsoleto (UNREGISTERED), rigenerazione automatica in corso...');
          _lastVerifiedUserTokenKey = null;
          await prefs.remove('cached_fcm_token');
          try {
            await _messaging!.deleteToken();
            await Future.delayed(const Duration(milliseconds: 1500));
            final freshToken = await _messaging!.getToken();
            if (freshToken != null && freshToken.isNotEmpty && freshToken != token) {
              final okRetry = await ApiService().salvaFcmToken(freshToken);
              if (okRetry) {
                _lastVerifiedUserTokenKey = '${cur.nickname.toLowerCase()}|$freshToken';
                await prefs.setString('cached_fcm_token', freshToken);
                debugPrint('✅ Nuovo FCM Token rigenerato con successo per ${cur.nickname}: $freshToken');
              }
            }
          } catch (e) {
            debugPrint('Errore rigenerazione FCM token: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Errore sync FCM token: $e');
    }
  }

  /// Legge rapidamente il token FCM locale (se disponibile) senza bloccare il login
  Future<String?> peekCurrentToken() async {
    try {
      _messaging ??= FirebaseMessaging.instance;
      return await _messaging?.getToken().timeout(const Duration(milliseconds: 1200));
    } catch (_) {
      return null;
    }
  }

  /// Pulisce solo lo stato locale del token FCM (usato quando la sessione è stata sostituita da un altro dispositivo)
  Future<void> clearLocalTokenState() async {
    _lastVerifiedUserTokenKey = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_fcm_token');
    } catch (_) {}
  }

  /// Rimuove il token FCM corrente dal profilo MongoDB Atlas (chiamato al Logout)
  Future<void> unregisterCurrentDeviceToken() async {
    _lastVerifiedUserTokenKey = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('cached_fcm_token');
      final token = await _messaging?.getToken();
      if (token != null && token.isNotEmpty) {
        await ApiService().rimuoviFcmToken(token);
      }
    } catch (_) {}
  }

  /// Gestisce il tocco su una notifica da tendina:
  /// - Se l'utente è loggato (Remember Me attivo): naviga subito alla destinazione (o la accoda se la UI sta ancora montando il primo frame).
  /// - Se NON è loggato: salva i dati in pendingNotificationData in attesa del Login.
  void handleNotificationClick(Map<String, dynamic> data) {
    if (data.isEmpty) return;

    // Guardia anti-doppio tap / doppia emissione ravvicinata (FCM + local plugin)
    final fp = '${data['tipo'] ?? ''}|${data['eventoId'] ?? ''}|${data['bonusId'] ?? ''}|${data['varId'] ?? ''}';
    final now = DateTime.now();
    if (_lastClickFingerprint == fp &&
        _lastClickTimestamp != null &&
        now.difference(_lastClickTimestamp!).inMilliseconds < 1800) {
      return;
    }
    _lastClickFingerprint = fp;
    _lastClickTimestamp = now;

    final curUser = ApiService().currentUser;
    final navCtx = navigatorKey.currentContext;
    if (curUser != null && navCtx != null) {
      // Già autenticato e albero di navigazione pronto: naviga subito
      navigateWithData(data, navCtx);
    } else {
      // App appena avviata da chiusa (prima di runApp) oppure utente non ancora loggato:
      // HomeView / LoginView consumeranno pendingNotificationData appena montate!
      pendingNotificationData = Map<String, dynamic>.from(data);
      debugPrint('Notifica memorizzata per apertura automatica all\'avvio: $data');
    }
  }

  /// Indica se c'è una destinazione in attesa di essere aperta dopo l'avvio o il login
  static bool get hasPendingRoute => pendingNotificationData != null && pendingNotificationData!.isNotEmpty;

  /// Consuma la destinazione pendente dopo l'avvio della HomeView o l'avvenuto login
  static void consumePendingRoute([BuildContext? context]) {
    if (pendingNotificationData == null) return;
    final data = Map<String, dynamic>.from(pendingNotificationData!);
    pendingNotificationData = null;
    navigateWithData(data, context);
  }

  /// Esegue la navigazione verso la schermata corretta in base al tipo di notifica
  static void navigateWithData(Map<String, dynamic> data, [BuildContext? context]) {
    final navContext = context ?? navigatorKey.currentContext;
    if (navContext == null) {
      pendingNotificationData = Map<String, dynamic>.from(data);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final retryCtx = navigatorKey.currentContext;
        if (retryCtx != null && pendingNotificationData != null) {
          final pending = Map<String, dynamic>.from(pendingNotificationData!);
          pendingNotificationData = null;
          _performNavigation(retryCtx, pending);
        }
      });
      return;
    }

    _performNavigation(navContext, data);
  }

  static void _apriCentroNotifiche(BuildContext context) {
    final activeCtx = navigatorKey.currentContext ?? context;
    if (!activeCtx.mounted) return;
    showModalBottomSheet(
      context: activeCtx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: NotificationsModal(
          onRefreshHome: () => instance.onRefreshHomeData?.call(),
          onNavigateTab: (tabIdx) => instance.onSwitchHomeTab?.call(tabIdx),
        ),
      ),
    );
  }

  static void _tornaAllaHomeRoot({int tabIndex = 0}) {
    final nav = navigatorKey.currentState;
    if (nav != null && nav.canPop()) {
      nav.popUntil((route) => route.isFirst);
    }
    instance.onSwitchHomeTab?.call(tabIndex);
    instance.onRefreshHomeData?.call();
  }

  static void _performNavigation(BuildContext context, Map<String, dynamic> data) async {
    final tipo = (data['tipo'] ?? '').toString().trim().toLowerCase();
    final eventoId = (data['eventoId'] ?? '').toString().trim();
    final bonusId = (data['bonusId'] ?? '').toString().trim();
    final varId = (data['varId'] ?? data['idRichiestaVar'] ?? '').toString().trim();

    try {
      // 1. GESTIONE IMMEDIATA BAN ACCOUNT
      if (tipo == 'ban_utente') {
        enforceAccountSuspension();
        return;
      }

      // 2. NUOVA PROPOSTA BONUS/MALUS DA VOTARE -> Precisa sulla votazione cliccata (con Votazioni Live sotto!)
      if (tipo == 'votazione' || tipo == 'bonus_malus' || tipo.contains('proposta')) {
        _tornaAllaHomeRoot(tabIndex: 2);
        final votazioni = await ApiService().getVotazioni();
        Votazione? targetVote;

        // Priorità 1: Match rigoroso ed esclusivo per bonusId (mai mischiare con altre proposte dello stesso evento!)
        if (bonusId.isNotEmpty) {
          final cleanBId = bonusId.toLowerCase();
          for (final vot in votazioni) {
            final vId = vot.id.trim().toLowerCase();
            final vBmId = (vot.bonusMalus?.id ?? '').trim().toLowerCase();
            if (vId == cleanBId || (vBmId.isNotEmpty && vBmId == cleanBId)) {
              targetVote = vot;
              break;
            }
          }
        }

        // Priorità 2: Solo se bonusId non era presente, cerca l'ULTIMA votazione ancora IN CORSO di quell'evento
        if (targetVote == null && eventoId.isNotEmpty) {
          final cleanEvId = eventoId.toLowerCase();
          final activeForEvent = votazioni.where((vot) {
            final bmEv = (vot.bonusMalus?.eventoId ?? '').trim().toLowerCase();
            return bmEv == cleanEvId && vot.stato.trim().toLowerCase() == 'in_corso';
          }).toList();
          if (activeForEvent.isNotEmpty) {
            targetVote = activeForEvent.last;
          }
        }

        final nav = navigatorKey.currentState;
        if (targetVote != null && nav != null) {
          final vToOpen = targetVote;
          nav.push(
            MaterialPageRoute(builder: (_) => VoteView(votazione: vToOpen)),
          );
        }
        // Se la proposta era già stata cancellata, l'utente si trova già nella tab "Votazioni Live" (Tab 2)!
        return;
      }

      // 3. REGOLA APPROVATA O RIFIUTATA
      if (tipo == 'bonus_approvato' ||
          tipo == 'malus_approvato' ||
          tipo == 'regola_approvata' ||
          tipo.contains('approvat')) {
        // Porta direttamente nella tab "Bonus / Malus" (Tab 1) dove la regola approvata è ora attiva!
        _tornaAllaHomeRoot(tabIndex: 1);
        return;
      }
      if (tipo == 'regola_rifiutata') {
        _tornaAllaHomeRoot(tabIndex: 2);
        if (bonusId.isNotEmpty) {
          final votazioni = await ApiService().getVotazioni();
          final cleanBId = bonusId.toLowerCase();
          for (final vot in votazioni) {
            if (vot.id.trim().toLowerCase() == cleanBId ||
                (vot.bonusMalus?.id ?? '').trim().toLowerCase() == cleanBId) {
              navigatorKey.currentState?.push(
                MaterialPageRoute(builder: (_) => VoteView(votazione: vot)),
              );
              break;
            }
          }
        }
        return;
      }

      // 4. TRIBUNALE F.E.A.R. (Giudice, Testimone, Esito Sentenza)
      if (tipo.startsWith('var')) {
        if ((tipo == 'var_richiesta_giudice' ||
                tipo == 'var_giudice' ||
                tipo == 'richiesta_var' ||
                tipo.contains('giudice')) &&
            varId.isNotEmpty) {
          _tornaAllaHomeRoot(tabIndex: 0);
          final activeCtx = navigatorKey.currentContext ?? context;
          if (activeCtx.mounted) {
            showModalBottomSheet(
              context: activeCtx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => VarDecisionModal(
                varId: varId,
                onResolved: () => instance.onRefreshHomeData?.call(),
              ),
            );
          }
          return;
        }

        if ((tipo == 'var_testimone' || tipo.contains('testimone')) && varId.isNotEmpty) {
          _tornaAllaHomeRoot(tabIndex: 0);
          final activeCtx = navigatorKey.currentContext ?? context;
          if (activeCtx.mounted) {
            showModalBottomSheet(
              context: activeCtx,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => VarWitnessModal(
                varId: varId,
                onVoted: () => instance.onRefreshHomeData?.call(),
              ),
            );
          }
          return;
        }

        // Esito sentenza F.E.A.R.: apri direttamente l'evento per vedere la classifica aggiornata!
        if (tipo == 'var_esito' && eventoId.isNotEmpty) {
          final eventi = await ApiService().getEventi(forceRefresh: true);
          Evento? ev;
          for (final e in eventi) {
            if (e.id.toLowerCase() == eventoId.toLowerCase() ||
                e.titolo.toLowerCase() == eventoId.toLowerCase()) {
              ev = e;
              break;
            }
          }
          if (ev != null) {
            _tornaAllaHomeRoot(tabIndex: 0);
            final evToOpen = ev;
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => EventDetailView(
                  evento: evToOpen,
                  onRefresh: () => instance.onRefreshHomeData?.call(),
                ),
              ),
            );
            return;
          }
        }

        _tornaAllaHomeRoot(tabIndex: 0);
        final activeCtx = navigatorKey.currentContext ?? context;
        if (activeCtx.mounted) {
          _apriCentroNotifiche(activeCtx);
        }
        return;
      }

      // 5. EVENTI, INVITI, RISPOSTE INVITO, USCITE EVENTO E ASSEGNAZIONI PUNTI
      if (tipo == 'invito' ||
          tipo == 'risposta_invito' ||
          tipo == 'info_evento' ||
          tipo == 'evento_annullato' ||
          tipo == 'evento' ||
          tipo == 'evento_in_scadenza' ||
          tipo == 'evento_concluso' ||
          tipo == 'assegnazione_bonus' ||
          tipo == 'assegnazione_malus' ||
          eventoId.isNotEmpty) {
        if (eventoId.isNotEmpty) {
          final eventi = await ApiService().getEventi(forceRefresh: true);
          Evento? ev;
          for (final e in eventi) {
            if (e.id.toLowerCase() == eventoId.toLowerCase() ||
                e.titolo.toLowerCase() == eventoId.toLowerCase()) {
              ev = e;
              break;
            }
          }
          if (ev != null) {
            _tornaAllaHomeRoot(tabIndex: 0);
            final evToOpen = ev;
            navigatorKey.currentState?.push(
              MaterialPageRoute(
                builder: (_) => EventDetailView(
                  evento: evToOpen,
                  onRefresh: () => instance.onRefreshHomeData?.call(),
                ),
              ),
            );
            return;
          }
        }
        _tornaAllaHomeRoot(tabIndex: 0);
        return;
      }

      // 6. SEGNALAZIONI & MODERAZIONE
      if (tipo == 'segnalazione_utente') {
        _tornaAllaHomeRoot(tabIndex: 0);
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const ProfileView(openModerationOnStart: true)),
        );
        return;
      }
      if (tipo == 'ammonizione_utente' || tipo == 'riabilita_utente' || tipo == 'blocco_utente') {
        _tornaAllaHomeRoot(tabIndex: 0);
        final activeCtx = navigatorKey.currentContext ?? context;
        if (activeCtx.mounted) {
          _apriCentroNotifiche(activeCtx);
        }
        return;
      }

      // 7. AMICIZIE (Richiesta ricevuta -> Centro Notifiche per accettare; Accettata/Sblocco -> Lista Amici nel Profilo)
      if (tipo == 'richiesta_amicizia') {
        _tornaAllaHomeRoot(tabIndex: 0);
        final activeCtx = navigatorKey.currentContext ?? context;
        if (activeCtx.mounted) {
          _apriCentroNotifiche(activeCtx);
        }
        return;
      }
      if (tipo.contains('amicizia') || tipo == 'sblocco_utente') {
        _tornaAllaHomeRoot(tabIndex: 0);
        navigatorKey.currentState?.push(
          MaterialPageRoute(builder: (_) => const ProfileView(openFriendsOnStart: true)),
        );
        return;
      }

      // 8. NOTIFICHE GENERALI / BENVENUTO / TEST -> Porta direttamente sulla Home (Feed Eventi)
      _tornaAllaHomeRoot(tabIndex: 0);
    } catch (e) {
      debugPrint('Errore durante il routing da notifica: $e');
      _tornaAllaHomeRoot(tabIndex: 0);
    }
  }

  // --- MOTORE DI DISPATCH FCM v1 TRAMITE BACKEND RENDER (ZERO CHIAVI SUL TELEFONO) ---

  /// Invia una notifica push istantanea ai token FCM dei nickname destinatari tramite il backend sicuro
  Future<void> inviaPushAUtenti(
    List<String> destinatariNicknames, {
    required String titolo,
    required String messaggio,
    Map<String, dynamic>? data,
  }) async {
    if (destinatariNicknames.isEmpty) return;

    for (final url in ApiService().baseUrls) {
      try {
        final response = await http
            .post(
              Uri.parse('$url/notifiche/push'),
              headers: ApiService().defaultHeaders,
              body: jsonEncode({
                'destinatari': destinatariNicknames,
                'titolo': titolo,
                'messaggio': messaggio,
                'data': data ?? <String, dynamic>{},
              }),
            )
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          debugPrint('✅ Push FCM v1 recapitata tramite backend a $destinatariNicknames ($titolo)');
          return;
        }
      } catch (e) {
        debugPrint('Errore inviaPushAUtenti tramite backend: $e');
      }
    }
  }
}
