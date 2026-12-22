import 'dart:async';
import 'dart:convert';
import 'package:mongo_dart/mongo_dart.dart';
import 'package:shelf/shelf.dart';
import '../db/db_service.dart';
import '../models/evento.dart';
import '../models/utente.dart';
import '../services/fcm_service.dart';
import '../utils/auth_token_helper.dart';
import '../utils/italian_time.dart';
import '../utils/nickname_helper.dart';
import 'utente_controller.dart';

class _ProcessedEventRecord {
  final Map<String, dynamic> doc;
  final String stato;
  final String creatorNick;
  final List<String> cleanPart;
  final List<String> cleanInv;
  final List<String> cleanRifiutati;
  final List<String> rawRifiutati;
  final DateTime dtStart;
  final DateTime dtEnd;
  final bool isConcluso;

  const _ProcessedEventRecord({
    required this.doc,
    required this.stato,
    required this.creatorNick,
    required this.cleanPart,
    required this.cleanInv,
    required this.cleanRifiutati,
    required this.rawRifiutati,
    required this.dtStart,
    required this.dtEnd,
    required this.isConcluso,
  });
}

class EventoController {
  static Future<void> _lifecycleQueue = Future.value();

  /// Esegue in modo serializzato (senza race condition tra il Timer Always-On e GET /api/eventi)
  /// tutte le transizioni di stato degli eventi, il calcolo finale dei titoli/premi e l'invio
  /// delle notifiche automatiche (-10 minuti e conclusione evento).
  static Future<({List<_ProcessedEventRecord> records, List<Map<String, dynamic>> utentiDocs})> _runSerializedLifecycleSync() {
    final completer = Completer<({List<_ProcessedEventRecord> records, List<Map<String, dynamic>> utentiDocs})>();
    final prev = _lifecycleQueue;
    _lifecycleQueue = completer.future.then((_) {}, onError: (_) {});

    return () async {
      try {
        await prev.timeout(const Duration(seconds: 10), onTimeout: () {});
      } catch (_) {}
      try {
        final res = await _executeLifecycleSync().timeout(const Duration(seconds: 8));
        completer.complete(res);
        return res;
      } catch (e, st) {
        if (e is TimeoutException) {
          DbService.instance.markConnectionSuspect();
        }
        completer.completeError(e, st);
        rethrow;
      }
    }();
  }

  /// Entry-point pubblico per lo scheduler periodico del server (Render Always-On)
  static Future<void> runBackgroundLifecycleTick() async {
    await _runSerializedLifecycleSync();
  }

  static Future<({List<_ProcessedEventRecord> records, List<Map<String, dynamic>> utentiDocs})> _executeLifecycleSync() async {
    final now = ItalianTime.now();
    final docs = await DbService.instance.eventiCollection.find().toList();
    final utentiDocs = await UtenteController.getCachedUtentiDocs();
    final List<_ProcessedEventRecord> records = [];

    for (var d in docs) {
      final evId = d['_id'] is ObjectId ? (d['_id'] as ObjectId) : null;
      final titolo = (d['titolo'] ?? d['nome'] ?? 'Evento').toString().trim();
      final bool isTutorialEv = d['isTutorial'] == true ||
          titolo.toLowerCase().contains('festa di benvenuto');

      final dtStart = d['data'] is DateTime
          ? d['data'] as DateTime
          : (d['data'] != null ? DateTime.tryParse(d['data'].toString()) ?? now : now);
      final dtEnd = d['dataFine'] is DateTime
          ? d['dataFine'] as DateTime
          : (d['dataFine'] != null ? DateTime.tryParse(d['dataFine'].toString()) ?? dtStart.add(const Duration(hours: 4)) : dtStart.add(const Duration(hours: 4)));

      final rawCreator = (d['propostoDa'] ?? d['creatore'] ?? '').toString().trim();
      final creatorNick = NicknameHelper.resolve(rawCreator, utentiDocs);

      final rawPart = (d['partecipanti'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
      final cleanPart = rawPart.map((p) => NicknameHelper.resolve(p, utentiDocs)).toList();

      final rawInv = (d['invitati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
      final rawRifiutati = (d['rifiutati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
      final cleanRifiutati = rawRifiutati
          .where((r) => r.isNotEmpty)
          .map((r) => NicknameHelper.resolve(r, utentiDocs))
          .toSet()
          .toList();
      final cleanInv = rawInv
          .map((i) => NicknameHelper.resolve(i, utentiDocs))
          .where((i) => !rawRifiutati.any((r) => NicknameHelper.isSame(r, i, utentiDocs)))
          .toList();

      final List<String> destinatariConfermati = [];
      for (final p in cleanPart) {
        final pTrim = p.trim();
        if (pTrim.isEmpty) continue;
        if (cleanRifiutati.any((r) => NicknameHelper.isSame(r, pTrim, utentiDocs))) continue;
        if (!destinatariConfermati.any((x) => NicknameHelper.isSame(x, pTrim, utentiDocs))) {
          destinatariConfermati.add(pTrim);
        }
      }

      final bool haAltriPartecipanti = cleanPart.any((p) => p.isNotEmpty && !NicknameHelper.isSame(p, creatorNick, utentiDocs));
      String stato = (d['stato'] ?? 'in_programma').toString().toLowerCase();

      // 1. Logica di Transizione & Anti-farming
      if (stato == 'annullato') {
        // Rimane annullato
      } else if (now.isAfter(dtEnd)) {
        if (!haAltriPartecipanti && d['xpCreatoreAssegnati'] != true) {
          if (evId != null) {
            stato = 'annullato';
            d['stato'] = 'annullato';
            await DbService.instance.eventiCollection.update(
              where.id(evId),
              modify.set('stato', 'annullato').set('xpCreatoreAssegnati', false),
            );
          }
        } else if (stato != 'concluso' && evId != null) {
          stato = 'concluso';
          d['stato'] = 'concluso';
          await DbService.instance.eventiCollection.update(
            where.id(evId),
            modify.set('stato', 'concluso'),
          );
        }
      } else if (now.isAfter(dtStart)) {
        if (!haAltriPartecipanti) {
          // Orario di inizio scattato ma nessun altro partecipante oltre l'organizzatore: l'evento si annulla!
          if (stato != 'annullato' && evId != null) {
            stato = 'annullato';
            d['stato'] = 'annullato';
            await DbService.instance.eventiCollection.update(
              where.id(evId),
              modify.set('stato', 'annullato').set('xpCreatoreAssegnati', false),
            );
          }
        } else {
          if (stato != 'in_corso' && evId != null && d['xpCreatoreAssegnati'] == true) {
            await DbService.instance.eventiCollection.update(
              where.id(evId),
              modify.set('stato', 'in_corso'),
            );
          }
          stato = 'in_corso';
          d['stato'] = 'in_corso';
          // Accredito +100 XP una tantum al creatore solo quando l'evento parte regolarmente con amici
          if (d['xpCreatoreAssegnati'] != true && evId != null) {
            await DbService.instance.eventiCollection.update(
              where.id(evId),
              modify.set('stato', 'in_corso').set('xpCreatoreAssegnati', true),
            );
            d['xpCreatoreAssegnati'] = true;

            final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
            final logVoce = '[${now.toIso8601String().substring(0, 10)} $timeStr] 🏆 Evento "$titolo" avviato con successo (+100 XP)';

            for (var uDoc in utentiDocs) {
              if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['username'] ?? '', creatorNick, utentiDocs)) {
                final curXp = (uDoc['xp'] as num?)?.toInt() ?? 0;
                final curLiv = (uDoc['livello'] as num?)?.toInt() ?? 1;
                final curTot = (uDoc['xpTotali'] as num?)?.toInt() ?? XpProgression.calcolaXpTotaliDaLivello(curLiv, curXp);
                final prog = XpProgression.aggiungiXp(
                  livelloAttuale: curLiv,
                  xpLivelloAttuale: curXp,
                  deltaXp: 100,
                  xpTotaliAttuali: curTot,
                );

                final List<dynamic> curStorico = List.from(uDoc['storicoVoti'] ?? []);
                curStorico.insert(0, logVoce);

                await DbService.instance.utentiCollection.update(
                  where.id(uDoc['_id'] as ObjectId),
                  modify
                    .set('xp', prog.xp)
                    .set('livello', prog.livello)
                    .set('xpProssimoLivello', prog.xpProssimoLivello)
                    .set('xpTotali', prog.xpTotali)
                    .set('storicoVoti', curStorico),
                );
                UtenteController.invalidateCache();
                break;
              }
            }
          }

          // 1b. Avviso "Rush Finale" (-10 minuti alla fine dell'evento) per tutti i partecipanti confermati
          final int remainingSec = dtEnd.difference(now).inSeconds;
          final int totalMinutes = dtEnd.difference(dtStart).inMinutes;
          if (!isTutorialEv &&
              haAltriPartecipanti &&
              evId != null &&
              d['notificaDieciMinInviata'] != true &&
              totalMinutes >= 12 &&
              remainingSec <= 600 &&
              remainingSec > 60 &&
              destinatariConfermati.isNotEmpty) {
            try {
              await DbService.instance.eventiCollection.update(
                where.id(evId),
                modify.set('notificaDieciMinInviata', true),
              );
              d['notificaDieciMinInviata'] = true;

              final evIdStr = evId.oid;
              final evTitolo = titolo.isNotEmpty ? titolo : 'Evento Fanta';
              final nowIso = now.toIso8601String();
              for (final dest in destinatariConfermati) {
                await DbService.instance.notificheCollection.insert({
                  'mittente': 'Regia FantaEventi ⏳',
                  'destinatario': dest,
                  'titolo': '⏳ Ultimi 10 minuti: $evTitolo!',
                  'messaggio': 'L\'evento "$evTitolo" sta per finire! Affrettati a fare più bonus possibili ed evita di prendere malus per scalare la classifica!',
                  'eventoId': evIdStr,
                  'tipo': 'evento_in_scadenza',
                  'stato': 'consegnato',
                  'letto': false,
                  'data': nowIso,
                });
              }

              unawaited(
                FcmService.instance.inviaPushAUtenti(
                  destinatariConfermati,
                  titolo: '⏳ Ultimi 10 minuti: $evTitolo!',
                  messaggio: 'Affrettati a fare più bonus possibili ed evita i malus per scalare la classifica!',
                  data: {
                    'tipo': 'evento_in_scadenza',
                    'eventoId': evIdStr,
                  },
                ),
              );
            } catch (e) {
              print('⚠️ Errore invio notifica -10 min ($evId): $e');
            }
          }
        }
      }

      // Auto-eliminazione definitiva dal feed e dal DB dopo 5 giorni dalla conclusione
      final bool isConcluso = stato != 'annullato' && (now.isAfter(dtEnd) || stato == 'concluso');
      if (isConcluso && now.difference(dtEnd).inDays >= 5) {
        if (evId != null) {
          try {
            final evIdStr = evId.oid;
            await DbService.instance.eventiCollection.remove(where.id(evId));
            final bmDocs = await DbService.instance.bonusMalusCollection.find(where.eq('eventoId', evIdStr)).toList();
            for (var bm in bmDocs) {
              final bmId = bm['_id'] is ObjectId
                  ? (bm['_id'] as ObjectId).oid
                  : (bm['_id']?.toString() ?? '');
              if (bmId.isNotEmpty) {
                await DbService.instance.votazioniCollection.remove(
                  where.eq('votazioneId', bmId).or(where.eq('bonusId', bmId)),
                );
              }
            }
            await DbService.instance.votazioniCollection.remove(where.eq('eventoId', evIdStr));
            await DbService.instance.bonusMalusCollection.remove(where.eq('eventoId', evIdStr));
            await DbService.instance.notificheCollection.remove(where.eq('eventoId', evIdStr));
            await DbService.instance.fotoEventoCollection.remove(where.eq('eventoId', evIdStr));
          } catch (e) {
            print('⚠️ Errore auto-eliminazione evento scaduto ($evId): $e');
          }
        }
        continue;
      }

      final bool wasAlreadyFinalizedBefore =
          d['badgeVincitoreAssegnato'] == true && d['titoliAssegnati'] == true;

      // Se l'evento è appena finito (negli ultimi 5 giorni), assegna premi/badge/titoli una sola volta
      if (isConcluso && (d['badgeVincitoreAssegnato'] != true || d['titoliAssegnati'] != true)) {
        try {
          final evTitolo = titolo.isNotEmpty ? titolo : 'Evento Fanta';
          final evIdStr = evId?.oid ?? (d['_id']?.toString() ?? d['id']?.toString() ?? '');
          final dateStr = '${dtEnd.day.toString().padLeft(2, '0')}/${dtEnd.month.toString().padLeft(2, '0')}/${dtEnd.year}';
          final partBadge = '🎉 Partecipato a "$evTitolo" ($dateStr)';

          final bmList = await DbService.instance.bonusMalusCollection.find(
            where.eq('eventoId', evIdStr).or(where.eq('eventoId', evTitolo)),
          ).toList();
          final allVotazioni = await DbService.instance.votazioniCollection.find().toList();
          final uDocs = await UtenteController.getCachedUtentiDocs(forceRefresh: true);

          final Map<String, int> punteggi = {for (var p in cleanPart) p: 0};
          final Map<String, int> malusPerUtente = {for (var p in cleanPart) p.trim().toLowerCase(): 0};
          final Map<String, int> attivitaPerUtente = {for (var p in cleanPart) p.trim().toLowerCase(): 0};
          final Map<String, int> azioniTotaliPerUtente = {for (var p in cleanPart) p.trim().toLowerCase(): 0};

          String? findPartKeyLower(String rawUser) {
            final resolved = NicknameHelper.resolve(rawUser, uDocs).trim().toLowerCase();
            if (attivitaPerUtente.containsKey(resolved)) return resolved;
            for (var k in attivitaPerUtente.keys) {
              if (NicknameHelper.isSame(k, rawUser, uDocs)) return k;
            }
            return null;
          }

          String? findPunteggiKey(String rawUser) {
            final resolved = NicknameHelper.resolve(rawUser, uDocs);
            if (punteggi.containsKey(resolved)) return resolved;
            for (var k in punteggi.keys) {
              if (NicknameHelper.isSame(k, rawUser, uDocs)) return k;
            }
            return null;
          }

          final Set<String> bmIds = {};
          int totaleAssegnazioniApprovate = 0;
          for (var bm in bmList) {
            final bmIdStr = (bm['_id'] is ObjectId
                    ? (bm['_id'] as ObjectId).oid
                    : (bm['_id']?.toString() ?? bm['id']?.toString() ?? ''))
                .toLowerCase();
            if (bmIdStr.isNotEmpty) bmIds.add(bmIdStr);
            final nomeBm = (bm['nome'] ?? bm['titolo'] ?? '').toString().toLowerCase();
            if (nomeBm.isNotEmpty) bmIds.add(nomeBm);

            final catUpper = (bm['categoria'] ?? '').toString().toUpperCase();
            final bool isVarSanzione = catUpper == 'VAR' ||
                catUpper == 'FEAR' ||
                catUpper == 'F.E.A.R.' ||
                nomeBm.contains('falsa testimonianza') ||
                (bm['descrizione'] ?? '').toString().toLowerCase().contains('sanzione per denuncia');

            final prop = (bm['propostoDa'] ?? '').toString().trim();
            final propKey = prop.isNotEmpty ? findPartKeyLower(prop) : null;
            if (!isVarSanzione && propKey != null) {
              attivitaPerUtente[propKey] = (attivitaPerUtente[propKey] ?? 0) + 1;
              azioniTotaliPerUtente[propKey] = (azioniTotaliPerUtente[propKey] ?? 0) + 1;
            }

            final ass = (bm['assegnatoA'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
            final pt = (bm['punti'] as num?)?.toInt() ?? 0;
            final bool approvato = bm['approvato'] == true || bm['stato'] == 'approvato';

            for (var u in ass) {
              final uLowerKey = findPartKeyLower(u);
              if (uLowerKey != null) {
                azioniTotaliPerUtente[uLowerKey] = (azioniTotaliPerUtente[uLowerKey] ?? 0) + 1;
              }
              if (approvato) {
                totaleAssegnazioniApprovate++;
                final pKey = findPunteggiKey(u) ?? NicknameHelper.resolve(u, uDocs);
                punteggi[pKey] = (punteggi[pKey] ?? 0) + pt;
                if (pt < 0 && uLowerKey != null) {
                  malusPerUtente[uLowerKey] = (malusPerUtente[uLowerKey] ?? 0) + pt.abs();
                }
              }
            }
          }

          for (var v in allVotazioni) {
            final vEvId = (v['eventoId'] ?? v['bonusMalus']?['eventoId'] ?? '').toString().trim().toLowerCase();
            final vBonusId = (v['bonusId'] ?? v['votazioneId'] ?? '').toString().trim().toLowerCase();
            final vBonusTit = (v['bonusTitolo'] ?? '').toString().trim().toLowerCase();

            final bool isForThisEvent =
                (vEvId.isNotEmpty && (vEvId == evIdStr.toLowerCase() || vEvId == evTitolo.toLowerCase())) ||
                (vBonusId.isNotEmpty && bmIds.contains(vBonusId)) ||
                (vBonusTit.isNotEmpty && bmIds.contains(vBonusTit));

            if (!isForThisEvent) continue;

            if (v['utente'] != null) {
              final voterKey = findPartKeyLower(v['utente'].toString());
              if (voterKey != null) {
                attivitaPerUtente[voterKey] = (attivitaPerUtente[voterKey] ?? 0) + 1;
                azioniTotaliPerUtente[voterKey] = (azioniTotaliPerUtente[voterKey] ?? 0) + 1;
              }
            } else if (v['votiUtenti'] is Map) {
              final votiMap = v['votiUtenti'] as Map;
              for (var voter in votiMap.keys) {
                final voterKey = findPartKeyLower(voter.toString());
                if (voterKey != null) {
                  attivitaPerUtente[voterKey] = (attivitaPerUtente[voterKey] ?? 0) + 1;
                  azioniTotaliPerUtente[voterKey] = (azioniTotaliPerUtente[voterKey] ?? 0) + 1;
                }
              }
            }
          }

          bool usersUpdated = false;
          final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

          // 1. Assegna badge al 1° in classifica
          String? vincitoreNick;
          if (punteggi.isNotEmpty) {
            final sorted = punteggi.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
            vincitoreNick = NicknameHelper.resolve(sorted.first.key, uDocs);
            final badgeMap = {
              'titolo': '🏆 Vincitore Evento',
              'evento': evTitolo,
              'punti': sorted.first.value,
              'data': now.toIso8601String(),
            };

            for (var uDoc in uDocs) {
              final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
              if (NicknameHelper.isSame(uNick, vincitoreNick, uDocs)) {
                final List<dynamic> currentBadgeVincitore = List.from(uDoc['badgeVincitore'] ?? []);
                if (!currentBadgeVincitore.any((b) => b is Map && b['evento'] == badgeMap['evento'])) {
                  currentBadgeVincitore.add(badgeMap);
                  final List<dynamic> currentStorico = List.from(uDoc['storicoVoti'] ?? []);
                  final logVoce = '[${now.toIso8601String().substring(0, 10)} $timeStr] 🏆 Vincitore dell\'evento "$evTitolo" (+${sorted.first.value} PT)';
                  currentStorico.insert(0, logVoce);
                  await DbService.instance.utentiCollection.update(
                    where.id(uDoc['_id'] as ObjectId),
                    modify
                      .set('badgeVincitore', currentBadgeVincitore)
                      .set('storicoVoti', currentStorico),
                  );
                  usersUpdated = true;
                }
              }
            }
          }

          // 1b. Premio Podio in FantaSpicci (Anti-Evento Finto: non tutorial, >= 2 partecipanti, >= 60 min durata, >= 1 bonus/malus assegnato, max 2 premi podio/giorno per giocatore)
          final int durataMinutiReale = dtEnd.difference(dtStart).inMinutes;
          if (d['fantaSpicciPodioAssegnati'] != true) {
            if (!isTutorialEv &&
                cleanPart.length >= 2 &&
                durataMinutiReale >= 60 &&
                totaleAssegnazioniApprovate >= 1 &&
                punteggi.isNotEmpty) {
              final sortedPodio = punteggi.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
              final List<int> premiPodio = cleanPart.length >= 3 ? const [25, 15, 10] : const [25];
              final String todayPodStr = now.toIso8601String().substring(0, 10);

              for (int posIdx = 0; posIdx < premiPodio.length && posIdx < sortedPodio.length; posIdx++) {
                final podiumNick = NicknameHelper.resolve(sortedPodio[posIdx].key, uDocs);
                final int premioFs = premiPodio[posIdx];
                final String medaglia = posIdx == 0 ? '🥇 1°' : (posIdx == 1 ? '🥈 2°' : '🥉 3°');

                for (var uDoc in uDocs) {
                  final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
                  if (NicknameHelper.isSame(uNick, podiumNick, uDocs) && uDoc['_id'] is ObjectId) {
                    final String savedPodDate = (uDoc['dailyPodiumFsDate'] ?? '').toString().trim();
                    final int curPodCount = (savedPodDate == todayPodStr)
                        ? ((uDoc['dailyPodiumFsCount'] as num?)?.toInt() ?? 0)
                        : 0;
                    if (curPodCount < 2) {
                      final int curRealFs = Utente.extractRealFantaSpicciFromMap(uDoc);
                      final int newRealFs = curRealFs + premioFs;
                      final int newPodCount = curPodCount + 1;
                      final List<dynamic> curStorico = List.from(uDoc['storicoVoti'] ?? []);
                      curStorico.insert(
                        0,
                        '[$todayPodStr $timeStr] 🪙 Premio Podio "$evTitolo" ($medaglia posto: +$premioFs FantaSpicci)',
                      );
                      var podMod = modify
                          .set('fantaSpicciReali', newRealFs)
                          .set('fantaSpicci', newRealFs)
                          .set('dailyPodiumFsDate', todayPodStr)
                          .set('dailyPodiumFsCount', newPodCount)
                          .set('storicoVoti', curStorico);
                      if (uDoc['isStoreTesterActive'] == true) {
                        final curTesterFs = (uDoc['testerFantaSpicci'] as num?)?.toInt() ?? 500;
                        podMod = podMod.set('testerFantaSpicci', (curTesterFs < 0 ? 0 : curTesterFs) + premioFs);
                      }
                      await DbService.instance.utentiCollection.update(
                        where.id(uDoc['_id'] as ObjectId),
                        podMod,
                      );
                      uDoc['fantaSpicciReali'] = newRealFs;
                      uDoc['fantaSpicci'] = newRealFs;
                      uDoc['dailyPodiumFsDate'] = todayPodStr;
                      uDoc['dailyPodiumFsCount'] = newPodCount;
                      uDoc['storicoVoti'] = curStorico;
                      usersUpdated = true;
                    }
                    break;
                  }
                }
              }
            }
            d['fantaSpicciPodioAssegnati'] = true;
            if (evId != null) {
              await DbService.instance.eventiCollection.update(
                where.id(evId),
                modify.set('fantaSpicciPodioAssegnati', true),
              );
            }
          }

          // 2. Assegna Badge Partecipazione a TUTTI i partecipanti
          for (var part in cleanPart) {
            for (var uDoc in uDocs) {
              final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
              if (NicknameHelper.isSame(uNick, part, uDocs)) {
                final List<dynamic> currentBadgeList = List.from(uDoc['badgeList'] ?? []);
                if (!currentBadgeList.any((b) => b.toString().contains(evTitolo))) {
                  currentBadgeList.add(partBadge);
                  await DbService.instance.utentiCollection.update(
                    where.id(uDoc['_id'] as ObjectId),
                    modify.set('badgeList', currentBadgeList),
                  );
                  usersUpdated = true;
                }
              }
            }
          }

          // 3. Assegnazione Titoli Permanenti della Bacheca (Re dei Malus, L'Avvocato, Fantasma, Lo Sbirro, Il Giustiziere)
          if (d['titoliAssegnati'] != true) {
            int maxMalus = 0;
            String? bestMalusUser;
            malusPerUtente.forEach((k, v) {
              if (v > maxMalus) {
                maxMalus = v;
                bestMalusUser = NicknameHelper.resolve(k, uDocs);
              }
            });

            int maxAtt = 0;
            String? bestGiudiceUser;
            attivitaPerUtente.forEach((k, v) {
              if (v > maxAtt) {
                maxAtt = v;
                bestGiudiceUser = NicknameHelper.resolve(k, uDocs);
              }
            });

            String? bestFantasmaUser;
            int minAzioni = 0;
            if (cleanPart.length > 1) {
              int lowestAz = 999999;
              for (var p in cleanPart) {
                if (vincitoreNick != null && NicknameHelper.isSame(p, vincitoreNick, uDocs)) continue;
                final pNorm = p.trim().toLowerCase();
                final az = azioniTotaliPerUtente[pNorm] ?? 0;
                if (az < lowestAz) {
                  lowestAz = az;
                  minAzioni = az;
                  bestFantasmaUser = NicknameHelper.resolve(p, uDocs);
                }
              }
            }

            // Auto-scadenza richieste VAR pendenti ed eliminazione foto
            if (evIdStr.isNotEmpty) {
              try {
                await DbService.instance.richiesteVarCollection.update(
                  where.eq('eventoId', evIdStr).and(where.eq('stato', 'in_attesa')),
                  modify.set('stato', 'scaduta').unset('fotoBase64'),
                  multiUpdate: true,
                );
                await DbService.instance.richiesteVarCollection.update(
                  where.eq('eventoId', evIdStr),
                  modify.unset('fotoBase64'),
                  multiUpdate: true,
                );
              } catch (_) {}
            }

            // Calcolo Lo Sbirro e Il Giustiziere per questo evento
            final Map<String, int> sbirroPerUtente = {};
            final Map<String, int> giustizierePerUtente = {};
            if (evIdStr.isNotEmpty) {
              try {
                final varDocs = await DbService.instance.richiesteVarCollection
                    .find(where.eq('eventoId', evIdStr))
                    .toList();
                for (var r in varDocs) {
                  final tipo = (r['tipo'] ?? '').toString().toLowerCase();
                  final req = NicknameHelper.resolve((r['richiedente'] ?? '').toString(), uDocs);
                  if (req.isEmpty) continue;
                  if (r['stato'] == 'approvata') {
                    giustizierePerUtente[req] = (giustizierePerUtente[req] ?? 0) + 1;
                  }
                  if (tipo == 'malus') {
                    sbirroPerUtente[req] = (sbirroPerUtente[req] ?? 0) + 1;
                  }
                }
              } catch (_) {}
            }

            int maxSbirro = 0;
            String? bestSbirroUser;
            sbirroPerUtente.forEach((k, v) {
              if (v > maxSbirro) {
                maxSbirro = v;
                bestSbirroUser = k;
              }
            });

            int maxGiustiziere = 0;
            String? bestGiustiziereUser;
            giustizierePerUtente.forEach((k, v) {
              if (v > maxGiustiziere) {
                maxGiustiziere = v;
                bestGiustiziereUser = k;
              }
            });

            for (var uDoc in uDocs) {
              final uId = uDoc['_id'] as ObjectId;
              final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
              var mod = modify;
              bool shouldUpdate = false;

              if (bestMalusUser != null && NicknameHelper.isSame(uNick, bestMalusUser!, uDocs) && maxMalus > 0) {
                final cur = (uDoc['countReMalus'] as num?)?.toInt() ?? 0;
                mod = mod.set('countReMalus', cur + 1);
                shouldUpdate = true;
              }
              if (bestGiudiceUser != null && NicknameHelper.isSame(uNick, bestGiudiceUser!, uDocs) && maxAtt > 0) {
                final cur = (uDoc['countGiudice'] as num?)?.toInt() ?? (uDoc['countAvvocato'] as num?)?.toInt() ?? 0;
                mod = mod.set('countGiudice', cur + 1).set('countAvvocato', cur + 1);
                shouldUpdate = true;
              }
              if (bestFantasmaUser != null && NicknameHelper.isSame(uNick, bestFantasmaUser, uDocs)) {
                final cur = (uDoc['countFantasma'] as num?)?.toInt() ?? 0;
                mod = mod.set('countFantasma', cur + 1);
                shouldUpdate = true;
              }
              if (bestSbirroUser != null && NicknameHelper.isSame(uNick, bestSbirroUser!, uDocs) && maxSbirro > 0) {
                final cur = (uDoc['countSbirro'] as num?)?.toInt() ?? 0;
                mod = mod.set('countSbirro', cur + 1);
                shouldUpdate = true;
              }
              if (bestGiustiziereUser != null && NicknameHelper.isSame(uNick, bestGiustiziereUser!, uDocs) && maxGiustiziere > 0) {
                final cur = (uDoc['countGiustiziere'] as num?)?.toInt() ?? 0;
                mod = mod.set('countGiustiziere', cur + 1);
                shouldUpdate = true;
              }

              if (shouldUpdate) {
                await DbService.instance.utentiCollection.update(where.id(uId), mod);
                usersUpdated = true;
              }
            }

            final Map<String, dynamic> titoliMap = {
              'campione': vincitoreNick,
              'campionePunti': (vincitoreNick != null ? (punteggi[vincitoreNick] ?? 0) : 0),
              if (bestMalusUser != null && maxMalus > 0) ...{
                'reMalus': bestMalusUser,
                'reMalusPunti': maxMalus,
              },
              if (bestGiudiceUser != null && maxAtt > 0) ...{
                'avvocato': bestGiudiceUser,
                'avvocatoAzioni': maxAtt,
              },
              if (bestFantasmaUser != null) ...{
                'fantasma': bestFantasmaUser,
                'fantasmaAzioni': minAzioni,
              },
              if (bestSbirroUser != null && maxSbirro > 0) ...{
                'sbirro': bestSbirroUser,
                'sbirroDenunce': maxSbirro,
              },
              if (bestGiustiziereUser != null && maxGiustiziere > 0) ...{
                'giustiziere': bestGiustiziereUser,
                'giustiziereApprovate': maxGiustiziere,
              },
            };

            d['badgeVincitoreAssegnato'] = true;
            d['titoliAssegnati'] = true;
            d['titoliVincitori'] = titoliMap;
            d['stato'] = 'concluso';

            if (evId != null) {
              await DbService.instance.eventiCollection.update(
                where.id(evId),
                modify
                  .set('badgeVincitoreAssegnato', true)
                  .set('titoliAssegnati', true)
                  .set('titoliVincitori', titoliMap)
                  .set('stato', 'concluso'),
              );
            }
          }

          if (usersUpdated) {
            UtenteController.invalidateCache();
          }
        } catch (errPremi) {
          print('⚠️ Errore calcolo fine evento ($evId): $errPremi');
        }
      }

      // Notifica indipendente di conclusione evento (inviata una sola volta e solo per eventi appena terminati)
      if (isConcluso && d['notificaFineInviata'] != true && evId != null) {
        try {
          await DbService.instance.eventiCollection.update(
            where.id(evId),
            modify.set('notificaFineInviata', true),
          );
          d['notificaFineInviata'] = true;

          final bool isRecentConclusion = now.difference(dtEnd).inMinutes <= 20;
          if (!wasAlreadyFinalizedBefore &&
              isRecentConclusion &&
              haAltriPartecipanti &&
              !isTutorialEv &&
              destinatariConfermati.isNotEmpty) {
            final evIdStr = evId.oid;
            final evTitolo = titolo.isNotEmpty ? titolo : 'Evento Fanta';
            final nowIso = now.toIso8601String();
            for (final dest in destinatariConfermati) {
              await DbService.instance.notificheCollection.insert({
                'mittente': 'Regia FantaEventi 🏁',
                'destinatario': dest,
                'titolo': '🏁 Evento Concluso: $evTitolo!',
                'messaggio': 'L\'evento "$evTitolo" è ufficialmente terminato! Vai subito a scoprire la classifica finale, il podio e tutti i titoli assegnati!',
                'eventoId': evIdStr,
                'tipo': 'evento_concluso',
                'stato': 'consegnato',
                'letto': false,
                'data': nowIso,
              });
            }

            unawaited(
              FcmService.instance.inviaPushAUtenti(
                destinatariConfermati,
                titolo: '🏁 Evento Concluso: $evTitolo!',
                messaggio: 'L\'evento "$evTitolo" è terminato! Vai a vedere la classifica finale e i titoli!',
                data: {
                  'tipo': 'evento_concluso',
                  'eventoId': evIdStr,
                },
              ),
            );
          }
        } catch (e) {
          print('⚠️ Errore invio notifica conclusione evento ($evId): $e');
        }
      }

      records.add(
        _ProcessedEventRecord(
          doc: d,
          stato: stato,
          creatorNick: creatorNick,
          cleanPart: cleanPart,
          cleanInv: cleanInv,
          cleanRifiutati: cleanRifiutati,
          rawRifiutati: rawRifiutati,
          dtStart: dtStart,
          dtEnd: dtEnd,
          isConcluso: isConcluso,
        ),
      );
    }

    final latestUtentiDocs = await UtenteController.getCachedUtentiDocs();
    return (records: records, utentiDocs: latestUtentiDocs);
  }

  // GET /api/eventi
  Future<Response> getEventi(Request request) async {
    try {
      final now = ItalianTime.now();
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final queryUtente = (request.url.queryParameters['utente'] ?? '').toString().trim();
      final utenteRichiedente = (!isAdmin && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (queryUtente.isNotEmpty ? queryUtente : verifiedCaller);

      final syncResult = await _runSerializedLifecycleSync();
      final utentiDocs = syncResult.utentiDocs;
      final List<Map<String, dynamic>> resultList = [];

      for (final rec in syncResult.records) {
        final d = rec.doc;
        final evento = Evento.fromMap(d);

        if (utenteRichiedente.isNotEmpty) {
          if (rec.rawRifiutati.any((r) => NicknameHelper.isSame(r, utenteRichiedente, utentiDocs))) {
            continue;
          }
          final bool isCreatore = NicknameHelper.isSame(rec.creatorNick, utenteRichiedente, utentiDocs);
          final bool isPartecipante = isCreatore ||
              rec.cleanPart.any((p) => NicknameHelper.isSame(p, utenteRichiedente, utentiDocs));
          final bool isInvitato = rec.cleanInv.any((i) => NicknameHelper.isSame(i, utenteRichiedente, utentiDocs));

          if (!isCreatore && !isPartecipante && !isInvitato) {
            continue;
          }
          if (!isCreatore && !isPartecipante && isInvitato) {
            final bool isInizioPassatoDa30Min = now.isAfter(rec.dtStart.add(const Duration(minutes: 30)));
            if (rec.isConcluso || isInizioPassatoDa30Min) {
              continue;
            }
          }
        }

        final json = evento.toJson();
        json['stato'] = rec.stato;
        json['propostoDa'] = rec.creatorNick;
        json['creatore'] = rec.creatorNick;
        json['partecipanti'] = rec.cleanPart;
        json['invitati'] = rec.cleanInv;
        json['rifiutati'] = rec.cleanRifiutati;
        json['badgeVincitoreAssegnato'] = d['badgeVincitoreAssegnato'] == true;
        json['titoliAssegnati'] = d['titoliAssegnati'] == true;
        if (d['titoliVincitori'] != null) {
          json['titoliVincitori'] = d['titoliVincitori'];
        }

        resultList.add(json);
      }

      return Response.ok(
        jsonEncode(resultList),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      print('❌ Errore durante il recupero degli eventi: $e');
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/eventi/crea
  Future<Response> creaEvento(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;

      final utentiDocs = await UtenteController.getCachedUtentiDocs();

      final titolo = data['titolo'] ?? data['nome'] ?? 'Evento FantaEventi';
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final bodyProposto = (data['propostoDa'] ?? data['creatoreId'] ?? 'Cloud').toString().trim();
      final rawProposto = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : bodyProposto;
      final String propostoDa = NicknameHelper.resolve(rawProposto, utentiDocs);

      final rawPartecipanti = (data['partecipanti'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
      final rawInvitati = (data['invitati'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
      final Set<String> invitatiSet = {...rawPartecipanti, ...rawInvitati};

      // Solamente il Creatore è confermato nei partecipanti all'inizio
      final List<String> partecipantiConfermati = [propostoDa];
      final List<String> invitatiFinali = invitatiSet
          .where((p) => !NicknameHelper.isSame(p, propostoDa, utentiDocs))
          .map((p) => NicknameHelper.resolve(p, utentiDocs))
          .toList();

      final now = ItalianTime.now();
      final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final logVoce = '[${now.toIso8601String().substring(0, 10)} $timeStr] Creato evento "$titolo" (in attesa di avvio)';

      final dtInizio = data['data'] != null ? DateTime.parse(data['data']) : now;
      final dtFine = data['dataFine'] != null ? DateTime.parse(data['dataFine']) : dtInizio.add(const Duration(hours: 4));

      final bool isTutorialSim = data['awardXp'] == false;
      final eventoMap = {
        'titolo': titolo,
        'nome': titolo,
        'descrizione': data['descrizione'] ?? '',
        'data': dtInizio.toIso8601String(),
        'dataFine': dtFine.toIso8601String(),
        'luogo': data['luogo'] ?? '',
        'latitudine': data['latitudine'],
        'longitudine': data['longitudine'],
        'stato': 'in_programma',
        'propostoDa': propostoDa,
        'creatore': propostoDa,
        'partecipanti': partecipantiConfermati,
        'invitati': invitatiFinali,
        'isTutorial': isTutorialSim,
        'xpCreatoreAssegnati': false, // Deferito a quando l'evento parte in corso
        'penalitaFalsaTestimonianza': data['penalitaFalsaTestimonianza'] ?? -10,
        'copertinaUrl': data['copertinaUrl'] ?? '',
      };

      // Anti-duplicazione idempotente: se un evento identico è già stato creato dal medesimo creatore, restituiscilo
      final existingRecent = await DbService.instance.eventiCollection.findOne(
        where.eq('titolo', titolo).and(where.eq('propostoDa', propostoDa)),
      );
      if (existingRecent != null) {
        final existingId = existingRecent['_id']?.oid ?? existingRecent['_id']?.toString() ?? '';
        return Response.ok(
          jsonEncode({'message': 'Evento già creato con successo', 'id': existingId}),
          headers: {'content-type': 'application/json'},
        );
      }

      final res = await DbService.instance.eventiCollection.insertOne(eventoMap);
      final insertedId = res.id?.oid ?? '';

      // Aggiungi voce storico al creatore senza accreditare XP (escluso l'evento simulato del tutorial)
      if (!isTutorialSim) {
        for (var uDoc in utentiDocs) {
          if (NicknameHelper.isSame(uDoc['nickname'] ?? uDoc['username'] ?? '', propostoDa, utentiDocs)) {
            final List<dynamic> curStorico = List.from(uDoc['storicoVoti'] ?? []);
            curStorico.insert(0, logVoce);
            await DbService.instance.utentiCollection.update(
              where.id(uDoc['_id'] as ObjectId),
              modify.set('storicoVoti', curStorico),
            );
            UtenteController.invalidateCache();
            break;
          }
        }
      }

      // Notifiche di invito ai partecipanti invitati
      for (var inv in invitatiFinali) {
        final existingNotif = await DbService.instance.notificheCollection.findOne(
          where.eq('eventoId', insertedId).and(where.eq('destinatario', inv)).and(where.eq('tipo', 'invito')),
        );
        if (existingNotif == null) {
          try {
            await DbService.instance.notificheCollection.insertOne({
              'mittente': propostoDa,
              'destinatario': inv,
              'titolo': 'Invito ad Evento: $titolo',
              'messaggio': '$propostoDa ti ha invitato a partecipare all\'evento "$titolo"!',
              'eventoId': insertedId,
              'tipo': 'invito',
              'stato': 'in_attesa',
              'letto': false,
              'data': now.toIso8601String(),
            });
          } catch (_) {}
        }
      }

      if (invitatiFinali.isNotEmpty) {
        unawaited(
          FcmService.instance.inviaPushAUtenti(
            invitatiFinali,
            titolo: '🎉 Invito ad Evento: $titolo',
            messaggio: '$propostoDa ti ha invitato a partecipare all\'evento "$titolo"!',
            data: {
              'tipo': 'invito',
              'eventoId': insertedId,
            },
          ),
        );
      }

      return Response.ok(
        jsonEncode({'message': 'Evento creato con successo', 'id': insertedId}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/eventi/partecipa
  Future<Response> partecipaEvento(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final eventoId = data['eventoId']?.toString() ?? '';
      final bodyUtente = data['utente']?.toString().trim() ?? '';
      final utenteName = (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (bodyUtente.isNotEmpty ? bodyUtente : (verifiedCaller ?? ''));

      if (eventoId.isEmpty || utenteName.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID Evento ed Utente sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      ObjectId? objId;
      try { objId = ObjectId.fromHexString(eventoId); } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('nome', eventoId);
      final doc = await DbService.instance.eventiCollection.findOne(selector);

      if (doc != null) {
        final stato = (doc['stato'] ?? 'in_programma').toString().toLowerCase();
        final dateStr = doc['data']?.toString() ?? '';
        final dtStart = DateTime.tryParse(dateStr);
        final now = ItalianTime.now();

        if (stato == 'concluso' || stato == 'in_corso' || (dtStart != null && now.isAfter(dtStart))) {
          return Response.badRequest(
            body: jsonEncode({'error': 'Le iscrizioni per questo evento sono chiuse'}),
            headers: {'content-type': 'application/json'},
          );
        }

        final utentiDocs = await UtenteController.getCachedUtentiDocs();
        final resolvedCaller = NicknameHelper.resolve(utenteName, utentiDocs);
        final rawCreator = (doc['propostoDa'] ?? doc['creatore'] ?? '').toString().trim();
        final resolvedCreator = NicknameHelper.resolve(rawCreator, utentiDocs);
        final evTitolo = (doc['titolo'] ?? doc['nome'] ?? 'Evento').toString().trim();
        final canonicalEvId = objId != null
            ? objId.oid
            : (doc['_id'] is ObjectId ? (doc['_id'] as ObjectId).oid : eventoId);
        final rawPart = (doc['partecipanti'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
        final rawInv = (doc['invitati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];
        final rawRifiutati = (doc['rifiutati'] as List<dynamic>?)?.map((e) => e.toString().trim()).toList() ?? [];

        if (rawRifiutati.any((r) => NicknameHelper.isSame(r, resolvedCaller, utentiDocs))) {
          return Response.forbidden(
            jsonEncode({'error': 'Non sei nella lista degli invitati: hai già rifiutato l\'invito a questo evento!'}),
            headers: {'content-type': 'application/json'},
          );
        }

        final bool isCreatore = NicknameHelper.isSame(resolvedCreator, resolvedCaller, utentiDocs);
        final bool isGiaPart = rawPart.any((p) => NicknameHelper.isSame(p, resolvedCaller, utentiDocs));
        final bool isInvitato = rawInv.any((i) => NicknameHelper.isSame(i, resolvedCaller, utentiDocs));

        if (!isCreatore && !isGiaPart && !isInvitato) {
          return Response.forbidden(
            jsonEncode({'error': 'Non sei nella lista degli invitati per questo evento!'}),
            headers: {'content-type': 'application/json'},
          );
        }

        final pullList = {
          utenteName,
          utenteName.toLowerCase(),
          utenteName.toUpperCase(),
          utenteName.trim(),
          resolvedCaller,
          resolvedCaller.toLowerCase(),
          resolvedCaller.toUpperCase(),
        }.toList();

        await DbService.instance.eventiCollection.update(
          selector,
          modify
            .addToSet('partecipanti', resolvedCaller)
            .pullAll('invitati', pullList),
        );

        // Se c'era una notifica di invito per questo utente, segnalala come accettata e letta
        try {
          final invNots = await DbService.instance.notificheCollection
              .find(where.eq('tipo', 'invito'))
              .toList();
          for (final n in invNots) {
            if (n['_id'] is! ObjectId) continue;
            final nDest = (n['destinatario'] ?? '').toString().trim();
            final nEvId = (n['eventoId'] ?? '').toString().trim().toLowerCase();
            if (NicknameHelper.isSame(nDest, resolvedCaller, utentiDocs) &&
                (nEvId == canonicalEvId.toLowerCase() || nEvId == eventoId.toLowerCase())) {
              await DbService.instance.notificheCollection.update(
                where.id(n['_id'] as ObjectId),
                modify.set('stato', 'accettato').set('votoEspresso', 'pro').set('letto', true),
              );
            }
          }
        } catch (_) {}

        // Notifica all'organizzatore (in-app + push) quando un invitato accetta l'invito
        if (!isCreatore && !isGiaPart && resolvedCreator.isNotEmpty) {
          final notifTitle = '✅ Invito Accettato: $evTitolo';
          final notifMsg = '@$resolvedCaller ha accettato il tuo invito e parteciperà all\'evento "$evTitolo"!';
          try {
            await DbService.instance.notificheCollection.insertOne({
              'mittente': resolvedCaller,
              'destinatario': resolvedCreator,
              'titolo': notifTitle,
              'messaggio': notifMsg,
              'eventoId': canonicalEvId,
              'eventoTitolo': evTitolo,
              'tipo': 'risposta_invito',
              'stato': 'consegnato',
              'letto': false,
              'data': now.toIso8601String(),
            });
            unawaited(
              FcmService.instance.inviaPushAUtenti(
                [resolvedCreator],
                titolo: notifTitle,
                messaggio: notifMsg,
                data: {
                  'tipo': 'risposta_invito',
                  'eventoId': canonicalEvId,
                },
              ),
            );
          } catch (_) {}
        }
      }

      return Response.ok(
        jsonEncode({'message': 'Iscrizione all\'evento effettuata con successo!'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/eventi/rifiuta
  /// Permette a un utente invitato (in sospeso) di rifiutare l'invito direttamente dalla scheda evento,
  /// con lo stesso identico effetto del tasto "Rifiuta" nel Centro Notifiche + notifica all'organizzatore.
  Future<Response> rifiutaInvitoEvento(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String eventoId = (data['eventoId'] ?? '').toString().trim();
      final String bodyUtente = (data['utente'] ?? '').toString().trim();
      final String callerRaw = (!isAdmin && verifiedCaller.isNotEmpty)
          ? verifiedCaller
          : (bodyUtente.isNotEmpty ? bodyUtente : verifiedCaller);

      if (eventoId.isEmpty || callerRaw.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID Evento ed Utente sono obbligatori.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(eventoId);
      } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('nome', eventoId);
      final doc = await DbService.instance.eventiCollection.findOne(selector);

      if (doc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato nel database.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final utentiDocs = await UtenteController.getCachedUtentiDocs();
      final String resolvedCaller = NicknameHelper.resolve(callerRaw, utentiDocs);
      final String rawCreator = (doc['propostoDa'] ?? doc['creatore'] ?? '').toString().trim();
      final String resolvedCreator = NicknameHelper.resolve(rawCreator, utentiDocs);
      final String evTitolo = (doc['titolo'] ?? doc['nome'] ?? 'Evento').toString().trim();
      final String canonicalEvId = objId != null
          ? objId.oid
          : (doc['_id'] is ObjectId ? (doc['_id'] as ObjectId).oid : eventoId);

      if (NicknameHelper.isSame(resolvedCreator, resolvedCaller, utentiDocs)) {
        return Response.forbidden(
          jsonEncode({'error': 'Sei l\'organizzatore di questo evento, non puoi rifiutare l\'invito.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final now = ItalianTime.now();
      final List<String> currentInv = (doc['invitati'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          <String>[];
      final List<String> currentPart = (doc['partecipanti'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          <String>[];
      final List<String> currentRifiutati = (doc['rifiutati'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          <String>[];

      final bool eraGiaRifiutato =
          currentRifiutati.any((r) => NicknameHelper.isSame(r, resolvedCaller, utentiDocs));
      final bool eraInvitato =
          currentInv.any((i) => NicknameHelper.isSame(i, resolvedCaller, utentiDocs));
      final bool eraPartecipante =
          currentPart.any((p) => NicknameHelper.isSame(p, resolvedCaller, utentiDocs));

      if (!eraInvitato && !eraPartecipante && !eraGiaRifiutato) {
        return Response.forbidden(
          jsonEncode({'error': 'Non risulti tra gli invitati di questo evento.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      currentInv.removeWhere((i) => NicknameHelper.isSame(i, resolvedCaller, utentiDocs));
      currentPart.removeWhere((p) => NicknameHelper.isSame(p, resolvedCaller, utentiDocs));
      if (!eraGiaRifiutato) {
        currentRifiutati.add(resolvedCaller);
      }

      await DbService.instance.eventiCollection.update(
        selector,
        modify
          .set('invitati', currentInv)
          .set('partecipanti', currentPart)
          .set('rifiutati', currentRifiutati),
      );

      // Rimuovi tutte le notifiche di questo evento per l'utente che ha rifiutato
      try {
        final allNots = await DbService.instance.notificheCollection.find().toList();
        for (final n in allNots) {
          if (n['_id'] is! ObjectId) continue;
          final nDest = (n['destinatario'] ?? '').toString().trim();
          if (!NicknameHelper.isSame(nDest, resolvedCaller, utentiDocs)) continue;
          final nEvId = (n['eventoId'] ?? '').toString().trim().toLowerCase();
          final bool sameEv = nEvId.isNotEmpty &&
              (nEvId == eventoId.toLowerCase() ||
                  nEvId == canonicalEvId.toLowerCase() ||
                  (evTitolo.isNotEmpty && nEvId == evTitolo.toLowerCase()));
          if (sameEv) {
            await DbService.instance.notificheCollection.remove(where.id(n['_id'] as ObjectId));
          }
        }
      } catch (_) {}

      // Notifica all'organizzatore (in-app + push) del rifiuto invito
      if (!eraGiaRifiutato && resolvedCreator.isNotEmpty) {
        final notifTitle = '❌ Invito Rifiutato: $evTitolo';
        final notifMsg = '@$resolvedCaller ha rifiutato l\'invito all\'evento "$evTitolo".';
        try {
          await DbService.instance.notificheCollection.insertOne({
            'mittente': resolvedCaller,
            'destinatario': resolvedCreator,
            'titolo': notifTitle,
            'messaggio': notifMsg,
            'eventoId': canonicalEvId,
            'eventoTitolo': evTitolo,
            'tipo': 'risposta_invito',
            'stato': 'consegnato',
            'letto': false,
            'data': now.toIso8601String(),
          });
          unawaited(
            FcmService.instance.inviaPushAUtenti(
              [resolvedCreator],
              titolo: notifTitle,
              messaggio: notifMsg,
              data: {
                'tipo': 'risposta_invito',
                'eventoId': canonicalEvId,
              },
            ),
          );
        } catch (_) {}
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'message': 'Hai rifiutato l\'invito a "$evTitolo".',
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

  // POST /api/eventi/esci
  /// Permette a un partecipante confermato (MA NON all'organizzatore) di uscire dall'evento.
  /// Regola Anti-Furbetto: se l'evento è già IN CORSO e tutti i partecipanti sono usciti lasciando
  /// soltanto l'organizzatore (1 partecipante rimasto), l'evento si interrompe/annulla automaticamente
  /// senza assegnare vittorie, trofei o FantaSpicci.
  Future<Response> esciEvento(Request request) async {
    try {
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? '';
      final body = await request.readAsString();
      final data = body.isNotEmpty ? (jsonDecode(body) as Map<String, dynamic>) : <String, dynamic>{};
      final String eventoId = (data['eventoId'] ?? '').toString().trim();
      final String callerRaw = verifiedCaller.isNotEmpty
          ? verifiedCaller
          : (data['utente'] ?? '').toString().trim();

      if (eventoId.isEmpty || callerRaw.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID Evento ed Utente sono obbligatori.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      ObjectId? objId;
      try {
        objId = ObjectId.fromHexString(eventoId);
      } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('nome', eventoId);
      final doc = await DbService.instance.eventiCollection.findOne(selector);

      if (doc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato nel database.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final utentiDocs = await UtenteController.getCachedUtentiDocs();
      final String resolvedCaller = NicknameHelper.resolve(callerRaw, utentiDocs);
      final String rawCreator = (doc['propostoDa'] ?? doc['creatore'] ?? '').toString().trim();
      final String resolvedCreator = NicknameHelper.resolve(rawCreator, utentiDocs);
      final String titolo = (doc['titolo'] ?? doc['nome'] ?? 'Evento').toString().trim();

      if (NicknameHelper.isSame(resolvedCreator, resolvedCaller, utentiDocs)) {
        return Response.forbidden(
          jsonEncode({
            'error': 'Sei l\'organizzatore dell\'evento! Non puoi uscire, ma puoi eliminarlo se necessario.',
          }),
          headers: {'content-type': 'application/json'},
        );
      }

      final now = ItalianTime.now();
      final String rawStato = (doc['stato'] ?? 'in_programma').toString().trim().toLowerCase();
      final DateTime? dtStart = DateTime.tryParse((doc['data'] ?? '').toString());
      final DateTime? dtEnd = DateTime.tryParse((doc['dataFine'] ?? '').toString());

      if (rawStato == 'annullato') {
        return Response.badRequest(
          body: jsonEncode({'error': 'Questo evento è già stato annullato.'}),
          headers: {'content-type': 'application/json'},
        );
      }
      if (rawStato == 'concluso' || (dtEnd != null && now.isAfter(dtEnd))) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Non puoi uscire da un evento già concluso!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final List<String> currentPart = (doc['partecipanti'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          <String>[];

      final bool eraPartecipante = currentPart.any(
        (p) => NicknameHelper.isSame(p, resolvedCaller, utentiDocs),
      );
      if (!eraPartecipante) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Non risulti tra i partecipanti confermati di questo evento.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final List<String> updatedPart = currentPart
          .where((p) => !NicknameHelper.isSame(p, resolvedCaller, utentiDocs))
          .toList();
      if (resolvedCreator.isNotEmpty &&
          !updatedPart.any((p) => NicknameHelper.isSame(p, resolvedCreator, utentiDocs))) {
        updatedPart.insert(0, resolvedCreator);
      }

      final List<String> currentInv = (doc['invitati'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty && !NicknameHelper.isSame(s, resolvedCaller, utentiDocs))
              .toList() ??
          <String>[];

      final List<String> currentRif = (doc['rifiutati'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList() ??
          <String>[];
      if (!currentRif.any((r) => NicknameHelper.isSame(r, resolvedCaller, utentiDocs))) {
        currentRif.add(resolvedCaller);
      }

      final bool isEventoGiaIniziato =
          rawStato == 'in_corso' || (dtStart != null && now.isAfter(dtStart));
      final bool restaSoloOrganizzatore = !updatedPart.any(
        (p) => !NicknameHelper.isSame(p, resolvedCreator, utentiDocs),
      );

      // Regola Anti-Furbetto: se l'evento era già in corso e sono usciti tutti tranne l'organizzatore,
      // l'evento non può continuare con 1 sola persona e viene interrotto/annullato immediatamente!
      final bool eventoInterrottoPerUscitaTutti = isEventoGiaIniziato && restaSoloOrganizzatore;

      var mod = modify
          .set('partecipanti', updatedPart)
          .set('invitati', currentInv)
          .set('rifiutati', currentRif);

      if (eventoInterrottoPerUscitaTutti) {
        mod = mod.set('stato', 'annullato');
      }

      await DbService.instance.eventiCollection.update(selector, mod);

      final String canonicalEvId = objId != null ? objId.oid : eventoId;

      // Costruisci la lista unica di tutti i partecipanti confermati rimasti (organizzatore + altri giocatori)
      final List<String> destinatariRimasti = [];
      for (final p in updatedPart) {
        final resolvedP = NicknameHelper.resolve(p, utentiDocs).trim();
        if (resolvedP.isEmpty) continue;
        if (NicknameHelper.isSame(resolvedP, resolvedCaller, utentiDocs)) continue;
        if (!destinatariRimasti.any((x) => NicknameHelper.isSame(x, resolvedP, utentiDocs))) {
          destinatariRimasti.add(resolvedP);
        }
      }

      if (destinatariRimasti.isNotEmpty) {
        final List<String> altriPartecipanti = destinatariRimasti
            .where((d) => !NicknameHelper.isSame(d, resolvedCreator, utentiDocs))
            .toList();

        // 1. Notifica all'organizzatore
        if (resolvedCreator.isNotEmpty) {
          final String creatorTitle = eventoInterrottoPerUscitaTutti
              ? '🚫 Evento Interrotto: Rimasto Solo Tu'
              : '🚪 Uscita dall\'Evento: $titolo';
          final String creatorMsg = eventoInterrottoPerUscitaTutti
              ? '@$resolvedCaller ha lasciato "$titolo". Essendo usciti tutti gli altri partecipanti, l\'evento non può proseguire ed è stato interrotto.'
              : '@$resolvedCaller è uscito dall\'evento "$titolo".';
          final String creatorTipo =
              eventoInterrottoPerUscitaTutti ? 'evento_annullato' : 'info_evento';

          try {
            await DbService.instance.notificheCollection.insertOne({
              'destinatario': resolvedCreator,
              'mittente': resolvedCaller,
              'titolo': creatorTitle,
              'messaggio': creatorMsg,
              'tipo': creatorTipo,
              'eventoId': canonicalEvId,
              'eventoTitolo': titolo,
              'stato': 'consegnato',
              'letto': false,
              'data': now.toIso8601String(),
            });
            unawaited(
              FcmService.instance.inviaPushAUtenti(
                [resolvedCreator],
                titolo: creatorTitle,
                messaggio: creatorMsg,
                data: {
                  'tipo': creatorTipo,
                  'eventoId': canonicalEvId,
                },
              ),
            );
          } catch (_) {}
        }

        // 2. Notifica anche a tutti gli altri partecipanti confermati rimasti nell'evento
        if (altriPartecipanti.isNotEmpty) {
          final String otherTitle = '🚪 Uscita dall\'Evento: $titolo';
          final String otherMsg = '@$resolvedCaller è uscito dall\'evento "$titolo".';
          try {
            for (final dest in altriPartecipanti) {
              await DbService.instance.notificheCollection.insertOne({
                'destinatario': dest,
                'mittente': resolvedCaller,
                'titolo': otherTitle,
                'messaggio': otherMsg,
                'tipo': 'info_evento',
                'eventoId': canonicalEvId,
                'eventoTitolo': titolo,
                'stato': 'consegnato',
                'letto': false,
                'data': now.toIso8601String(),
              });
            }
            unawaited(
              FcmService.instance.inviaPushAUtenti(
                altriPartecipanti,
                titolo: otherTitle,
                messaggio: otherMsg,
                data: {
                  'tipo': 'info_evento',
                  'eventoId': canonicalEvId,
                },
              ),
            );
          } catch (_) {}
        }
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'eventoAnnullato': eventoInterrottoPerUscitaTutti,
          'partecipantiRimasti': updatedPart.length,
          'message': eventoInterrottoPerUscitaTutti
              ? 'Sei uscito da "$titolo". Essendo rimasto solo l\'organizzatore, l\'evento è stato interrotto automaticamente.'
              : 'Sei uscito correttamente dall\'evento "$titolo".',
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

  // POST /api/eventi/elimina
  Future<Response> eliminaEvento(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final eventoId = data['eventoId']?.toString() ?? '';
      final utente = data['utente']?.toString() ?? '';

      if (eventoId.isEmpty || utente.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'ID Evento ed Utente sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      ObjectId? objId;
      try { objId = ObjectId.fromHexString(eventoId); } catch (_) {}
      final selector = objId != null ? where.id(objId) : where.eq('nome', eventoId);
      final doc = await DbService.instance.eventiCollection.findOne(selector);

      if (doc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato nel database'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final utentiDocs = await UtenteController.getCachedUtentiDocs();
      final creatoreDoc = (doc['propostoDa'] ?? doc['creatore'] ?? '').toString().trim();
      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request) ?? utente;
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final isAllowed = creatoreDoc.isEmpty ||
          NicknameHelper.isSame(creatoreDoc, verifiedCaller, utentiDocs) ||
          isAdmin;

      if (!isAllowed) {
        return Response.forbidden(
          jsonEncode({'error': 'Solo il creatore dell\'evento può eliminarlo!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      await DbService.instance.eventiCollection.remove(selector);
      await DbService.instance.notificheCollection.remove(where.eq('eventoId', eventoId));
      await DbService.instance.bonusMalusCollection.remove(where.eq('eventoId', eventoId));
      await DbService.instance.fotoEventoCollection.remove(where.eq('eventoId', eventoId));
      if (objId != null) {
        await DbService.instance.fotoEventoCollection.remove(where.eq('eventoId', objId.oid));
      }

      return Response.ok(
        jsonEncode({'message': 'Evento eliminato con successo dal database'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/eventi/invita
  Future<Response> invitaAmici(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final eventoId = (data['eventoId'] ?? '').toString().trim();
      final rawNuovi = (data['nuoviInvitati'] ?? data['invitati']) as List<dynamic>? ?? [];
      final nuoviInvitati = rawNuovi.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();

      if (eventoId.isEmpty || nuoviInvitati.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'eventoId e nuoviInvitati sono obbligatori'}),
          headers: {'content-type': 'application/json'},
        );
      }

      ObjectId? objId;
      try { objId = ObjectId.fromHexString(eventoId); } catch (_) {}
      final evSelector = objId != null ? where.id(objId) : where.eq('_id', eventoId);
      final evDoc = await DbService.instance.eventiCollection.findOne(evSelector);

      if (evDoc == null) {
        return Response.notFound(
          jsonEncode({'error': 'Evento non trovato nel database.'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final stato = (evDoc['stato'] ?? 'in_programma').toString().toLowerCase();
      final dateStr = evDoc['data']?.toString() ?? '';
      final dtStart = DateTime.tryParse(dateStr);
      final now = ItalianTime.now();

      if (stato == 'concluso' || stato == 'in_corso' || (dtStart != null && now.isAfter(dtStart))) {
        return Response.badRequest(
          body: jsonEncode({'error': 'Non è più possibile invitare amici: l\'evento è già in corso o concluso!'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final utentiDocs = await UtenteController.getCachedUtentiDocs();
      final rawCreatore = (evDoc['propostoDa'] ?? evDoc['creatore'] ?? data['utente'] ?? 'Cloud').toString().trim();
      final creatore = NicknameHelper.resolve(rawCreatore, utentiDocs);
      final evTitolo = (evDoc['titolo'] ?? evDoc['nome'] ?? 'Evento').toString();

      final List<dynamic> currentInvitati = List.from(evDoc['invitati'] ?? []);
      final List<dynamic> currentPartecipanti = List.from(evDoc['partecipanti'] ?? []);
      final List<dynamic> currentRifiutati = List.from(evDoc['rifiutati'] ?? []);

      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      if (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty) {
        final isMemberOrCreator = NicknameHelper.isSame(creatore, verifiedCaller, utentiDocs) ||
            currentPartecipanti.any((p) => NicknameHelper.isSame(p.toString(), verifiedCaller, utentiDocs));
        if (!isMemberOrCreator) {
          return Response.forbidden(
            jsonEncode({'error': 'Solo i partecipanti confermati possono invitare amici a questo evento.'}),
            headers: {'content-type': 'application/json'},
          );
        }
      }

      final List<String> aggiuntiEffettivi = [];
      for (var amico in nuoviInvitati) {
        final resolvedAmico = NicknameHelper.resolve(amico, utentiDocs);
        final giaPart = currentPartecipanti.any((p) => NicknameHelper.isSame(p.toString(), resolvedAmico, utentiDocs));
        final giaInv = currentInvitati.any((i) => NicknameHelper.isSame(i.toString(), resolvedAmico, utentiDocs));
        final giaRifiutato = currentRifiutati.any((r) => NicknameHelper.isSame(r.toString(), resolvedAmico, utentiDocs));

        if (!giaPart && !giaInv && !giaRifiutato && !NicknameHelper.isSame(resolvedAmico, creatore, utentiDocs)) {
          currentInvitati.add(resolvedAmico);
          aggiuntiEffettivi.add(resolvedAmico);
        }
      }

      if (aggiuntiEffettivi.isNotEmpty) {
        await DbService.instance.eventiCollection.update(
          evSelector,
          modify.set('invitati', currentInvitati),
        );

        for (var amico in aggiuntiEffettivi) {
          await DbService.instance.notificheCollection.insertOne({
            'mittente': creatore,
            'destinatario': amico,
            'titolo': 'Invito ad Evento: $evTitolo',
            'messaggio': '$creatore ti ha invitato a partecipare all\'evento "$evTitolo"!',
            'eventoId': eventoId,
            'tipo': 'invito',
            'stato': 'in_attesa',
            'letto': false,
            'data': now.toIso8601String(),
          });
        }
        unawaited(
          FcmService.instance.inviaPushAUtenti(
            aggiuntiEffettivi,
            titolo: '🎉 Invito ad Evento: $evTitolo',
            messaggio: '$creatore ti ha invitato a partecipare all\'evento "$evTitolo"!',
            data: {
              'tipo': 'invito',
              'eventoId': eventoId,
            },
          ),
        );
      }

      return Response.ok(
        jsonEncode({
          'success': true,
          'aggiuntiEffettivi': aggiuntiEffettivi,
          'invitati': currentInvitati,
          'eventoTitolo': evTitolo,
          'creatore': creatore,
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

  // POST /api/eventi/copertina
  Future<Response> aggiornaCopertina(Request request) async {
    try {
      final body = await request.readAsString();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final eventoId = (data['eventoId'] ?? '').toString().trim();
      final copertinaUrl = (data['copertinaUrl'] ?? '').toString().trim();

      if (eventoId.isEmpty) {
        return Response.badRequest(
          body: jsonEncode({'error': 'eventoId obbligatorio'}),
          headers: {'content-type': 'application/json'},
        );
      }

      final verifiedCaller = AuthTokenHelper.getVerifiedNickname(request);
      final isAdmin = AuthTokenHelper.isAdminRequest(request);
      final utentiDocs = await UtenteController.getCachedUtentiDocs();
      final evDocs = await DbService.instance.eventiCollection.find().toList();
      final target = eventoId.toLowerCase();
      for (var doc in evDocs) {
        final dId = (doc['_id'] is ObjectId ? (doc['_id'] as ObjectId).oid : doc['_id']?.toString() ?? '').trim().toLowerCase();
        final dTit = (doc['titolo'] ?? doc['nome'] ?? '').toString().trim().toLowerCase();
        if (dId == target || dTit == target) {
          if (!isAdmin && verifiedCaller != null && verifiedCaller.isNotEmpty) {
            final evCreator = (doc['propostoDa'] ?? doc['creatore'] ?? '').toString().trim();
            final evParts = List.from(doc['partecipanti'] ?? []);
            final isAllowed = NicknameHelper.isSame(evCreator, verifiedCaller, utentiDocs) ||
                evParts.any((p) => NicknameHelper.isSame(p.toString(), verifiedCaller, utentiDocs));
            if (!isAllowed) {
              return Response.forbidden(
                jsonEncode({'error': 'Non sei autorizzato a modificare la copertina di questo evento.'}),
                headers: {'content-type': 'application/json'},
              );
            }
          }
          await DbService.instance.eventiCollection.update(
            where.id(doc['_id'] as ObjectId),
            modify.set('copertinaUrl', copertinaUrl),
          );
          break;
        }
      }

      return Response.ok(
        jsonEncode({'success': true, 'message': 'Copertina evento aggiornata'}),
        headers: {'content-type': 'application/json'},
      );
    } catch (e) {
      return Response.internalServerError(
        body: jsonEncode({'error': e.toString()}),
        headers: {'content-type': 'application/json'},
      );
    }
  }

  // POST /api/eventi/riconcilia
  Future<Response> riconciliaEventiETitoli(Request request) async {
    try {
      final now = ItalianTime.now();
      final evDocs = await DbService.instance.eventiCollection.find().toList();
      final uDocs = await UtenteController.getCachedUtentiDocs(forceRefresh: true);
      final bmList = await DbService.instance.bonusMalusCollection.find().toList();

      bool userDocsModified = false;
      final Map<String, int> reMalusTotali = {};
      final Map<String, int> avvocatoTotali = {};
      final Map<String, int> fantasmaTotali = {};
      final Map<String, int> sbirroTotali = {};
      final Map<String, int> giustiziereTotali = {};

      for (var ev in evDocs) {
        final evId = ev['_id'] is ObjectId ? (ev['_id'] as ObjectId).oid : (ev['_id']?.toString() ?? '');
        final evTitolo = (ev['titolo'] ?? ev['nome'] ?? 'Evento Fanta').toString().trim();
        final dtEndStr = ev['dataFine']?.toString() ?? ev['data']?.toString() ?? now.toIso8601String();
        final dtEnd = DateTime.tryParse(dtEndStr) ?? now;
        final bool isConcluso = ev['stato'] != 'annullato' && (now.isAfter(dtEnd) || ev['stato'] == 'concluso');
        if (!isConcluso || ev['stato'] == 'annullato') continue;

        final partecipanti = (ev['partecipanti'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
        final dateStr = '${dtEnd.day.toString().padLeft(2, '0')}/${dtEnd.month.toString().padLeft(2, '0')}/${dtEnd.year}';
        final partBadge = '🎉 Partecipato a "$evTitolo" ($dateStr)';

        String? vincitoreNick = ev['titoliVincitori']?['campione']?.toString();
        int maxPoints = (ev['titoliVincitori']?['campionePunti'] as num?)?.toInt() ?? 0;

        if (vincitoreNick == null || vincitoreNick.isEmpty) {
          final evBm = bmList.where((b) {
            final bEvId = (b['eventoId'] ?? '').toString().trim().toLowerCase();
            return bEvId == evId.toLowerCase() || bEvId == evTitolo.toLowerCase();
          }).toList();

          final Map<String, int> punteggi = {for (var p in partecipanti) p: 0};
          for (var bm in evBm) {
            final bool approvato = bm['approvato'] == true || bm['stato'] == 'approvato';
            if (!approvato) continue;
            final ass = (bm['assegnatoA'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
            final pt = (bm['punti'] as num?)?.toInt() ?? 0;
            for (var u in ass) {
              punteggi[u] = (punteggi[u] ?? 0) + pt;
            }
          }
          if (punteggi.isNotEmpty) {
            final sorted = punteggi.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
            vincitoreNick = sorted.first.key;
            maxPoints = sorted.first.value;
          }
        }

        if (vincitoreNick != null && vincitoreNick.isNotEmpty) {
          final resolvedWinner = NicknameHelper.resolve(vincitoreNick, uDocs);
          final badgeMap = {
            'titolo': '🏆 Vincitore Evento',
            'evento': evTitolo,
            'punti': maxPoints,
            'data': dtEnd.toIso8601String(),
          };

          for (var uDoc in uDocs) {
            final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
            if (NicknameHelper.isSame(uNick, resolvedWinner, uDocs)) {
              final List<dynamic> currentBadgeVincitore = List.from(uDoc['badgeVincitore'] ?? []);
              final bool giaAssegnato = currentBadgeVincitore.any((b) => b is Map && b['evento'] == evTitolo);
              if (!giaAssegnato) {
                currentBadgeVincitore.add(badgeMap);
                uDoc['badgeVincitore'] = currentBadgeVincitore;

                final List<dynamic> currentStorico = List.from(uDoc['storicoVoti'] ?? []);
                final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
                final logVoce = '[${now.toIso8601String().substring(0, 10)} $timeStr] 🏆 Vincitore dell\'evento "$evTitolo" ($maxPoints PT)';
                if (!currentStorico.any((s) => s.toString().contains('Vincitore dell\'evento "$evTitolo"'))) {
                  currentStorico.insert(0, logVoce);
                  uDoc['storicoVoti'] = currentStorico;
                }

                await DbService.instance.utentiCollection.update(
                  where.id(uDoc['_id'] as ObjectId),
                  modify.set('badgeVincitore', currentBadgeVincitore).set('storicoVoti', uDoc['storicoVoti']),
                );
                userDocsModified = true;
              }
            }
          }
        }

        for (var part in partecipanti) {
          for (var uDoc in uDocs) {
            final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
            if (NicknameHelper.isSame(uNick, part, uDocs)) {
              final List<dynamic> currentBadgeList = List.from(uDoc['badgeList'] ?? []);
              if (!currentBadgeList.any((b) => b.toString().contains(evTitolo))) {
                currentBadgeList.add(partBadge);
                uDoc['badgeList'] = currentBadgeList;
                await DbService.instance.utentiCollection.update(
                  where.id(uDoc['_id'] as ObjectId),
                  modify.set('badgeList', currentBadgeList),
                );
                userDocsModified = true;
              }
            }
          }
        }

        final titoli = ev['titoliVincitori'] as Map<String, dynamic>?;
        if (titoli != null) {
          final rm = titoli['reMalus']?.toString();
          if (rm != null && rm.isNotEmpty) {
            final resolved = NicknameHelper.resolve(rm, uDocs);
            reMalusTotali[resolved] = (reMalusTotali[resolved] ?? 0) + 1;
          }
          final avv = (titoli['avvocato'] ?? titoli['giudice'])?.toString();
          if (avv != null && avv.isNotEmpty) {
            final resolved = NicknameHelper.resolve(avv, uDocs);
            avvocatoTotali[resolved] = (avvocatoTotali[resolved] ?? 0) + 1;
          }
          final fts = titoli['fantasma']?.toString();
          if (fts != null && fts.isNotEmpty) {
            final resolved = NicknameHelper.resolve(fts, uDocs);
            fantasmaTotali[resolved] = (fantasmaTotali[resolved] ?? 0) + 1;
          }
          final sb = titoli['sbirro']?.toString();
          if (sb != null && sb.isNotEmpty) {
            final resolved = NicknameHelper.resolve(sb, uDocs);
            sbirroTotali[resolved] = (sbirroTotali[resolved] ?? 0) + 1;
          }
          final gst = titoli['giustiziere']?.toString();
          if (gst != null && gst.isNotEmpty) {
            final resolved = NicknameHelper.resolve(gst, uDocs);
            giustiziereTotali[resolved] = (giustiziereTotali[resolved] ?? 0) + 1;
          }
        }
      }

      for (var uDoc in uDocs) {
        final uId = uDoc['_id'] as ObjectId;
        final uNick = (uDoc['nickname'] ?? uDoc['username'] ?? uDoc['nome'] ?? '').toString();
        var mod = modify;
        bool shouldUpdate = false;

        void checkAndUpdateTitle(String field, Map<String, int> map) {
          int count = 0;
          for (var entry in map.entries) {
            if (NicknameHelper.isSame(uNick, entry.key, uDocs)) {
              count += entry.value;
            }
          }
          final curVal = (uDoc[field] as num?)?.toInt() ?? 0;
          if (count > curVal) {
            mod = mod.set(field, count);
            shouldUpdate = true;
          }
        }

        checkAndUpdateTitle('countReMalus', reMalusTotali);
        checkAndUpdateTitle('countGiudice', avvocatoTotali);
        checkAndUpdateTitle('countAvvocato', avvocatoTotali);
        checkAndUpdateTitle('countFantasma', fantasmaTotali);
        checkAndUpdateTitle('countSbirro', sbirroTotali);
        checkAndUpdateTitle('countGiustiziere', giustiziereTotali);

        if (shouldUpdate) {
          await DbService.instance.utentiCollection.update(where.id(uId), mod);
          userDocsModified = true;
        }
      }

      if (userDocsModified) {
        UtenteController.invalidateCache();
      }

      return Response.ok(
        jsonEncode({'success': true, 'modified': userDocsModified}),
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
