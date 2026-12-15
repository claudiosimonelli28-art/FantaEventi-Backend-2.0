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

  /// Numero di foto con base64 già pre-incluse nella chiamata iniziale dell'album concluso
  /// (le successive vengono scaricate on-demand mentre si scorre il carosello per supportare foto illimitate senza lag)
  static const int initialPreloadedPhotosCount = 6;

  static final Set<String> _inFlightAiPhotoIds = <String>{};

  static const List<String> _fallbackRoasts = [
    'Madre natura qui ci è andata davvero giù pesante, eh? Altro che filtro bellezza, serviva un miracolo.',
    'Questa espressione spiega scientificamente perché non vinci mai una votazione in classifica.',
    'Posa plastica da copertina... peccato che il soggetto sembri appena uscito da una centrifuga.',
    'Neanche l\'intelligenza artificiale della NASA riesce a capire cosa stesse passando per quella testa.',
    'Se il disagio avesse una fototessera ufficiale, sarebbe esattamente questo scatto.',
    'Inquadratura coraggiosa: ci vuole una grande autostima per lasciare questa prova ai posteri.',
    'Uno sguardo così intenso non si vedeva dai tempi delle interrogazioni a sorpresa di matematica.',
    'Tra la messa a fuoco dubbia e la posa improbabile, qui siamo da Malus automatico senza passare dal F.E.A.R.',
    'Questa foto abbassa la media estetica della serata di almeno quindici punti FantaEventi.',
    'Quando pensi di aver fatto lo scatto figo della serata, ma il rullino a fine festa racconta un\'altra verità.',
    'Livello di fotogenia: citofono condominiale alle tre di notte.',
    'Con una faccia così convinta potresti quasi far credere al gruppo di essere sobrio.',
    'Il coraggio non ti manca: hai davvero premuto "Conferma" su questo capolavoro del brivido.',
    'Qui siamo oltre la posa artistica: siamo direttamente nel territorio delle prove compromettenti.',
    'Guardando questo scatto capisco perché il rullino resta segreto fino a fine serata: per non rovinare l\'appetito.',
    'Un mix letale tra "non sapevo ci fosse il flash" e "ho già perso tutte le speranze di podio".',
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
          _generaEAggiornaRoastGeminiInBackground(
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

      // 1. EVENTO ANCORA IN PROGRAMMA O IN CORSO -> SEGRETEZZA TOTALE (nessun dato immagine inviato!)
      if (!info.isConcluso) {
        final metaDocs = await DbService.instance.fotoEventoCollection
            .find(where.eq('eventoId', canonicalEvId).fields(['autore', 'timestampMs']))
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
      // Prima leggiamo i metadati leggeri ordinati cronologicamente, e includiamo subito fotoBase64 per le prime N slide
      final metaDocs = await DbService.instance.fotoEventoCollection
          .find(
            where.eq('eventoId', canonicalEvId).fields([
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
        final ta = (a['timestampMs'] as num?)?.toInt() ??
            DateTime.tryParse((a['dataCaricamento'] ?? '').toString())?.millisecondsSinceEpoch ??
            0;
        final tb = (b['timestampMs'] as num?)?.toInt() ??
            DateTime.tryParse((b['dataCaricamento'] ?? '').toString())?.millisecondsSinceEpoch ??
            0;
        return ta.compareTo(tb);
      });

      final List<ObjectId> preloadIds = <ObjectId>[];
      final bool hasGemini = DbService.geminiApiKey.isNotEmpty;
      int upgradedTriggerCount = 0;

      for (int i = 0; i < metaDocs.length; i++) {
        final rawId = metaDocs[i]['_id'];
        if (rawId is ObjectId) {
          if (i < initialPreloadedPhotosCount) {
            preloadIds.add(rawId);
          }
          // Se la chiave Gemini è stata configurata dopo l'upload, aggiorna in background fino a 3 foto non ancora analizzate
          final status = (metaDocs[i]['aiStatus'] ?? '').toString();
          if (hasGemini &&
              status != 'generated' &&
              upgradedTriggerCount < 3 &&
              !_inFlightAiPhotoIds.contains(rawId.oid)) {
            upgradedTriggerCount++;
            unawaited(_rigeneraRoastDaDbInBackground(rawId, info.eventoTitolo));
          }
        }
      }

      final Map<String, String> preloadedBase64ById = <String, String>{};
      if (preloadIds.isNotEmpty) {
        final fullFirstDocs = await DbService.instance.fotoEventoCollection
            .find(where.oneFrom('_id', preloadIds))
            .toList();
        for (final fd in fullFirstDocs) {
          if (fd['_id'] is ObjectId) {
            preloadedBase64ById[(fd['_id'] as ObjectId).oid] =
                (fd['fotoBase64'] ?? '').toString();
          }
        }
      }

      int mieCount = 0;
      final Set<String> autoriSet = <String>{};
      final List<Map<String, dynamic>> serializedPhotos = <Map<String, dynamic>>[];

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

        serializedPhotos.add({
          'id': idHex,
          'eventoId': canonicalEvId,
          'autore': aut,
          'dataCaricamento': (d['dataCaricamento'] ?? '').toString(),
          'timestampMs': (d['timestampMs'] as num?)?.toInt() ?? 0,
          'commentoIronico': (d['commentoIronico'] ?? '').toString(),
          'fotoBase64': preloadedBase64ById[idHex] ?? '',
          'ordine': i + 1,
        });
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

      return Response.ok(
        jsonEncode({
          'id': objId.oid,
          'fotoBase64': (fotoDoc['fotoBase64'] ?? '').toString(),
          'commentoIronico': (fotoDoc['commentoIronico'] ?? '').toString(),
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

  static Future<void> _rigeneraRoastDaDbInBackground(ObjectId objId, String eventoTitolo) async {
    final idHex = objId.oid;
    if (_inFlightAiPhotoIds.contains(idHex)) return;
    try {
      final doc = await DbService.instance.fotoEventoCollection.findOne(where.id(objId));
      if (doc == null) return;
      String rawB64 = (doc['fotoBase64'] ?? '').toString().trim();
      final String mime = (doc['mimeType'] ?? 'image/jpeg').toString().trim();
      final String autore = (doc['autore'] ?? 'Giocatore').toString().trim();
      final commaIdx = rawB64.indexOf(',');
      if (commaIdx > 0) {
        rawB64 = rawB64.substring(commaIdx + 1).trim();
      }
      if (rawB64.isEmpty) return;
      await _generaEAggiornaRoastGeminiInBackground(
        fotoIdHex: idHex,
        cleanBase64: rawB64,
        mimeType: mime,
        autoreNick: autore,
        eventoTitolo: eventoTitolo,
      );
    } catch (_) {}
  }

  static Future<void> _generaEAggiornaRoastGeminiInBackground({
    required String fotoIdHex,
    required String cleanBase64,
    required String mimeType,
    required String autoreNick,
    required String eventoTitolo,
  }) async {
    if (_inFlightAiPhotoIds.contains(fotoIdHex)) return;
    _inFlightAiPhotoIds.add(fotoIdHex);
    try {
      final apiKey = DbService.geminiApiKey;
      if (apiKey.isEmpty) return;

      final caption = await _callGeminiVisionRoast(
        apiKey: apiKey,
        cleanBase64: cleanBase64,
        mimeType: mimeType,
        autoreNick: autoreNick,
        eventoTitolo: eventoTitolo,
      );

      if (caption != null && caption.trim().isNotEmpty) {
        final objId = ObjectId.fromHexString(fotoIdHex);
        await DbService.instance.ensureConnected();
        await DbService.instance.fotoEventoCollection.update(
          where.id(objId),
          modify
              .set('commentoIronico', caption.trim())
              .set('aiStatus', 'generated'),
        );
      }
    } catch (e) {
      print('⚠️ [Album AI Roast] Fallback mantenuto per foto $fotoIdHex: $e');
    } finally {
      _inFlightAiPhotoIds.remove(fotoIdHex);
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
Sei la voce comica, cinica e tagliente dell'album fotografico segreto di una festa tra amici sull'app FantaEventi (evento: "$eventoTitolo", foto caricata da @$autoreNick).
Guarda attentamente l'immagine e scrivi UNA SOLA battuta di roast in italiano (massimo 155 caratteri) super ironica, pungente e divertente su quello che vedi davvero nella foto:
- Se c'è una faccia in primo piano, un selfie, una smorfia o una posa stupida/improbabile, prendi in giro senza pietà l'espressione, la faccia o la posa (stile: "Madre natura ci è andata giù pesante con te, eh?", ma inventane una originale e cucita sui dettagli reali che vedi: sguardo perso, occhi chiusi, posa da finto modello, inquadratura impietosa dal basso, capelli, smorfia, ecc.).
- Se c'è un gruppo di amici, massacra con ironia il livello di disagio collettivo o chi ha l'espressione più assurda.
- Se ci sono bicchieri, bottiglie o piatti di cibo, fai sarcasmo pungente sulla dieta/sobrietà o sull'aspetto discutibile del piatto.
- Se la foto è sfocata, mossa, storta o buia, prendi in giro le doti fotografiche imbarazzanti di @$autoreNick.
Regole tassative:
1) Rispondi SOLO con la battuta finale pronta da mostrare sotto la foto, senza virgolette iniziali/finali, senza prefissi e senza spiegazioni.
2) Tono pungente da sfottò tra migliori amici italiani al bar, ma senza insulti razzisti, omofobi, blasfemi o incitamento all'odio.
''';

    final models = ['gemini-2.5-flash', 'gemini-2.0-flash'];
    for (final model in models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
        );
        final payload = {
          'contents': [
            {
              'parts': [
                {'text': prompt},
                {
                  'inline_data': {
                    'mime_type': mimeType,
                    'data': cleanBase64,
                  },
                },
              ],
            },
          ],
          'safetySettings': [
            {'category': 'HARM_CATEGORY_HARASSMENT', 'threshold': 'BLOCK_ONLY_HIGH'},
            {'category': 'HARM_CATEGORY_HATE_SPEECH', 'threshold': 'BLOCK_MEDIUM_AND_ABOVE'},
            {'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT', 'threshold': 'BLOCK_MEDIUM_AND_ABOVE'},
            {'category': 'HARM_CATEGORY_DANGEROUS_CONTENT', 'threshold': 'BLOCK_MEDIUM_AND_ABOVE'},
          ],
          'generationConfig': {
            'temperature': 1.05,
            'maxOutputTokens': 120,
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
                  .map((p) => (p is Map ? (p['text'] ?? '') : '').toString())
                  .join(' ')
                  .replaceAll('\n', ' ')
                  .trim();
              if (text.startsWith('"') && text.endsWith('"') && text.length > 2) {
                text = text.substring(1, text.length - 1).trim();
              }
              if (text.isNotEmpty) {
                return text;
              }
            }
          }
        } else {
          print('⚠️ [Gemini $model] HTTP ${res.statusCode}: ${res.body}');
        }
      } catch (e) {
        print('⚠️ [Gemini $model] Errore chiamata Vision: $e');
      }
    }
    return null;
  }
}
