import 'dart:async';
import 'dart:convert';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import '../db/db_service.dart';
import '../models/bonus_malus.dart';
import '../models/richiesta_var.dart';
import '../models/utente.dart';
import '../services/fcm_service.dart';
import '../utils/auth_token_helper.dart';
import '../utils/italian_time.dart';
import '../utils/nickname_helper.dart';
import 'utente_controller.dart';

class VarController {
  // Helper per risposte JSON
  Response _jsonResponse(dynamic data, {int statusCode = 200}) {
    return Response(
      statusCode,
      body: jsonEncode(data),
      headers: {'content-type': 'application/json'},
    );
  }

  Response _errorResponse(String message, {int statusCode = 400}) {
    return Response(
      statusCode,
      body: jsonEncode({'error': message}),
      headers: {'content-type': 'application/json'},
    );
  }

  // POST /api/var/crea
  Future<Response> creaRichiestaVar(Request request) async {
    try {
      final body = await request.readAsString();
      if (body.isEmpty) return _errorResponse('Body richiesta mancante');
      final data = jsonDecode(body) as Map<String, dynamic>;

      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final uDocs = await UtenteController.getCachedUtentiDocs();

      final eventoId = data['eventoId']?.toString() ?? '';
      final eventoTitolo = data['eventoTitolo']?.toString() ?? '';
      final tipo = data['tipo']?.toString() ?? 'bonus';
      final bonusMalusId = data['bonusMalusId']?.toString() ?? '';
      final bonusMalusTitolo = data['bonusMalusTitolo']?.toString() ?? '';
      final punti = (data['punti'] as num?)?.toInt() ?? 0;
      final bodyRichiedente = data['richiedente']?.toString().trim() ?? '';
      final rawRichiedente = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : bodyRichiedente;
      final richiedente = rawRichiedente.isNotEmpty ? NicknameHelper.resolve(rawRichiedente, uDocs) : '';
      final rawBersaglio = data['bersaglio']?.toString().trim() ?? '';
      final bersaglio = rawBersaglio.isNotEmpty ? NicknameHelper.resolve(rawBersaglio, uDocs) : richiedente;
      final descrizione = data['descrizione']?.toString() ?? '';
      final fotoBase64 = data['fotoBase64'] as String?;
      final rawTestimoni = (data['testimoni'] as List<dynamic>?)
              ?.map((e) => NicknameHelper.resolve(e.toString(), uDocs))
              .where((s) => s.trim().isNotEmpty)
              .toList() ??
          <String>[];
      final rawGiudice = data['giudice']?.toString().trim() ?? '';
      final giudice = rawGiudice.isNotEmpty ? NicknameHelper.resolve(rawGiudice, uDocs) : '';
      final penalitaPunti = (data['penalitaPunti'] as num?)?.toInt() ?? -10;

      if (eventoId.isEmpty || richiedente.isEmpty || giudice.isEmpty) {
        return _errorResponse('Campi obbligatori mancanti: eventoId, richiedente o giudice');
      }

      // Se l'evento esiste, filtra i testimoni tenendo solo i partecipanti confermati (mai invitati in sospeso)
      List<String> testimoni = rawTestimoni;
      try {
        ObjectId? evObjId;
        try {
          evObjId = ObjectId.fromHexString(eventoId.trim());
        } catch (_) {}
        Map<String, dynamic>? evDoc;
        if (evObjId != null) {
          evDoc = await DbService.instance.eventiCollection.findOne(where.id(evObjId));
        }
        evDoc ??= await DbService.instance.eventiCollection.findOne(
          where.eq('_id', eventoId.trim()).or(where.eq('titolo', eventoId.trim())).or(where.eq('nome', eventoId.trim())),
        );
        if (evDoc != null && evDoc.isNotEmpty) {
          if (!isAdmin && !NicknameHelper.isConfirmedParticipant(evDoc, richiedente, uDocs)) {
            return _errorResponse('Solo i partecipanti confermati dell\'evento possono inviare richieste F.E.A.R.', statusCode: 403);
          }
          testimoni = rawTestimoni
              .where((t) => NicknameHelper.isConfirmedParticipant(evDoc!, t, uDocs))
              .toList();
        }
      } catch (_) {}

      final now = ItalianTime.now();
      final varDoc = {
        'eventoId': eventoId,
        'eventoTitolo': eventoTitolo,
        'tipo': tipo,
        'bonusMalusId': bonusMalusId,
        'bonusMalusTitolo': bonusMalusTitolo,
        'punti': punti,
        'richiedente': richiedente,
        'bersaglio': bersaglio,
        'descrizione': descrizione,
        if (fotoBase64 != null && fotoBase64.isNotEmpty) 'fotoBase64': fotoBase64,
        'testimoni': testimoni,
        'votiTestimoni': <String, bool>{},
        'giudice': giudice,
        'stato': 'in_attesa',
        'dataCreazione': now.toIso8601String(),
        'sanzioneApplicata': false,
        'penalitaPunti': penalitaPunti,
      };

      final result = await DbService.instance.richiesteVarCollection.insertOne(varDoc);
      final varId = (varDoc['_id'] as ObjectId?)?.oid ??
          (result.id is ObjectId ? (result.id as ObjectId).oid : result.id.toString());

      final ts = now.millisecondsSinceEpoch;

      // 1. Notifica al Giudice
      final ptSign = punti >= 0 ? '+$punti' : '$punti';
      final msgGiudice = tipo == 'bonus'
          ? '$richiedente ha richiesto la verifica F.E.A.R. per il bonus "$bonusMalusTitolo" ($ptSign PT).'
          : '$richiedente ha denunciato $bersaglio al F.E.A.R. per il malus "$bonusMalusTitolo" ($ptSign PT).';

      await DbService.instance.notificheCollection.insertOne({
        'notificaId': 'var_g_${ts}_${giudice.toLowerCase()}',
        'mittente': richiedente,
        'destinatario': giudice,
        'titolo': '📺 F.E.A.R.: Richiesta da Esaminare!',
        'messaggio': msgGiudice,
        'eventoId': eventoId,
        'varId': varId,
        'tipo': 'var_richiesta_giudice',
        'stato': 'in_attesa',
        'letto': false,
        'data': now.toIso8601String(),
      });

      // 2. Notifiche ai Testimoni
      for (var t in testimoni) {
        await DbService.instance.notificheCollection.insertOne({
          'notificaId': 'var_t_${ts}_${t.toLowerCase()}',
          'mittente': richiedente,
          'destinatario': t,
          'titolo': '👀 Chiamata a Testimoniare al F.E.A.R.',
          'messaggio': '$richiedente ti ha indicato come testimone per "$bonusMalusTitolo". Confermi l\'accaduto?',
          'eventoId': eventoId,
          'varId': varId,
          'tipo': 'var_testimone',
          'stato': 'in_attesa',
          'letto': false,
          'data': now.toIso8601String(),
        });
      }

      unawaited(
        FcmService.instance.inviaPushAUtenti(
          [giudice],
          titolo: '📺 F.E.A.R.: Richiesta da Esaminare!',
          messaggio: msgGiudice,
          data: {'tipo': 'var_richiesta_giudice', 'eventoId': eventoId, 'varId': varId},
        ),
      );
      if (testimoni.isNotEmpty) {
        unawaited(
          FcmService.instance.inviaPushAUtenti(
            testimoni,
            titolo: '👀 Chiamata a Testimoniare al F.E.A.R.',
            messaggio: '$richiedente ti ha indicato come testimone per "$bonusMalusTitolo". Confermi l\'accaduto?',
            data: {'tipo': 'var_testimone', 'eventoId': eventoId, 'varId': varId},
          ),
        );
      }

      print('📺 [VAR] Nuova richiesta creata con ID $varId da $richiedente (Giudice: $giudice)');
      return _jsonResponse({'success': true, 'id': varId, 'varId': varId});
    } catch (e) {
      print('❌ [VAR] Errore creazione richiesta: $e');
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }

  // GET /api/var/dettaglio?id=...
  Future<Response> getRichiestaVar(Request request) async {
    try {
      final id = request.url.queryParameters['id'] ?? '';
      if (id.isEmpty) return _errorResponse('Parametro id mancante');

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(id);
      } catch (_) {}

      final selector = objId != null ? where.id(objId) : where.eq('_id', id);
      final doc = await DbService.instance.richiesteVarCollection.findOne(selector);
      if (doc == null) {
        return _errorResponse('Richiesta F.E.A.R. non trovata', statusCode: 404);
      }

      final resMap = Map<String, dynamic>.from(doc);
      if (resMap['_id'] is ObjectId) {
        resMap['_id'] = (resMap['_id'] as ObjectId).oid;
      }
      resMap['id'] = resMap['_id']?.toString() ?? id;
      return _jsonResponse(resMap);
    } catch (e) {
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }

  // GET /api/var/evento?eventoId=...
  Future<Response> getRichiesteVarEvento(Request request) async {
    try {
      final eventoId = request.url.queryParameters['eventoId'] ?? '';
      if (eventoId.isEmpty) return _errorResponse('Parametro eventoId mancante');

      final docs = await DbService.instance.richiesteVarCollection.find(
        where.eq('eventoId', eventoId).excludeFields(['fotoBase64']),
      ).toList();

      final list = docs.map((d) {
        final map = Map<String, dynamic>.from(d);
        if (map['_id'] is ObjectId) {
          map['_id'] = (map['_id'] as ObjectId).oid;
        }
        map['id'] = map['_id']?.toString() ?? '';
        return map;
      }).toList();

      return _jsonResponse(list);
    } catch (e) {
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }

  // GET /api/var/giudice?giudice=...
  Future<Response> getRichiesteVarGiudice(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final queryGiudice = (request.url.queryParameters['giudice'] ?? '').trim();
      final giudice = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (queryGiudice.isNotEmpty ? queryGiudice : (verifiedCaller ?? ''));
      if (giudice.isEmpty) return _errorResponse('Parametro giudice mancante');

      final docs = await DbService.instance.richiesteVarCollection.find(
        where.eq('stato', 'in_attesa').excludeFields(['fotoBase64']),
      ).toList();

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final cleanGiudice = NicknameHelper.resolve(giudice, uDocs);

      final filtered = docs.where((d) {
        final dGiudice = (d['giudice'] ?? '').toString().trim();
        return NicknameHelper.isSame(dGiudice, cleanGiudice, uDocs);
      }).map((d) {
        final map = Map<String, dynamic>.from(d);
        if (map['_id'] is ObjectId) {
          map['_id'] = (map['_id'] as ObjectId).oid;
        }
        map['id'] = map['_id']?.toString() ?? '';
        return map;
      }).toList();

      return _jsonResponse(filtered);
    } catch (e) {
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }

  // POST /api/var/vota-testimone
  Future<Response> votaTestimonianza(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final varId = data['varId']?.toString() ?? '';
      final bodyTestimone = data['testimone']?.toString() ?? data['testimoneNick']?.toString() ?? '';
      final testimone = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : bodyTestimone;
      final conferma = data['conferma'] == true || data['conferma']?.toString() == 'true';

      if (varId.isEmpty || testimone.isEmpty) {
        return _errorResponse('Campi varId o testimone mancanti');
      }

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(varId);
      } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('_id', varId);

      final doc = await DbService.instance.richiesteVarCollection.findOne(selector);
      if (doc == null) return _errorResponse('Richiesta F.E.A.R. non trovata', statusCode: 404);
      if (doc['stato'] != 'in_attesa') {
        return _errorResponse('Questa richiesta F.E.A.R. è già stata decisa');
      }

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final cleanNick = NicknameHelper.resolve(testimone, uDocs);
      final rawTestimoni = List.from(doc['testimoni'] ?? []);
      if (!isAdmin && !rawTestimoni.any((t) => NicknameHelper.isSame(t.toString(), cleanNick, uDocs))) {
        return _errorResponse('Non sei tra i testimoni indicati per questa richiesta F.E.A.R.', statusCode: 403);
      }

      await DbService.instance.richiesteVarCollection.update(
        selector,
        modify.set('votiTestimoni.${cleanNick.toLowerCase()}', conferma),
      );

      // Aggiorna notifica testimone a stato votato in modo sicuro tramite _id
      final notDocs = await DbService.instance.notificheCollection.find(
        where.eq('varId', varId),
      ).toList();
      for (var nDoc in notDocs) {
        if (nDoc['_id'] is ObjectId) {
          final dDest = (nDoc['destinatario'] ?? '').toString().trim();
          final dTipo = (nDoc['tipo'] ?? '').toString();
          if (dTipo == 'var_testimone' && NicknameHelper.isSame(dDest, cleanNick, uDocs)) {
            await DbService.instance.notificheCollection.update(
              where.id(nDoc['_id'] as ObjectId),
              modify.set('stato', conferma ? 'confermato' : 'negato').set('letto', true),
            );
          }
        }
      }

      print('👀 [VAR] Voto testimonianza registrato per $cleanNick su VAR $varId: $conferma');
      return _jsonResponse({'success': true});
    } catch (e) {
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }

  // POST /api/var/decidi
  Future<Response> decidiRichiesta(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final varId = data['varId']?.toString() ?? '';
      final giudice = data['giudice']?.toString() ?? data['giudiceNick']?.toString() ?? '';
      final approva = data['approva'] == true ||
          data['approva']?.toString() == 'true' ||
          data['decisione']?.toString().toLowerCase() == 'accolta' ||
          data['decisione']?.toString().toLowerCase() == 'approvata';
      final sanzionaFalsaTestimonianza = data['sanzionaFalsaTestimonianza'] == true ||
          data['sanzionaFalsaTestimonianza']?.toString() == 'true';

      if (varId.isEmpty || giudice.isEmpty) {
        return _errorResponse('Campi varId o giudice mancanti');
      }

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(varId);
      } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('_id', varId);

      final doc = await DbService.instance.richiesteVarCollection.findOne(selector);
      if (doc == null) return _errorResponse('Richiesta F.E.A.R. non trovata', statusCode: 404);
      if (doc['stato'] != 'in_attesa') {
        return _errorResponse('Questa richiesta F.E.A.R. è già stata decisa in precedenza');
      }

      final richiesta = RichiestaVar.fromMap(doc);
      final now = ItalianTime.now();
      final ts = now.millisecondsSinceEpoch;
      final uDocs = await UtenteController.getCachedUtentiDocs();
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      if (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty) {
        if (!NicknameHelper.isSame(richiesta.giudice, verifiedCaller, uDocs)) {
          return _errorResponse('Solo il Giudice designato può emettere la sentenza per questo F.E.A.R.', statusCode: 403);
        }
      }
      final ptStr = richiesta.punti >= 0 ? '+${richiesta.punti}' : '${richiesta.punti}';
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      // Reperimento partecipanti all'evento per broadcast (MATCH RIGOROSO PER ID PRIMA DEL TITOLO)
      final evDocs = await DbService.instance.eventiCollection.find().toList();
      final cleanEvId = richiesta.eventoId.trim().toLowerCase();
      final cleanEvHex = cleanEvId.replaceAll(RegExp(r'[^a-f0-9]'), '');
      Map<String, dynamic> targetEv = evDocs.firstWhere(
        (e) {
          final hex = e['_id'] is ObjectId ? (e['_id'] as ObjectId).oid.toLowerCase() : '';
          final str = (e['_id']?.toString() ?? e['id']?.toString() ?? '').toLowerCase();
          final cleanStr = str.replaceAll(RegExp(r'[^a-f0-9]'), '');
          return (hex.isNotEmpty && hex == cleanEvId) ||
                 (cleanStr.isNotEmpty && cleanStr == cleanEvHex) ||
                 str == cleanEvId;
        },
        orElse: () => <String, dynamic>{},
      );
      if (targetEv.isEmpty && richiesta.eventoTitolo.isNotEmpty) {
        targetEv = evDocs.firstWhere(
          (e) => ((e['nome'] ?? e['titolo'] ?? '').toString().toLowerCase() == richiesta.eventoTitolo.toLowerCase()),
          orElse: () => <String, dynamic>{},
        );
      }
      String eventoNome = richiesta.eventoTitolo.isNotEmpty ? richiesta.eventoTitolo : 'Evento';
      if (targetEv.isNotEmpty) {
        eventoNome = (targetEv['nome'] ?? targetEv['titolo'] ?? eventoNome).toString();
      }

      // Invia notifiche ESCLUSIVAMENTE ai partecipanti confermati dell'evento (MAI agli invitati in sospeso!)
      final List<String> eventParticipants = <String>[];
      if (targetEv.isNotEmpty) {
        eventParticipants.addAll(NicknameHelper.extractConfirmedParticipants(targetEv, uDocs));
      }
      final cleanRichiedente = NicknameHelper.resolve(richiesta.richiedente, uDocs);
      final cleanBersaglio = NicknameHelper.resolve(
        richiesta.bersaglio.trim().isNotEmpty ? richiesta.bersaglio : richiesta.richiedente,
        uDocs,
      );
      final cleanGiudice = NicknameHelper.resolve(giudice, uDocs);
      if (eventParticipants.isEmpty) {
        for (final fallbackUser in [cleanRichiedente, cleanBersaglio, cleanGiudice]) {
          if (fallbackUser.isNotEmpty &&
              !eventParticipants.any((p) => NicknameHelper.isSame(p, fallbackUser, uDocs))) {
            eventParticipants.add(fallbackUser);
          }
        }
      }
      bool isSanzionato = false;
      int penaltyApplied = 0;

      if (approva) {
        // 1. Assegna punti al bersaglio
        final logText = '📺 F.E.A.R.: Ricevuto ${richiesta.punti >= 0 ? "Bonus" : "Malus"} "${richiesta.bonusMalusTitolo}" ($ptStr PT) per l\'evento "$eventoNome" ($timeStr)';

        for (var uDoc in uDocs) {
          if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['nome'] ?? '', cleanBersaglio, uDocs)) {
            final curPts = (uDoc['puntiTotali'] as num?)?.toInt() ?? 0;
            final curXp = (uDoc['xp'] as num?)?.toInt() ?? 0;
            final curLiv = (uDoc['livello'] as num?)?.toInt() ?? 1;
            final curTot = (uDoc['xpTotali'] as num?)?.toInt() ?? XpProgression.calcolaXpTotaliDaLivello(curLiv, curXp);
            final prog = XpProgression.aggiungiXp(
              livelloAttuale: curLiv,
              xpLivelloAttuale: curXp,
              deltaXp: richiesta.punti > 0 ? richiesta.punti * 2 : 0,
              xpTotaliAttuali: curTot,
            );
            final curStorico = List<String>.from(uDoc['storicoVoti'] ?? []);
            curStorico.insert(0, logText);
            await DbService.instance.utentiCollection.update(
              where.id(uDoc['_id'] as ObjectId),
              modify
                .set('puntiTotali', curPts + richiesta.punti)
                .set('xp', prog.xp)
                .set('livello', prog.livello)
                .set('xpProssimoLivello', prog.xpProssimoLivello)
                .set('xpTotali', prog.xpTotali)
                .set('storicoVoti', curStorico),
            );
            break;
          }
        }

        // Aggiorna BonusMalus corrispondente marcando l'istanza come assegnata tramite F.E.A.R. (assegnatoIsFear = true)
        ObjectId? bmObjId;
        try {
          bmObjId = ObjectId.fromHexString(richiesta.bonusMalusId);
        } catch (_) {}
        Map<String, dynamic>? bmDoc;
        if (bmObjId != null) {
          bmDoc = await DbService.instance.bonusMalusCollection.findOne(where.id(bmObjId));
        }
        if (bmDoc == null && richiesta.bonusMalusId.trim().isNotEmpty) {
          bmDoc = await DbService.instance.bonusMalusCollection.findOne(where.eq('_id', richiesta.bonusMalusId.trim()));
        }
        if (bmDoc == null && richiesta.bonusMalusTitolo.trim().isNotEmpty) {
          bmDoc = await DbService.instance.bonusMalusCollection.findOne(
            where.eq('eventoId', richiesta.eventoId.trim()).and(
              where.eq('nome', richiesta.bonusMalusTitolo.trim()).or(where.eq('titolo', richiesta.bonusMalusTitolo.trim())),
            ),
          );
        }
        if (bmDoc != null) {
          final approvedVarsBefore = await DbService.instance.richiesteVarCollection
              .find(where.eq('stato', 'approvata').excludeFields(['fotoBase64']))
              .toList();
          final List<bool> curFlags = BonusMalus.computeAlignedFearFlags(
            bmDoc: bmDoc,
            approvedVarDocs: approvedVarsBefore,
            uDocs: uDocs,
          );
          final curAss = List<dynamic>.from(bmDoc['assegnatoA'] ?? []);
          final bool isMulti = bmDoc['riassegnabileMoltepliciVolte'] == true;
          final int existingIdx = curAss.indexWhere(
            (u) => NicknameHelper.isSame(u.toString(), cleanBersaglio, uDocs),
          );
          if (isMulti || existingIdx == -1) {
            curAss.add(cleanBersaglio);
            curFlags.add(true);
          } else if (existingIdx >= 0 && existingIdx < curFlags.length) {
            curFlags[existingIdx] = true;
          }
          await DbService.instance.bonusMalusCollection.update(
            where.id(bmDoc['_id'] as ObjectId),
            modify.set('assegnatoA', curAss).set('assegnatoIsFear', curFlags),
          );
        }

        // 2. Se era una denuncia Malus, assegna +25 XP al richiedente per merito civico
        if (richiesta.tipo == 'malus') {
          for (var uDoc in uDocs) {
            if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['nome'] ?? '', cleanRichiedente, uDocs)) {
              final curXp = (uDoc['xp'] as num?)?.toInt() ?? 0;
              final curLiv = (uDoc['livello'] as num?)?.toInt() ?? 1;
              final curTot = (uDoc['xpTotali'] as num?)?.toInt() ?? XpProgression.calcolaXpTotaliDaLivello(curLiv, curXp);
              final prog = XpProgression.aggiungiXp(
                livelloAttuale: curLiv,
                xpLivelloAttuale: curXp,
                deltaXp: 25,
                xpTotaliAttuali: curTot,
              );
              await DbService.instance.utentiCollection.update(
                where.id(uDoc['_id'] as ObjectId),
                modify
                  .set('xp', prog.xp)
                  .set('livello', prog.livello)
                  .set('xpProssimoLivello', prog.xpProssimoLivello)
                  .set('xpTotali', prog.xpTotali),
              );
              break;
            }
          }
        }

        // 3. Aggiorna stato RichiestaVar ed ELIMINA la foto dal DB
        await DbService.instance.richiesteVarCollection.update(
          selector,
          modify
              .set('stato', 'approvata')
              .set('dataDecisione', now.toIso8601String())
              .set('giudiceEffettivo', cleanGiudice)
              .unset('fotoBase64'),
        );

        // 4. Invia notifica al richiedente
        await DbService.instance.notificheCollection.insertOne({
          'notificaId': 'var_res_${ts}_${cleanRichiedente.toLowerCase()}',
          'mittente': cleanGiudice,
          'destinatario': cleanRichiedente,
          'titolo': '📺 F.E.A.R.: Richiesta Approvata! ✅',
          'messaggio': 'Il Giudice ha convalidato la tua segnalazione per "${richiesta.bonusMalusTitolo}". I punti sono stati assegnati.',
          'eventoId': cleanEvId,
          'varId': varId,
          'tipo': 'var_esito',
          'stato': 'approvata',
          'letto': false,
          'data': now.toIso8601String(),
        });

        // 5. Se il bersaglio è diverso dal richiedente, notifica al bersaglio
        if (!NicknameHelper.isSame(cleanBersaglio, cleanRichiedente, uDocs)) {
          await DbService.instance.notificheCollection.insertOne({
            'notificaId': 'var_target_${ts}_${cleanBersaglio.toLowerCase()}',
            'mittente': cleanGiudice,
            'destinatario': cleanBersaglio,
            'titolo': '📺 F.E.A.R.: Sentenza Convalidata! ⚖️',
            'messaggio': 'Il Giudice ha convalidato "${richiesta.bonusMalusTitolo}" ($ptStr PT) a tuo nome per l\'evento "$eventoNome".',
            'eventoId': cleanEvId,
            'varId': varId,
            'tipo': 'var_esito',
            'stato': 'approvata',
            'letto': false,
            'data': now.toIso8601String(),
          });
        }

        // 6. Inserimento notifiche di ASSEGNAZIONE BONUS per TUTTI i partecipanti (INCLUSO IL GIUDICE CLOUD)
        final bool isBonus = richiesta.punti >= 0;
        final String notificaTipo = isBonus ? 'assegnazione_bonus' : 'assegnazione_malus';
        final String notificaTitolo = isBonus ? '🏆 Bonus Assegnato!' : '💀 Malus Assegnato!';

        for (var p in eventParticipants) {
          await DbService.instance.notificheCollection.insertOne({
            'notificaId': 'bm_ass_${ts}_${p.toLowerCase()}',
            'mittente': cleanGiudice,
            'destinatario': p,
            'titolo': notificaTitolo,
            'messaggio': '$cleanBersaglio ha ricevuto "${richiesta.bonusMalusTitolo}" ($ptStr PT) per l\'evento "$eventoNome"!',
            'eventoId': cleanEvId,
            'tipo': notificaTipo,
            'stato': 'consegnato',
            'letto': false,
            'votoEspresso': 'pro',
            'data': now.toIso8601String(),
          });
        }
      } else {
        // Rigettata
        final bool doSanzione = sanzionaFalsaTestimonianza && richiesta.tipo == 'malus';
        isSanzionato = doSanzione;

        if (doSanzione) {
          final penalty = (richiesta.penalitaPunti != 0 ? richiesta.penalitaPunti.abs() : 10) * -1;
          penaltyApplied = penalty;
          final cleanEvId = richiesta.eventoId.trim();

          for (var uDoc in uDocs) {
            if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['nome'] ?? '', cleanRichiedente, uDocs)) {
              final curPts = (uDoc['puntiTotali'] as num?)?.toInt() ?? 0;
              final curStorico = List<String>.from(uDoc['storicoVoti'] ?? []);
              curStorico.insert(0, '🚨 Sanzione F.E.A.R.: Falsa Testimonianza ($penalty PT) per l\'evento "${richiesta.eventoTitolo}" ($timeStr)');

              await DbService.instance.utentiCollection.update(
                where.id(uDoc['_id'] as ObjectId),
                modify.set('puntiTotali', curPts + penalty).set('storicoVoti', curStorico),
              );
              break;
            }
          }

          // Inserisce o aggiorna Malus formale unico in BonusMalus per la classifica live
          final evTitle = richiesta.eventoTitolo.trim();
          var existingBmDoc = await DbService.instance.bonusMalusCollection.findOne(
            where.eq('eventoId', cleanEvId).and(
              where.eq('nome', '🚨 Falsa Testimonianza F.E.A.R.')
                  .or(where.eq('titolo', '🚨 Falsa Testimonianza F.E.A.R.'))
                  .or(where.eq('nome', '🚨 Falsa Testimonianza VAR'))
                  .or(where.eq('titolo', '🚨 Falsa Testimonianza VAR')),
            ),
          );
          if (existingBmDoc == null && evTitle.isNotEmpty) {
            existingBmDoc = await DbService.instance.bonusMalusCollection.findOne(
              where.eq('eventoId', evTitle).and(
                where.eq('nome', '🚨 Falsa Testimonianza F.E.A.R.')
                    .or(where.eq('titolo', '🚨 Falsa Testimonianza F.E.A.R.'))
                    .or(where.eq('nome', '🚨 Falsa Testimonianza VAR'))
                    .or(where.eq('titolo', '🚨 Falsa Testimonianza VAR')),
              ),
            );
          }

          if (existingBmDoc != null) {
            final curAss = List<dynamic>.from(existingBmDoc['assegnatoA'] ?? []);
            curAss.add(cleanRichiedente);
            final curFlags = List<bool>.filled(curAss.length, true);
            await DbService.instance.bonusMalusCollection.update(
              where.id(existingBmDoc['_id'] as ObjectId),
              modify
                  .set('nome', '🚨 Falsa Testimonianza F.E.A.R.')
                  .set('assegnatoA', curAss)
                  .set('assegnatoIsFear', curFlags)
                  .set('punti', penalty)
                  .set('riassegnabileMoltepliciVolte', true),
            );
          } else {
            await DbService.instance.bonusMalusCollection.insertOne({
              'eventoId': cleanEvId,
              'nome': '🚨 Falsa Testimonianza F.E.A.R.',
              'descrizione': 'Penalità inflitta dal Giudice F.E.A.R. per denuncia infondata o falsa testimonianza.',
              'punti': penalty,
              'assegnatoA': [cleanRichiedente],
              'assegnatoIsFear': [true],
              'riassegnabileMoltepliciVolte': true,
              'propostoDa': cleanGiudice,
              'approvato': true,
              'createdAt': now.toIso8601String(),
            });
          }
        }

        // Aggiorna stato RichiestaVar ed ELIMINA foto
        await DbService.instance.richiesteVarCollection.update(
          selector,
          modify
              .set('stato', 'rifiutata')
              .set('dataDecisione', now.toIso8601String())
              .set('sanzioneApplicata', doSanzione)
              .set('giudiceEffettivo', cleanGiudice)
              .unset('fotoBase64'),
        );

        // Notifica al richiedente
        final sanzioneNotice = doSanzione ? ' Ti sono stati decurtati ${richiesta.penalitaPunti} PT per segnalazione infondata.' : '';
        await DbService.instance.notificheCollection.insertOne({
          'notificaId': 'var_res_${ts}_${cleanRichiedente.toLowerCase()}',
          'mittente': cleanGiudice,
          'destinatario': cleanRichiedente,
          'titolo': doSanzione ? '🚨 F.E.A.R.: Denuncia Respinta e Sanzionata! ❌' : '📺 F.E.A.R.: Segnalazione Respinta ❌',
          'messaggio': 'Il Giudice ha esaminato e respinto la tua segnalazione per "${richiesta.bonusMalusTitolo}".$sanzioneNotice',
          'eventoId': richiesta.eventoId,
          'varId': varId,
          'tipo': 'var_esito',
          'stato': doSanzione ? 'sanzionato' : 'rifiutata',
          'letto': false,
          'data': now.toIso8601String(),
        });

        // Se il bersaglio è diverso dal richiedente, notifica al bersaglio che è stato scagionato
        if (!NicknameHelper.isSame(cleanBersaglio, cleanRichiedente, uDocs)) {
          await DbService.instance.notificheCollection.insertOne({
            'notificaId': 'var_target_${ts}_${cleanBersaglio.toLowerCase()}',
            'mittente': cleanGiudice,
            'destinatario': cleanBersaglio,
            'titolo': '📺 F.E.A.R.: Segnalazione Respinta',
            'messaggio': 'La segnalazione contro di te per "${richiesta.bonusMalusTitolo}" è stata esaminata e respinta dal Giudice.',
            'eventoId': richiesta.eventoId,
            'varId': varId,
            'tipo': 'var_esito',
            'stato': 'rifiutata',
            'letto': false,
            'data': now.toIso8601String(),
          });
        }
      }

      // Aggiorna notifica per il giudice e testimoni in modo sicuro tramite _id
      final notDocs = await DbService.instance.notificheCollection.find(
        where.eq('varId', varId),
      ).toList();
      for (var nDoc in notDocs) {
        if (nDoc['_id'] is ObjectId) {
          final dDest = (nDoc['destinatario'] ?? '').toString().trim();
          final dTipo = (nDoc['tipo'] ?? '').toString();
          if (dTipo == 'var_richiesta_giudice' && NicknameHelper.isSame(dDest, cleanGiudice, uDocs)) {
            await DbService.instance.notificheCollection.update(
              where.id(nDoc['_id'] as ObjectId),
              modify.set('stato', approva ? 'approvata' : 'rifiutata').set('letto', true),
            );
          } else if (dTipo == 'var_testimone' && nDoc['stato'] == 'in_attesa') {
            await DbService.instance.notificheCollection.update(
              where.id(nDoc['_id'] as ObjectId),
              modify.set('stato', 'concluso').set('letto', true),
            );
          }
        }
      }

      print('📺 [VAR] Decisione registrata per VAR $varId da $cleanGiudice: approvato=$approva');
      UtenteController.invalidateCache();

      // Dispatch push server-side (protetto da guardia anti-duplicato in FcmService)
      if (approva) {
        final bool isBonus = richiesta.punti >= 0;
        final String notificaTitolo = isBonus ? '🏆 Bonus Assegnato!' : '💀 Malus Assegnato!';
        if (cleanRichiedente.isNotEmpty) {
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              [cleanRichiedente],
              titolo: '📺 F.E.A.R.: Richiesta Approvata! ✅',
              messaggio: 'Il Giudice ha convalidato la tua segnalazione per "${richiesta.bonusMalusTitolo}". I punti sono stati assegnati.',
              data: {'tipo': 'var_esito', 'eventoId': richiesta.eventoId, 'varId': varId},
            ),
          );
        }
        if (cleanBersaglio.isNotEmpty) {
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              [cleanBersaglio],
              titolo: notificaTitolo,
              messaggio: 'Hai ricevuto "${richiesta.bonusMalusTitolo}" ($ptStr PT) per l\'evento "$eventoNome"!',
              data: {
                'tipo': isBonus ? 'assegnazione_bonus' : 'assegnazione_malus',
                'eventoId': richiesta.eventoId,
                'varId': varId,
              },
            ),
          );
        }
        final otherDests = eventParticipants.where((d) => !NicknameHelper.isSame(d, cleanBersaglio, uDocs)).toList();
        if (otherDests.isNotEmpty) {
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              otherDests,
              titolo: notificaTitolo,
              messaggio: '$cleanBersaglio ha ricevuto "${richiesta.bonusMalusTitolo}" ($ptStr PT) per l\'evento "$eventoNome"!',
              data: {
                'tipo': isBonus ? 'assegnazione_bonus' : 'assegnazione_malus',
                'eventoId': richiesta.eventoId,
                'varId': varId,
              },
            ),
          );
        }
      } else {
        if (cleanRichiedente.isNotEmpty) {
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              [cleanRichiedente],
              titolo: isSanzionato ? '🚨 F.E.A.R.: Denuncia Respinta e Sanzionata! ❌' : '📺 F.E.A.R.: Segnalazione Respinta ❌',
              messaggio: isSanzionato
                  ? 'La tua denuncia per "${richiesta.bonusMalusTitolo}" è stata respinta come infondata. Sanzione applicata!'
                  : 'La verifica per "${richiesta.bonusMalusTitolo}" non è stata convalidata dal Giudice.',
              data: {'tipo': 'var_esito', 'eventoId': richiesta.eventoId, 'varId': varId},
            ),
          );
        }
        if (cleanBersaglio.isNotEmpty && !NicknameHelper.isSame(cleanBersaglio, cleanRichiedente, uDocs)) {
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              [cleanBersaglio],
              titolo: '📺 F.E.A.R.: Segnalazione Respinta',
              messaggio: 'La segnalazione contro di te per "${richiesta.bonusMalusTitolo}" è stata esaminata e respinta dal Giudice.',
              data: {'tipo': 'var_esito', 'eventoId': richiesta.eventoId, 'varId': varId},
            ),
          );
        }
      }

      return _jsonResponse({
        'success': true,
        'varId': varId,
        'approvato': approva,
        'richiedente': cleanRichiedente,
        'bersaglio': cleanBersaglio,
        'giudice': cleanGiudice,
        'eventoId': richiesta.eventoId,
        'eventoTitolo': richiesta.eventoTitolo,
        'bonusMalusId': richiesta.bonusMalusId,
        'bonusMalusTitolo': richiesta.bonusMalusTitolo,
        'punti': richiesta.punti,
        'tipo': richiesta.tipo,
        'destinatari': eventParticipants.toList(),
        'sanzionato': isSanzionato,
        'penalita': penaltyApplied,
      });
    } catch (e) {
      print('❌ [VAR] Errore decisione: $e');
      return _errorResponse(e.toString(), statusCode: 500);
    }
  }
}
