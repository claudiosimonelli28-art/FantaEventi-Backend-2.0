import 'dart:async';
import 'dart:convert';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import '../db/db_service.dart';
import '../models/bonus_malus.dart';
import '../models/votazione.dart';
import '../models/utente.dart';
import '../services/fcm_service.dart';
import '../utils/auth_token_helper.dart';
import '../utils/italian_time.dart';
import '../utils/nickname_helper.dart';
import 'utente_controller.dart';

class VotazioneController {
  static int _calcolaNumPartecipantiConfermati(
    Map<String, dynamic> evMatch,
    List<Map<String, dynamic>> uDocs,
  ) {
    final Set<String> uniqueLower = {};
    final rawCreator = (evMatch['creatore'] ?? evMatch['propostoDa'] ?? '').toString().trim();
    if (rawCreator.isNotEmpty) {
      uniqueLower.add(NicknameHelper.resolve(rawCreator, uDocs).trim().toLowerCase());
    }
    final List<dynamic> partList = List.from(evMatch['partecipanti'] ?? []);
    for (final p in partList) {
      final s = p.toString().trim();
      if (s.isNotEmpty) {
        uniqueLower.add(NicknameHelper.resolve(s, uDocs).trim().toLowerCase());
      }
    }
    // Se nessun invitato ha ancora accettato (solo 1 partecipante), usiamo 3 così il quorum resta 2
    // e una singola proposta non si auto-approva né va in spareggio con 1 solo voto.
    return uniqueLower.length >= 2 ? uniqueLower.length : 3;
  }
  // GET /api/votazioni
  Future<Response> getVotazioni(Request request) async {
    try {
      final bmDocs = await DbService.instance.bonusMalusCollection.find().toList();
      final votiDocs = await DbService.instance.votazioniCollection.find().toList();
      final evDocs = await DbService.instance.eventiCollection.find().toList();
      final approvedVarDocs = await DbService.instance.richiesteVarCollection
          .find(where.eq('stato', 'approvata').excludeFields(['fotoBase64']))
          .toList();
      final uDocs = await UtenteController.getCachedUtentiDocs();

      final List<Map<String, dynamic>> resultList = [];

      for (var bm in bmDocs) {
        final bmId = bm['_id'] is ObjectId ? (bm['_id'] as ObjectId).oid : (bm['_id']?.toString() ?? bm['id']?.toString() ?? '');
        final evId = bm['eventoId']?.toString() ?? '';
        final nomeBM = bm['nome']?.toString() ?? bm['titolo']?.toString() ?? 'Bonus';
        final descBM = bm['descrizione']?.toString() ?? '';
        final puntiBM = (bm['punti'] as num?)?.toInt() ?? 0;
        final rawPropDa = (bm['propostoDa'] ?? '').toString().trim();
        final effectivePropDa = NicknameHelper.resolve(rawPropDa, uDocs);

        final Map<String, String> votiUtenti = {
          if (effectivePropDa.isNotEmpty) effectivePropDa: 'pro',
          if (effectivePropDa.isNotEmpty) effectivePropDa.toLowerCase(): 'pro',
        };

        final cleanEvId = evId.trim().toLowerCase();
        for (var vDoc in votiDocs) {
          final vEvId = (vDoc['eventoId'] ?? '').toString().trim().toLowerCase();
          // Rigoroso match dell'evento: un voto espresso per un altro evento non può mai contare qui!
          if (vEvId.isNotEmpty && cleanEvId.isNotEmpty && vEvId != cleanEvId) {
            continue;
          }

          final vId = (vDoc['votazioneId'] ?? vDoc['bonusId'] ?? '').toString().trim().toLowerCase();
          final bTit = (vDoc['bonusTitolo'] ?? '').toString().trim().toLowerCase();
          final rawU = (vDoc['utente'] ?? '').toString().trim();
          final val = (vDoc['voto']?.toString() ?? '').toLowerCase();

          final isMatch = (vId == bmId.toLowerCase()) ||
                          (vId.isNotEmpty && vId == bm['_id']?.toString().toLowerCase()) ||
                          (bTit.isNotEmpty && bTit == nomeBM.toLowerCase() && vEvId.isNotEmpty && vEvId == cleanEvId);

          if (isMatch && rawU.isNotEmpty) {
            final voteStr = (val == 'pro' || val == 'accetta' || val == 'favorevole') ? 'pro' : 'contro';
            final u = NicknameHelper.resolve(rawU, uDocs);
            votiUtenti[u] = voteStr;
            votiUtenti[u.toLowerCase()] = voteStr;
          }
        }

        final evMatch = evDocs.firstWhere(
          (e) => (e['_id']?.toString() == evId ||
                  (e['_id'] is ObjectId && (e['_id'] as ObjectId).oid == evId) ||
                  (e['titolo'] ?? '').toString().toLowerCase() == evId.toLowerCase()),
          orElse: () => <String, dynamic>{},
        );

        final int numPartecipanti = _calcolaNumPartecipantiConfermati(evMatch, uDocs);
        final int quorumCalcolato = (numPartecipanti / 2).floor() + 1;

        final Set<String> countedUsers = {};
        int fav = 0;
        int cont = 0;
        votiUtenti.forEach((user, vote) {
          String normUser = NicknameHelper.resolve(user, uDocs).trim().toLowerCase();
          if (!countedUsers.contains(normUser)) {
            countedUsers.add(normUser);
            if (vote == 'pro') fav++;
            if (vote == 'contro') cont++;
          }
        });

        final bool isPropostaUtente = effectivePropDa.isNotEmpty;
        final bool giaApprovatoDaDb = !isPropostaUtente && (bm['approvato'] == true || bm['stato'] == 'approvato');
        final bool giaRespintoDaDb = !isPropostaUtente && (bm['stato'] == 'respinto');

        final totalVotiEspressi = fav + cont;
        bool isApprovato = giaApprovatoDaDb || (fav >= quorumCalcolato);
        bool isRespinto = !giaApprovatoDaDb && (giaRespintoDaDb || (cont >= quorumCalcolato));

        bool paritaDecisaDaOrganizzatore = false;
        final rawNomeOrg = (evMatch['creatore'] ?? evMatch['propostoDa'] ?? '').toString();
        final nomeOrganizzatore = NicknameHelper.resolve(rawNomeOrg, uDocs);

        if (!isApprovato && !isRespinto && (numPartecipanti % 2 == 0) && (totalVotiEspressi >= numPartecipanti) && (fav == cont)) {
          final creatoreVoteKey = votiUtenti.keys.firstWhere(
            (k) => NicknameHelper.isSame(k, nomeOrganizzatore, uDocs),
            orElse: () => '',
          );
          if (creatoreVoteKey.isNotEmpty) {
            final creatoreVote = votiUtenti[creatoreVoteKey];
            if (creatoreVote == 'pro') {
              isApprovato = true;
              paritaDecisaDaOrganizzatore = true;
            } else if (creatoreVote == 'contro') {
              isRespinto = true;
              paritaDecisaDaOrganizzatore = true;
            }
          }
        }

        if (isApprovato && bm['_id'] is ObjectId && (bm['stato'] != 'approvato' || bm['approvato'] != true)) {
          try {
            await DbService.instance.bonusMalusCollection.update(
              where.id(bm['_id'] as ObjectId),
              modify.set('stato', 'approvato').set('approvato', true),
            );
          } catch (_) {}
        } else if (isRespinto && bm['_id'] is ObjectId && bm['stato'] != 'respinto') {
          try {
            await DbService.instance.bonusMalusCollection.update(
              where.id(bm['_id'] as ObjectId),
              modify.set('stato', 'respinto').set('approvato', false),
            );
          } catch (_) {}
        }
        final statoVot = isApprovato ? 'approvato' : (isRespinto ? 'respinto' : 'in_corso');
        final alignedFearFlags = BonusMalus.computeAlignedFearFlags(
          bmDoc: bm,
          approvedVarDocs: approvedVarDocs,
          uDocs: uDocs,
        );
        final bmObj = BonusMalus(
          id: bmId,
          eventoId: evId,
          titolo: nomeBM,
          descrizione: descBM,
          punti: puntiBM,
          categoria: bm['categoria']?.toString() ?? 'Goliardia',
          propostoDa: effectivePropDa,
          approvato: isApprovato,
          stato: statoVot,
          assegnatoA: (bm['assegnatoA'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
          assegnatoIsFear: alignedFearFlags,
          riassegnabileMoltepliciVolte: bm['riassegnabileMoltepliciVolte'] == true,
        );

        final votazione = Votazione(
          id: bmId,
          titolo: nomeBM,
          descrizione: descBM.isNotEmpty ? descBM : 'Proposta da $effectivePropDa',
          bonusMalus: bmObj,
          votiFavorevoli: fav,
          votiContrari: cont,
          quorum: quorumCalcolato,
          stato: statoVot,
          scadenza: DateTime.now().add(const Duration(days: 7)),
          votiUtenti: votiUtenti,
          paritaDecisaDaOrganizzatore: paritaDecisaDaOrganizzatore,
          nomeOrganizzatore: nomeOrganizzatore,
        );

        resultList.add(votazione.toJson());
      }

      return Response.ok(
        jsonEncode(resultList),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/votazioni/vota
  Future<Response> vota(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;

      final idOrEventoId = data['id']?.toString() ?? data['votazioneId']?.toString() ?? data['bonusId']?.toString() ?? '';
      final aFavore = data['aFavore'] == true ||
          data['voto'] == 'pro' ||
          data['voto'] == 'accetta' ||
          data['voto'] == 'favorevole' ||
          data['voto'] == 'si';
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final bodyUser = data['utente']?.toString() ?? data['username']?.toString() ?? 'Cloud';
      final rawUser = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : bodyUser;

      final uDocs = await UtenteController.getCachedUtentiDocs();
      final userNick = NicknameHelper.resolve(rawUser, uDocs);

      // Risolvi il BonusMalus e il relativo ID reale
      Map<String, dynamic>? bmDoc;
      ObjectId? bmObjId;
      try { bmObjId = ObjectId.fromHexString(idOrEventoId); } catch (_) {}
      if (bmObjId != null) {
        bmDoc = await DbService.instance.bonusMalusCollection.findOne(where.id(bmObjId));
      }
      bmDoc ??= await DbService.instance.bonusMalusCollection.findOne(where.eq('nome', idOrEventoId));
      if (bmDoc == null && bmObjId != null) {
        final vDoc = await DbService.instance.votazioniCollection.findOne(where.id(bmObjId));
        if (vDoc != null) {
          final realBmId = (vDoc['bonusId'] ?? vDoc['votazioneId'] ?? '').toString();
          ObjectId? realBmObjId;
          try { realBmObjId = ObjectId.fromHexString(realBmId); } catch (_) {}
          if (realBmObjId != null) {
            bmDoc = await DbService.instance.bonusMalusCollection.findOne(where.id(realBmObjId));
          }
        }
      }

      final realBmHex = bmDoc != null
          ? (bmDoc['_id'] is ObjectId ? (bmDoc['_id'] as ObjectId).oid : bmDoc['_id'].toString())
          : idOrEventoId;

      // 0. Verifica che il votante sia effettivamente un partecipante confermato dell'evento (non un invitato in sospeso)
      Map<String, dynamic>? preloadedEvDoc;
      if (bmDoc != null) {
        final preEvId = (bmDoc['eventoId'] ?? '').toString().trim();
        if (preEvId.isNotEmpty) {
          ObjectId? preEvObjId;
          try {
            preEvObjId = ObjectId.fromHexString(preEvId);
          } catch (_) {}
          if (preEvObjId != null) {
            preloadedEvDoc = await DbService.instance.eventiCollection.findOne(where.id(preEvObjId));
          }
          preloadedEvDoc ??= await DbService.instance.eventiCollection.findOne(
            where.eq('_id', preEvId).or(where.eq('titolo', preEvId)).or(where.eq('nome', preEvId)),
          );
          if (preloadedEvDoc != null &&
              preloadedEvDoc['isTutorial'] != true &&
              !isAdmin &&
              !NicknameHelper.isConfirmedParticipant(preloadedEvDoc, userNick, uDocs)) {
            return Response.forbidden(
              jsonEncode({'error': 'Solo i partecipanti confermati dell\'evento possono votare le proposte!'}),
              headers: {'content-type': 'application/json'},
            );
          }
        }
      }

      // 1. Verifica se l'utente ha già votato
      final existingVote = await DbService.instance.votazioniCollection.findOne(
        where.eq('utente', userNick).and(
          where.eq('votazioneId', realBmHex)
               .or(where.eq('bonusId', realBmHex))
               .or(where.eq('votazioneId', idOrEventoId))
               .or(where.eq('bonusId', idOrEventoId)),
        ),
      );
      final bool giaVotato = existingVote != null;
      final nowIso = ItalianTime.now().toIso8601String();

      // 2. Inserisci o aggiorna il voto
      if (existingVote != null) {
        await DbService.instance.votazioniCollection.update(
          where.id(existingVote['_id'] as ObjectId),
          modify.set('voto', aFavore ? 'pro' : 'contro').set('data', nowIso),
        );
      } else {
        await DbService.instance.votazioniCollection.insertOne({
          'votazioneId': realBmHex,
          'bonusId': realBmHex,
          if (bmDoc != null && (bmDoc['eventoId'] ?? '').toString().isNotEmpty)
            'eventoId': bmDoc['eventoId'].toString(),
          if (bmDoc != null && (bmDoc['nome'] ?? bmDoc['titolo'] ?? '').toString().isNotEmpty)
            'bonusTitolo': (bmDoc['nome'] ?? bmDoc['titolo']).toString(),
          'utente': userNick,
          'voto': aFavore ? 'pro' : 'contro',
          'data': nowIso,
        });
      }

      // 2b. Valuta Quorum ((N / 2).floor() + 1) e Spareggio Organizzatore su numero pari di partecipanti
      try {
        if (bmDoc != null) {
          final bool wasAlreadyApproved = bmDoc['approvato'] == true || bmDoc['stato'] == 'approvato';
          final bool wasAlreadyRejected = bmDoc['stato'] == 'respinto';
          final evId = (bmDoc['eventoId'] ?? '').toString().trim();
          final nomeBM = (bmDoc['nome'] ?? bmDoc['titolo'] ?? 'Regola').toString();
          final rawPropDa = (bmDoc['propostoDa'] ?? '').toString().trim();
          final effectivePropDa = NicknameHelper.resolve(rawPropDa, uDocs);

          final Map<String, String> votiUtenti = {
            if (effectivePropDa.isNotEmpty) effectivePropDa: 'pro',
            if (effectivePropDa.isNotEmpty) effectivePropDa.toLowerCase(): 'pro',
          };

          final allVotes = await DbService.instance.votazioniCollection.find(
            where.eq('votazioneId', realBmHex)
                 .or(where.eq('bonusId', realBmHex))
                 .or(where.eq('votazioneId', idOrEventoId))
                 .or(where.eq('bonusId', idOrEventoId)),
          ).toList();

          final cleanEvId = evId.toLowerCase();
          for (final vDoc in allVotes) {
            final vEvId = (vDoc['eventoId'] ?? '').toString().trim().toLowerCase();
            if (vEvId.isNotEmpty && cleanEvId.isNotEmpty && vEvId != cleanEvId) {
              continue;
            }
            final rawU = (vDoc['utente'] ?? '').toString().trim();
            if (rawU.isEmpty) continue;
            final val = (vDoc['voto']?.toString() ?? '').toLowerCase();
            final voteStr = (val == 'pro' || val == 'accetta' || val == 'favorevole' || val == 'si' || vDoc['aFavore'] == true)
                ? 'pro'
                : 'contro';
            final u = NicknameHelper.resolve(rawU, uDocs);
            votiUtenti[u] = voteStr;
            votiUtenti[u.toLowerCase()] = voteStr;
          }

          Map<String, dynamic>? evDoc = preloadedEvDoc;
          if (evDoc == null) {
            ObjectId? evObjId;
            try { evObjId = ObjectId.fromHexString(evId); } catch (_) {}
            if (evObjId != null) {
              evDoc = await DbService.instance.eventiCollection.findOne(where.id(evObjId));
            }
            evDoc ??= await DbService.instance.eventiCollection.findOne(
              where.eq('_id', evId).or(where.eq('titolo', evId)).or(where.eq('nome', evId)),
            );
          }

          final int numPartecipanti = _calcolaNumPartecipantiConfermati(evDoc ?? <String, dynamic>{}, uDocs);
          final int quorumCalcolato = (numPartecipanti / 2).floor() + 1;

          final Set<String> countedUsers = {};
          int fav = 0;
          int cont = 0;
          votiUtenti.forEach((user, vote) {
            final normUser = NicknameHelper.resolve(user, uDocs).trim().toLowerCase();
            if (!countedUsers.contains(normUser)) {
              countedUsers.add(normUser);
              if (vote == 'pro') fav++;
              if (vote == 'contro') cont++;
            }
          });

          final int totalVotiEspressi = fav + cont;
          bool isApprovato = fav >= quorumCalcolato;
          bool isRespinto = !isApprovato && (cont >= quorumCalcolato);
          bool decisaDaSpareggio = false;

          if (!isApprovato && !isRespinto && (numPartecipanti % 2 == 0) && (totalVotiEspressi >= numPartecipanti) && (fav == cont)) {
            final rawNomeOrg = (evDoc?['creatore'] ?? evDoc?['propostoDa'] ?? '').toString();
            final nomeOrganizzatore = NicknameHelper.resolve(rawNomeOrg, uDocs);
            final creatoreVoteKey = votiUtenti.keys.firstWhere(
              (k) => NicknameHelper.isSame(k, nomeOrganizzatore, uDocs),
              orElse: () => '',
            );
            if (creatoreVoteKey.isNotEmpty) {
              final creatoreVote = votiUtenti[creatoreVoteKey];
              if (creatoreVote == 'pro') {
                isApprovato = true;
                decisaDaSpareggio = true;
              } else if (creatoreVote == 'contro') {
                isRespinto = true;
                decisaDaSpareggio = true;
              }
            }
          }

          if (isApprovato) {
            await DbService.instance.bonusMalusCollection.update(
              where.id(bmDoc['_id'] as ObjectId),
              modify.set('stato', 'approvato').set('approvato', true),
            );
            if (!wasAlreadyApproved && evDoc != null) {
              final pushTargets = NicknameHelper.extractConfirmedParticipants(evDoc, uDocs);
              if (pushTargets.isNotEmpty) {
                unawaited(
                  FcmService.instance.inviaPushAUtenti(
                    pushTargets,
                    titolo: '🎉 Nuova Regola Approvata: $nomeBM',
                    messaggio: 'La regola "$nomeBM" ha raggiunto il quorum ed è ora attiva nel catalogo!',
                    data: {
                      'tipo': 'bonus_approvato',
                      'eventoId': evId,
                      'bonusId': realBmHex,
                    },
                  ),
                );
              }
            }
          } else if (isRespinto) {
            await DbService.instance.bonusMalusCollection.update(
              where.id(bmDoc['_id'] as ObjectId),
              modify.set('stato', 'respinto').set('approvato', false),
            );
            if (!wasAlreadyRejected && effectivePropDa.isNotEmpty) {
              final evTitolo = (evDoc?['titolo'] ?? evDoc?['nome'] ?? 'Evento').toString().trim();
              final rejectTitle = '❌ Regola Rifiutata: $nomeBM';
              final rejectMsg = decisaDaSpareggio
                  ? 'La regola "$nomeBM" è stata rifiutata per decisione in parità dell\'Organizzatore nell\'evento "$evTitolo".'
                  : 'La regola "$nomeBM" non ha superato il quorum ed è stata rifiutata nell\'evento "$evTitolo".';

              await DbService.instance.notificheCollection.insertOne({
                'mittente': 'Sistema',
                'destinatario': effectivePropDa,
                'titolo': rejectTitle,
                'messaggio': rejectMsg,
                'eventoId': evId,
                'tipo': 'regola_rifiutata',
                'stato': 'consegnato',
                'letto': false,
                'data': nowIso,
              });

              unawaited(
                FcmService.instance.inviaPushAUtenti(
                  [effectivePropDa],
                  titolo: rejectTitle,
                  messaggio: rejectMsg,
                  data: {
                    'tipo': 'regola_rifiutata',
                    'eventoId': evId,
                    'bonusId': realBmHex,
                  },
                ),
              );
            }
          }
        }
      } catch (_) {}

      // 3. Sincronizza stato notifica dell'utente
      final notDocs = await DbService.instance.notificheCollection.find().toList();
      for (var notDoc in notDocs) {
        final dest = (notDoc['destinatario'] ?? '').toString().trim();
        final bId = (notDoc['bonusId'] ?? '').toString().trim().toLowerCase();
        final notId = notDoc['_id'] is ObjectId ? (notDoc['_id'] as ObjectId).oid : notDoc['_id']?.toString() ?? '';
        final isMatch = (bId.isNotEmpty && (bId == idOrEventoId.toLowerCase() || bId == realBmHex.toLowerCase())) ||
            notId == idOrEventoId;
        if (NicknameHelper.isSame(dest, userNick, uDocs) && isMatch && notDoc['_id'] is ObjectId) {
          await DbService.instance.notificheCollection.update(
            where.id(notDoc['_id'] as ObjectId),
            modify.set('stato', aFavore ? 'accettato' : 'rifiutato').set('votoEspresso', aFavore ? 'pro' : 'contro').set('letto', true),
          );
        }
      }

      // 4. Assegna +25 XP con progressione se primo voto
      if (!giaVotato) {
        for (var uDoc in uDocs) {
          if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['username'] ?? '', userNick, uDocs)) {
            final curXp = (uDoc['xp'] as num?)?.toInt() ?? 0;
            final curLiv = (uDoc['livello'] as num?)?.toInt() ?? 1;
            final curTot = (uDoc['xpTotali'] as num?)?.toInt() ?? XpProgression.calcolaXpTotaliDaLivello(curLiv, curXp);
            final prog = XpProgression.aggiungiXp(
              livelloAttuale: curLiv,
              xpLivelloAttuale: curXp,
              deltaXp: 25,
              xpTotaliAttuali: curTot,
            );

            final now = ItalianTime.now();
            final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
            final logVoce = '[${now.toIso8601String().substring(0, 10)} $timeStr] Votato ${aFavore ? "FAVOREVOLE" : "CONTRARIO"} (+25 XP)';

            final List<dynamic> oldStorico = List.from(uDoc['storicoVoti'] ?? []);
            oldStorico.insert(0, logVoce);

            await DbService.instance.utentiCollection.update(
              where.id(uDoc['_id'] as ObjectId),
              modify
                .set('xp', prog.xp)
                .set('livello', prog.livello)
                .set('xpProssimoLivello', prog.xpProssimoLivello)
                .set('xpTotali', prog.xpTotali)
                .set('storicoVoti', oldStorico),
            );
            UtenteController.invalidateCache();
            break;
          }
        }
      }

      return Response.ok(
        jsonEncode({'message': 'Voto registrato con successo', 'nuovoVotante': !giaVotato}),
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
