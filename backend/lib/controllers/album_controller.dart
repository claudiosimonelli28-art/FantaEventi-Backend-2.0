import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import '../db/db_service.dart';
import '../utils/auth_token_helper.dart';
import '../utils/italian_time.dart';
import '../utils/nickname_helper.dart';
import 'utente_controller.dart';

class AlbumController {
  /// Durata minima dell'evento per abilitare l'Album Segreto (20 min per test; modificabile in futuro a 60 min)
  static const int minDurataMinutiAlbum = 20;

  /// L'elenco iniziale dell'album concluso restituisce solo i metadati leggeri (<2 KB, ~35 ms)
  /// mentre ogni foto Base64 viene scaricata singolarmente on-demand tramite GET /api/album/foto,
  /// evitando qualsiasi timeout su reti mobili 4G/5G anche con decine di foto ad alta risoluzione.
  /// Converte in sicurezza interi BSON a 32 o 64 bit (incluso `Int64` di `package:fixnum` usato da `mongo_dart`
  /// per i timestamp epoch in millisecondi, che in Dart non implementa `num`).
  static int? _parseIntSafe(dynamic val) {
    if (val == null) return null;
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val.toString().trim());
  }

  static SelectorBuilder _buildEventoFotoSelector(
    String canonicalEvId,
    String rawInputId,
    Map<String, dynamic> evDoc,
  ) {
    final Set<String> candidateIds = <String>{
      canonicalEvId.trim(),
      rawInputId.trim(),
      (evDoc['id'] ?? '').toString().trim(),
    }..removeWhere((s) => s.isEmpty);

    SelectorBuilder? sel;
    for (final cid in candidateIds) {
      sel = sel == null ? where.eq('eventoId', cid) : sel.or(where.eq('eventoId', cid));
    }
    return sel ?? where.eq('eventoId', canonicalEvId);
  }

  static final Map<String, Future<String?>> _inFlightAiFutures = <String, Future<String?>>{};
  static final Set<String> _backgroundQueuesRunningForEvent = <String>{};
  static String? _cachedWorkingModel;

  /// Fallback neutri di sola emergenza (usati esclusivamente se la rete verso Gemini è offline:
  /// non menzionano mai facce, cibo o pose per non risultare fuori contesto su foto di oggetti).
  static const List<String> _fallbackRoasts = [
    'Inquadratura talmente criptica che persino il F.E.A.R. ha chiesto la moviola per capire il senso di questo scatto.',
    'Hai davvero sprecato uno scatto del Rullino Segreto per immortalare esattamente questo momento?',
    'Tra tutte le cose che potevi fotografare stasera, hai scelto proprio questa: scelta artistica discutibile.',
    'Il coraggio non ti manca: hai premuto "Conferma e Sigilla" con una sicurezza invidiabile.',
    'Livello di regia fotografica: documentario sperimentale girato alle due di notte.',
    'Questa foto abbassa ufficialmente la media artistica dell\'evento di almeno quindici punti Fanta.',
    'Quando pensi di aver catturato lo scatto memorabile della serata, ma il rullino racconta un\'altra storia.',
    'Scatto da archiviare subito tra le prove inspiegabili di questa serata.',
  ];

  static String _pickDeterministicFallbackRoast(String seed, String autore) {
    int hash = 0;
    for (int i = 0; i < seed.length; i++) {
      hash = ((hash * 31) + seed.codeUnitAt(i)) & 0x7fffffff;
    }
    final base = _fallbackRoasts[hash % _fallbackRoasts.length];
    if (hash % 3 == 0 && autore.trim().isNotEmpty) {
      return '@$autore, ${base[0].toLowerCase()}${base.substring(1)}';
    }
    return base;
  }

  /// Verifica se l'evento ha durata >= minDurataMinutiAlbum e non è un tutorial o annullato
  static ({
    bool isEligible,
    bool isConcluso,
    bool isAnnullato,
    int durataMinuti,
    DateTime dtStart,
    DateTime dtEnd,
    String eventoTitolo,
    String creatore,
  }) _analizzaStatoEvento(Map<String, dynamic> evDoc) {
    final now = ItalianTime.now();
    final dtStart = DateTime.tryParse((evDoc['data'] ?? '').toString()) ?? now;
    final dtEnd = DateTime.tryParse((evDoc['dataFine'] ?? '').toString()) ??
        dtStart.add(const Duration(hours: 4));
    final rawStato = (evDoc['stato'] ?? 'in_programma').toString().trim().toLowerCase();
    final titolo = (evDoc['titolo'] ?? evDoc['nome'] ?? 'Evento').toString().trim();
    final creatore = (evDoc['propostoDa'] ?? evDoc['creatore'] ?? '').toString().trim();
    final bool isTutorial = evDoc['isTutorial'] == true ||
        titolo.toLowerCase().contains('festa di benvenuto');

    final rawPart = (evDoc['partecipanti'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        <String>[];
    final bool haAltri = rawPart.any(
      (p) => p.toLowerCase() != creatore.toLowerCase(),
    );

    bool isAnnullato = rawStato == 'annullato';
    if (!isAnnullato && now.isAfter(dtStart) && !now.isAfter(dtEnd) && !haAltri) {
      isAnnullato = true;
    }
    // Se anche dopo dtEnd non c'erano mai stati altri partecipanti oltre al creatore, è annullato
    if (!isAnnullato && now.isAfter(dtEnd) && !haAltri && rawStato != 'concluso') {
      isAnnullato = true;
    }

    final bool isConcluso = !isAnnullato && (rawStato == 'concluso' || now.isAfter(dtEnd));
    final int durataMinuti = dtEnd.difference(dtStart).inMinutes;
    final bool isEligible = !isTutorial && !isAnnullato && durataMinuti >= minDurataMinutiAlbum;

    return (
      isEligible: isEligible,
      isConcluso: isConcluso,
      isAnnullato: isAnnullato,
      durataMinuti: durataMinuti,
      dtStart: dtStart,
      dtEnd: dtEnd,
      eventoTitolo: titolo,
      creatore: creatore,
    );
  }

  static bool _isPartecipanteConfermato(
    Map<String, dynamic> evDoc,
    String callerNick,
    List<Map<String, dynamic>> uDocs,
  ) {
    if (callerNick.trim().isEmpty) return false;
    final creatore = (evDoc['propostoDa'] ?? evDoc['creatore'] ?? '').toString().trim();
    if (creatore.isNotEmpty && NicknameHelper.isSame(creatore, callerNick, uDocs)) {
      return true;
    }
    final partList = (evDoc['partecipanti'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        <String>[];
    for (final p in partList) {
      if (NicknameHelper.isSame(p, callerNick, uDocs)) {
        return true;
      }
    }
    return false;
  }

  static Future<Map<String, dynamic>?> _findEventoDoc(String eventoId) async {
    if (eventoId.trim().isEmpty) return null;
    ObjectId? objId;
    try {
      objId = ObjectId.fromHexString(eventoId.trim());
    } catch (_) {}
    if (objId != null) {
      final byObj = await DbService.instance.eventiCollection.findOne(where.id(objId));
      if (byObj != null) return byObj;
    }
    return await DbService.instance.eventiCollection.findOne(
      where.eq('id', eventoId.trim()).or(where.eq('titolo', eventoId.trim())),
    );
  }

  /// POST /api/album/carica
  /// Salva una foto nel Rullino Segreto dell'evento (consentito SOLO ai partecipanti confermati mentre l'evento è in_programma o in_corso).
  Future<Response> caricaFoto(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      if (verifiedCaller.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta per caricare foto.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String eventoIdInput = (data['eventoId'] ?? '').toString().trim();
      String rawBase64 = (data['fotoBase64'] ?? '').toString().trim();

      if (eventoIdInput.isEmpty || rawBase64.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID evento e foto sono obbligatori.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      String mimeType = 'image/jpeg';
      if (rawBase64.startsWith('data:image/')) {
        final commaIdx = rawBase64.indexOf(',');
        if (commaIdx > 5) {
          final header = rawBase64.substring(5, commaIdx);
          final semiIdx = header.indexOf(';');
          if (semiIdx > 0) {
            mimeType = 'image/${header.substring(6, semiIdx)}';
          }
          rawBase64 = rawBase64.substring(commaIdx + 1).trim();
        }
      }

      if (rawBase64.length > 4 * 1024 * 1024) {
        return Response(
          413,
          body: jsonEncode({'error': 'La foto è troppo pesante. Riprova con un\'immagine più leggera.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final evDoc = await _findEventoDoc(eventoIdInput);
      if (evDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String canonicalEvId = evDoc['_id'] is ObjectId
          ? (evDoc['_id'] as ObjectId).oid
          : eventoIdInput;

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final String resolvedCaller = NicknameHelper.resolve(verifiedCaller, uDocs);

      if (!_isPartecipanteConfermato(evDoc, resolvedCaller, uDocs)) {
        return Response.forbidden(
          jsonEncode({
            'error': 'Solo i partecipanti confermati dell\'evento possono scattare o caricare foto nell\'Album!',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final info = _analizzaStatoEvento(evDoc);
      if (info.isAnnullato) {
        return Response.forbidden(
          jsonEncode({'error': 'Questo evento è stato annullato.'}),
          headers: {'content-type': 'application/json'},
        );
      }
      if (!info.isEligible) {
        return Response.forbidden(
          jsonEncode({
            'error':
                'L\'Album dell\'Evento è disponibile solo per eventi con durata di almeno $minDurataMinutiAlbum minuti.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }
      if (info.isConcluso) {
        return Response.forbidden(
          jsonEncode({
            'error': 'L\'evento è concluso! Il rullino è chiuso e non si possono più caricare nuove foto.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final now = ItalianTime.now();
      final nowIso = now.toIso8601String();
      final int nowMs = now.millisecondsSinceEpoch;
      final fallbackCaption = _pickDeterministicFallbackRoast(
        '$canonicalEvId|$resolvedCaller|$nowMs|${rawBase64.length}',
        resolvedCaller,
      );

      final bool hasGemini = DbService.geminiApiKey.isNotEmpty;
      final fotoMap = <String, dynamic>{
        'eventoId': canonicalEvId,
        'autore': resolvedCaller,
        'dataCaricamento': nowIso,
        'timestampMs': nowMs,
        'mimeType': mimeType,
        'fotoBase64': 'data:$mimeType;base64,$rawBase64',
        'commentoIronico': fallbackCaption,
        'aiStatus': hasGemini ? 'pending' : 'fallback',
      };

      final insertRes = await DbService.instance.fotoEventoCollection.insertOne(fotoMap);
      final String insertedId = insertRes.id is ObjectId ? (insertRes.id as ObjectId).oid : '';

      // Genera in background la battuta AI personalizzata con Gemini Vision senza rallentare l'upload
      if (hasGemini && insertedId.isNotEmpty) {
        unawaited(
          _generaOSottoscriviRoastGemini(
            fotoIdHex: insertedId,
            cleanBase64: rawBase64,
            mimeType: mimeType,
            autoreNick: resolvedCaller,
            eventoTitolo: info.eventoTitolo,
          ),
        );
      }

      final allMeta = await DbService.instance.fotoEventoCollection
          .find(where.eq('eventoId', canonicalEvId).fields(['autore']))
          .toList();
      int mieCount = 0;
      final Set<String> autoriSet = <String>{};
      for (final m in allMeta) {
        final a = (m['autore'] ?? '').toString().trim();
        if (a.isNotEmpty) {
          autoriSet.add(a.toLowerCase());
          if (NicknameHelper.isSame(a, resolvedCaller, uDocs)) {
            mieCount++;
          }
        }
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'fotoId': insertedId,
          'totaleFoto': allMeta.length,
          'mieFotoCount': mieCount,
          'autoriDistinti': autoriSet.length,
          'message': 'Foto sigillata nel Rullino Segreto! Potrete vederla tutti a evento concluso.',
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore caricaFoto Album: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': 'Impossibile salvare la foto nell\'album: $e'}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// GET /api/album/evento?eventoId=...
  /// - Se l'evento è IN PROGRAMMA o IN CORSO: restituisce SOLO i contatori (ZERO foto, segretezza totale!).
  /// - Se l'evento è CONCLUSO: sblocca l'album in ordine cronologico crescente di caricamento.
  Future<Response> getAlbumEvento(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      if (verifiedCaller.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String eventoIdInput = (request.url.queryParameters['eventoId'] ?? '').toString().trim();
      if (eventoIdInput.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Parametro eventoId mancante.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final evDoc = await _findEventoDoc(eventoIdInput);
      if (evDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String canonicalEvId = evDoc['_id'] is ObjectId
          ? (evDoc['_id'] as ObjectId).oid
          : eventoIdInput;

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final String resolvedCaller = NicknameHelper.resolve(verifiedCaller, uDocs);
      final bool isAdmin = AuthTokenHelper.isAdminRequest(request);

      if (!isAdmin && !_isPartecipanteConfermato(evDoc, resolvedCaller, uDocs)) {
        return Response.forbidden(
          jsonEncode({'error': 'Solo i partecipanti confermati possono accedere all\'Album dell\'evento.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final info = _analizzaStatoEvento(evDoc);
      if (!info.isEligible) {
        return Response.ok(
          jsonEncode({
            'eligible': false,
            'isConcluso': info.isConcluso,
            'minDurataMinuti': minDurataMinutiAlbum,
            'totaleFoto': 0,
            'mieFotoCount': 0,
            'autoriDistinti': 0,
            'foto': <Map<String, dynamic>>[],
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final fotoSelector = _buildEventoFotoSelector(canonicalEvId, eventoIdInput, evDoc);

      // 1. EVENTO ANCORA IN PROGRAMMA O IN CORSO -> SEGRETEZZA TOTALE (nessun dato immagine inviato!)
      if (!info.isConcluso) {
        final metaDocs = await DbService.instance.fotoEventoCollection
            .find(fotoSelector.fields(['autore', 'timestampMs']))
            .toList();

        int mieCount = 0;
        final Set<String> autoriSet = <String>{};
        for (final d in metaDocs) {
          final aut = (d['autore'] ?? '').toString().trim();
          if (aut.isNotEmpty) {
            autoriSet.add(aut.toLowerCase());
            if (NicknameHelper.isSame(aut, resolvedCaller, uDocs)) {
              mieCount++;
            }
          }
        }

        return Response.ok(
          jsonEncode({
            'eligible': true,
            'isConcluso': false,
            'totaleFoto': metaDocs.length,
            'mieFotoCount': mieCount,
            'autoriDistinti': autoriSet.length,
            'foto': <Map<String, dynamic>>[],
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      // 2. EVENTO CONCLUSO -> SBLOCCO ALBUM IN ORDINE CRONOLOGICO DI CARICAMENTO!
      // Restituiamo immediatamente tutti i metadati leggeri ordinati cronologicamente (~35 ms, <2 KB),
      // così l'album si sblocca all'istante senza rischio di timeout anche con decine di foto sotto rete 5G,
      // e ogni singola immagine viene scaricata progressivamente tramite GET /api/album/foto?id=...
      final metaDocs = await DbService.instance.fotoEventoCollection
          .find(
            fotoSelector.fields([
              '_id',
              'eventoId',
              'autore',
              'dataCaricamento',
              'timestampMs',
              'mimeType',
              'commentoIronico',
              'aiStatus',
            ]),
          )
          .toList();

      metaDocs.sort((a, b) {
        final ta = _parseIntSafe(a['timestampMs']) ??
            DateTime.tryParse((a['dataCaricamento'] ?? '').toString())?.millisecondsSinceEpoch ??
            0;
        final tb = _parseIntSafe(b['timestampMs']) ??
            DateTime.tryParse((b['dataCaricamento'] ?? '').toString())?.millisecondsSinceEpoch ??
            0;
        return ta.compareTo(tb);
      });

      int mieCount = 0;
      final Set<String> autoriSet = <String>{};
      final List<Map<String, dynamic>> serializedPhotos = <Map<String, dynamic>>[];

      final List<String> pendingAiIds = <String>[];

      for (int i = 0; i < metaDocs.length; i++) {
        final d = metaDocs[i];
        final String idHex = d['_id'] is ObjectId
            ? (d['_id'] as ObjectId).oid
            : (d['_id']?.toString() ?? '');
        final String aut = NicknameHelper.resolve((d['autore'] ?? '').toString().trim(), uDocs);
        if (aut.isNotEmpty) {
          autoriSet.add(aut.toLowerCase());
          if (NicknameHelper.isSame(aut, resolvedCaller, uDocs)) {
            mieCount++;
          }
        }

        final bool isAlreadyGenerated = (d['aiStatus'] ?? '').toString() == 'generated';
        if (!isAlreadyGenerated && idHex.isNotEmpty) {
          pendingAiIds.add(idHex);
        }

        final int safeTs = _parseIntSafe(d['timestampMs']) ??
            DateTime.tryParse((d['dataCaricamento'] ?? '').toString())?.millisecondsSinceEpoch ??
            0;

        final String initialRoast = (isAlreadyGenerated || DbService.geminiApiKey.isEmpty)
            ? (d['commentoIronico'] ?? '').toString()
            : 'L\'AI sta osservando lo scatto per massacrarlo a dovere...';

        serializedPhotos.add({
          'id': idHex,
          'eventoId': canonicalEvId,
          'autore': aut,
          'dataCaricamento': (d['dataCaricamento'] ?? '').toString(),
          'timestampMs': safeTs,
          'commentoIronico': initialRoast,
          'fotoBase64': '',
          'ordine': i + 1,
        });
      }

      // Se ci sono foto caricate prima dell'attivazione completa di Gemini Vision,
      // avvia una coda sequenziale leggera in background per rigenerare i commenti reali su ogni immagine.
      if (pendingAiIds.isNotEmpty && DbService.geminiApiKey.isNotEmpty) {
        unawaited(
          _accodaUpgradeAlbumInBackground(
            eventoId: canonicalEvId,
            eventoTitolo: info.eventoTitolo,
            pendingPhotoIds: pendingAiIds,
          ),
        );
      }

      return Response.ok(
        jsonEncode({
          'eligible': true,
          'isConcluso': true,
          'totaleFoto': serializedPhotos.length,
          'mieFotoCount': mieCount,
          'autoriDistinti': autoriSet.length,
          'foto': serializedPhotos,
        }),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore getAlbumEvento: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': 'Errore caricamento album evento: $e'}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  /// GET /api/album/foto?id=...
  /// Scarica i byte base64 di una singola foto dell'album SOLO se l'evento è concluso e il chiamante è partecipante confermato.
  Future<Response> getSingolaFoto(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      if (verifiedCaller.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String fotoId = (request.url.queryParameters['id'] ?? '').toString().trim();
      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(fotoId);
      } catch (_) {}
      if (objId == null) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID foto non valido.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final fotoDoc = await DbService.instance.fotoEventoCollection.findOne(where.id(objId));
      if (fotoDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Foto non trovata.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String evId = (fotoDoc['eventoId'] ?? '').toString().trim();
      final evDoc = await _findEventoDoc(evId);
      if (evDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento associato non trovato.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final bool isAdmin = AuthTokenHelper.isAdminRequest(request);
      if (!isAdmin && !_isPartecipanteConfermato(evDoc, verifiedCaller, uDocs)) {
        return Response.forbidden(
          jsonEncode({'error': 'Accesso riservato ai partecipanti dell\'evento.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final info = _analizzaStatoEvento(evDoc);
      if (!info.isConcluso) {
        return Response.forbidden(
          jsonEncode({'error': 'Rullino ancora segreto! Le foto si sbloccano solo a evento concluso.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final String storedB64 = (fotoDoc['fotoBase64'] ?? '').toString();
      final String aiStatus = (fotoDoc['aiStatus'] ?? '').toString();
      String effectiveCommento = (fotoDoc['commentoIronico'] ?? '').toString();

      if (DbService.geminiApiKey.isNotEmpty &&
          aiStatus != 'generated' &&
          storedB64.isNotEmpty) {
        String cleanB64 = storedB64;
        final commaIdx = cleanB64.indexOf(',');
        if (commaIdx > 0) {
          cleanB64 = cleanB64.substring(commaIdx + 1).trim();
        }
        if (cleanB64.isNotEmpty) {
          final uDocsForAutore = uDocs;
          final String autoreResolved = NicknameHelper.resolve(
            (fotoDoc['autore'] ?? 'Giocatore').toString(),
            uDocsForAutore,
          );
          final String? freshCaption = await _generaOSottoscriviRoastGemini(
            fotoIdHex: objId.oid,
            cleanBase64: cleanB64,
            mimeType: (fotoDoc['mimeType'] ?? 'image/jpeg').toString(),
            autoreNick: autoreResolved,
            eventoTitolo: info.eventoTitolo,
          ).timeout(const Duration(seconds: 8), onTimeout: () => null);

          if (freshCaption != null && freshCaption.trim().isNotEmpty) {
            effectiveCommento = freshCaption.trim();
          }
        }
      }

      return Response.ok(
        jsonEncode({
          'id': objId.oid,
          'fotoBase64': storedB64,
          'commentoIronico': effectiveCommento,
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

  /// POST /api/album/elimina-foto
  /// Moderazione contenuti UGC (Apple Guideline 1.2): consente solo all'organizzatore (a evento concluso) o all'Admin Cloud
  /// di rimuovere una foto segnalata/inappropriata dall'album concluso.
  Future<Response> eliminaFotoModerazione(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      if (verifiedCaller.isEmpty) {
        return Response.forbidden(
          jsonEncode({'error': 'Autenticazione richiesta.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String fotoId = (data['fotoId'] ?? '').toString().trim();

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(fotoId);
      } catch (_) {}
      if (objId == null) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID foto non valido.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final fotoDoc = await DbService.instance.fotoEventoCollection.findOne(where.id(objId));
      if (fotoDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Foto già rimossa o non trovata.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final evDoc = await _findEventoDoc((fotoDoc['eventoId'] ?? '').toString());
      final uDocs = await UtenteController.getCachedUtentiDocs();
      final bool isAdmin = AuthTokenHelper.isAdminRequest(request);
      final String creatore = evDoc != null
          ? (evDoc['propostoDa'] ?? evDoc['creatore'] ?? '').toString().trim()
          : '';
      final bool isOrganizzatore = creatore.isNotEmpty &&
          NicknameHelper.isSame(creatore, verifiedCaller, uDocs);

      if (!isAdmin && !isOrganizzatore) {
        return Response.forbidden(
          jsonEncode({'error': 'Solo l\'organizzatore dell\'evento o l\'Amministrazione possono rimuovere una foto per moderazione.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      if (evDoc != null && !isAdmin) {
        final info = _analizzaStatoEvento(evDoc);
        if (!info.isConcluso) {
          return Response.forbidden(
            jsonEncode({'error': 'Il rullino è sigillato fino alla conclusione dell\'evento.'}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      await DbService.instance.fotoEventoCollection.remove(where.id(objId));
      return Response.ok(
        jsonEncode({'success': true, 'fotoId': fotoId}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  static Future<void> _accodaUpgradeAlbumInBackground({
    required String eventoId,
    required String eventoTitolo,
    required List<String> pendingPhotoIds,
  }) async {
    if (_backgroundQueuesRunningForEvent.contains(eventoId)) return;
    _backgroundQueuesRunningForEvent.add(eventoId);
    try {
      // Lascia priorità immediata alle prime slide aperte dall'utente
      await Future.delayed(const Duration(milliseconds: 2200));
      for (final idHex in pendingPhotoIds) {
        if (DbService.geminiApiKey.isEmpty) break;
        if (_inFlightAiFutures.containsKey(idHex)) continue;
        try {
          final objId = ObjectId.fromHexString(idHex);
          final doc = await DbService.instance.fotoEventoCollection.findOne(where.id(objId));
          if (doc == null) continue;
          if ((doc['aiStatus'] ?? '').toString() == 'generated') continue;

          String cleanB64 = (doc['fotoBase64'] ?? '').toString().trim();
          final commaIdx = cleanB64.indexOf(',');
          if (commaIdx > 0) {
            cleanB64 = cleanB64.substring(commaIdx + 1).trim();
          }
          if (cleanB64.isEmpty) continue;

          await _generaOSottoscriviRoastGemini(
            fotoIdHex: idHex,
            cleanBase64: cleanB64,
            mimeType: (doc['mimeType'] ?? 'image/jpeg').toString(),
            autoreNick: (doc['autore'] ?? 'Giocatore').toString(),
            eventoTitolo: eventoTitolo,
          );
        } catch (_) {}
        await Future.delayed(const Duration(milliseconds: 900));
      }
    } finally {
      _backgroundQueuesRunningForEvent.remove(eventoId);
    }
  }

  /// Deduplica le richieste per la stessa foto e salva su MongoDB la battuta generata da Gemini Vision.
  static Future<String?> _generaOSottoscriviRoastGemini({
    required String fotoIdHex,
    required String cleanBase64,
    required String mimeType,
    required String autoreNick,
    required String eventoTitolo,
  }) {
    final existing = _inFlightAiFutures[fotoIdHex];
    if (existing != null) return existing;

    final fut = () async {
      try {
        final apiKey = DbService.geminiApiKey;
        if (apiKey.isEmpty) return null;

        final caption = await _callGeminiVisionRoast(
          apiKey: apiKey,
          cleanBase64: cleanBase64,
          mimeType: mimeType,
          autoreNick: autoreNick,
          eventoTitolo: eventoTitolo,
        );

        if (caption != null && caption.trim().isNotEmpty) {
          final trimmed = caption.trim();
          final objId = ObjectId.fromHexString(fotoIdHex);
          await DbService.instance.ensureConnected();
          await DbService.instance.fotoEventoCollection.update(
            where.id(objId),
            modify
                .set('commentoIronico', trimmed)
                .set('aiStatus', 'generated'),
          );
          return trimmed;
        }
      } catch (e) {
        print('⚠️ [Album AI Roast] Errore generazione per foto $fotoIdHex: $e');
      } finally {
        _inFlightAiFutures.remove(fotoIdHex);
      }
      return null;
    }();

    _inFlightAiFutures[fotoIdHex] = fut;
    return fut;
  }

  /// Scopre dinamicamente da GET /v1beta/models un modello Gemini Flash attivo con generateContent,
  /// così l'album si auto-aggiorna anche quando Google rinomina o aggiorna le generazioni dei modelli.
  static Future<List<String>> _discoverAvailableFlashModels(String apiKey) async {
    try {
      final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models');
      final res = await http
          .get(
            uri,
            headers: {'x-goog-api-key': apiKey},
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return const <String>[];
      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final rawModels = decoded['models'] as List<dynamic>? ?? const <dynamic>[];
      final List<String> flashModels = <String>[];
      for (final m in rawModels) {
        if (m is! Map) continue;
        final name = (m['name'] ?? '').toString().replaceFirst('models/', '').trim();
        final methods = (m['supportedGenerationMethods'] as List<dynamic>? ?? const <dynamic>[])
            .map((e) => e.toString())
            .toList();
        if (name.isEmpty || !methods.contains('generateContent')) continue;
        final lower = name.toLowerCase();
        if (lower.contains('gemini') &&
            lower.contains('flash') &&
            !lower.contains('tts') &&
            !lower.contains('image') &&
            !lower.contains('audio')) {
          flashModels.add(name);
        }
      }
      // Preferisci i modelli più recenti (ordine alfabetico decrescente per versione, es. 3.8 / 3.5 > 2.5)
      flashModels.sort((a, b) => b.compareTo(a));
      return flashModels;
    } catch (_) {
      return const <String>[];
    }
  }

  static Future<String?> _callGeminiVisionRoast({
    required String apiKey,
    required String cleanBase64,
    required String mimeType,
    required String autoreNick,
    required String eventoTitolo,
  }) async {
    final prompt = '''
Sei la voce comica, cinica e spietatamente ironica dell'album fotografico di un evento tra amici sull'app FantaEventi (evento: "$eventoTitolo", foto scattata da @$autoreNick).
Guarda con estrema attenzione COSA C'È DAVVERO NELLA FOTO e scrivi UNA SOLA battuta di roast in italiano (massimo 160 caratteri) super pungente, brillante e cucita ESCLUSIVAMENTE su ciò che vedi nell'immagine:

1) NOMINA SEMPRE CIÒ CHE VEDI DAVVERO:
   - Se nella foto c'è un OGGETTO (es. un computer/monitor, una matita, una tastiera, una sedia, un muro, una scarpa, una bottiglia, un piatto, un telefono, un animale, ecc.), DEVI nominare esplicitamente quell'oggetto specifico e prendere in giro @$autoreNick per averlo fotografato durante l'evento (es. se c'è un computer: sfottilo perché lavora o fa il nerd pure alla festa; se c'è una matita: sfottilo perché fotografa articoli di cancelleria manco fosse arte contemporanea).
   - Se nella foto c'è UNA FACCIA, UN SELFIE o UNA PERSONA in posa: vai giù pesante con ironia tagliente proprio sulla faccia, l'espressione, lo sguardo, i capelli, l'inquadratura o la posa buffa che vedi (stile: "Madre natura ci è andata giù pesante con te, eh?", ma sempre originale e basata sui dettagli reali del volto o della posa nella foto!).
   - Se c'è UN GRUPPO DI PERSONE: prendi di mira le espressioni, le pose o il livello di disagio visibile nella scena.

2) DIVIETO ASSOLUTO DI FRASI GENERICHE O FUORI CONTESTO:
   - NON parlare MAI di facce, sguardi, pose o sobrietà se nella foto NON si vede una persona!
   - NON parlare MAI di cibo o appetito se nella foto NON c'è del cibo!
   - Ogni battuta deve essere unica e impossibile da riutilizzare su un'altra foto diversa.

3) FORMATO:
   - Rispondi SOLO con la battuta finale pronta da mostrare sotto la foto, senza virgolette iniziali/finali e senza prefissi.
   - Sfottò pungente da migliori amici italiani, evitando insulti razzisti, omofobi, blasfemi o d'odio.
''';

    final List<String> candidateModels = <String>[
      if (_cachedWorkingModel != null) _cachedWorkingModel!,
      'gemini-3.5-flash-lite',
      'gemini-3.8-flash',
      'gemini-3.6-flash',
    ];

    final Set<String> triedModels = <String>{};

    Future<String?> tryModel(String model) async {
      if (triedModels.contains(model)) return null;
      triedModels.add(model);

      try {
        final Uri uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
        );

        final payload = <String, dynamic>{
          'contents': [
            {
              'parts': [
                {
                  'inlineData': {
                    'mimeType': mimeType,
                    'data': cleanBase64,
                  },
                },
                {'text': prompt},
              ],
            },
          ],
          'safetySettings': [
            {'category': 'HARM_CATEGORY_HARASSMENT', 'threshold': 'BLOCK_ONLY_HIGH'},
            {'category': 'HARM_CATEGORY_HATE_SPEECH', 'threshold': 'BLOCK_MEDIUM_AND_ABOVE'},
            {'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT', 'threshold': 'BLOCK_MEDIUM_AND_ABOVE'},
            {'category': 'HARM_CATEGORY_DANGEROUS_CONTENT', 'threshold': 'BLOCK_ONLY_HIGH'},
          ],
          'generationConfig': {
            'temperature': 1.0,
            'maxOutputTokens': 1024,
          },
        };

        final res = await http
            .post(
              uri,
              headers: {
                'content-type': 'application/json',
                'x-goog-api-key': apiKey,
              },
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content = candidates.first['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              String text = parts
                  .where((p) => p is Map && p['thought'] != true)
                  .map((p) => ((p as Map)['text'] ?? '').toString())
                  .join(' ')
                  .replaceAll('\n', ' ')
                  .trim();
              if (text.startsWith('"') && text.endsWith('"') && text.length > 2) {
                text = text.substring(1, text.length - 1).trim();
              }
              if (text.isNotEmpty) {
                _cachedWorkingModel = model;
                print('✅ [Album AI Roast $model] Generato: "$text"');
                return text;
              }
            }
          }
          print('⚠️ [Album AI Roast $model] 200 OK ma nessun testo nei candidates: ${res.body}');
        } else {
          if (_cachedWorkingModel == model && res.statusCode == 404) {
            _cachedWorkingModel = null;
          }
          final preview = res.body.length > 260 ? '${res.body.substring(0, 260)}...' : res.body;
          print('⚠️ [Album AI Roast $model] HTTP ${res.statusCode}: $preview');
        }
      } catch (e) {
        print('⚠️ [Album AI Roast $model] Errore chiamata Vision: $e');
      }
      return null;
    }

    for (final m in candidateModels) {
      final out = await tryModel(m);
      if (out != null) return out;
    }

    // Auto-discovery di sicurezza se Google dovesse aggiornare i codici modello in futuro
    final discovered = await _discoverAvailableFlashModels(apiKey);
    for (final m in discovered.take(3)) {
      final out = await tryModel(m);
      if (out != null) return out;
    }

    return null;
  }
}
