import 'dart:async';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import '../models/evento.dart';
import '../models/utente.dart';
import '../models/votazione.dart';
import '../models/bonus_malus.dart';
import '../models/richiesta_var.dart';
import '../services/api_service.dart';
import 'base_view_model.dart';

class EventTitles {
  final String? campioneNick;
  final int campionePts;
  final String? reMalusNick;
  final int maxMalusVal;
  final String? giudiceNick; // L'Avvocato
  final int maxAttivita;
  final String? fantasmaNick;
  final int minAzioni;
  final String? sbirroNick;
  final int maxSbirroVal;
  final String? giustiziereNick;
  final int maxGiustiziereVal;

  const EventTitles({
    this.campioneNick,
    this.campionePts = 0,
    this.reMalusNick,
    this.maxMalusVal = 0,
    this.giudiceNick,
    this.maxAttivita = 0,
    this.fantasmaNick,
    this.minAzioni = 0,
    this.sbirroNick,
    this.maxSbirroVal = 0,
    this.giustiziereNick,
    this.maxGiustiziereVal = 0,
  });
}

class EventDetailViewModel extends BaseViewModel {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();

  Evento _evento;
  final List<Votazione> _votazioniEvento = [];
  List<BonusMalus> _allBonusMalus = [];
  List<RichiestaVar> _richiesteVarEvento = [];
  Set<String> _invitatiInSospeso = {};
  Set<String> _invitatiRifiutati = {};
  final Set<String> _richiesteAmiciziaInviateSessione = {};
  List<String> _partecipantiConfermati = [];
  Timer? _liveLeaderboardTimer;
  Timer? _startTransitionTimer;
  bool _isSyncing = false;

  EventDetailViewModel(this._evento) {
    _prepopolaDatiImmediati();
  }

  void _prepopolaDatiImmediati() {
    final creatoreNick = creatore;
    final List<String> confermati = [creatoreNick];
    for (var p in _evento.partecipanti) {
      if (!confermati.any((c) => _apiService.isSamePerson(c, p))) {
        confermati.add(p);
      }
    }
    _partecipantiConfermati = confermati;

    final Set<String> rifiutatiSet = {};
    for (var rif in _evento.rifiutati) {
      final cleanRif = rif.trim();
      if (cleanRif.isNotEmpty &&
          !confermati.any((c) => _apiService.isSamePerson(c, cleanRif))) {
        rifiutatiSet.add(cleanRif);
      }
    }
    _invitatiRifiutati = rifiutatiSet;

    final Set<String> inSospeso = {};
    for (var inv in _evento.invitati) {
      final cleanInv = inv.trim();
      if (cleanInv.isNotEmpty &&
          !confermati.any((c) => _apiService.isSamePerson(c, cleanInv)) &&
          !rifiutatiSet.any((r) => _apiService.isSamePerson(r, cleanInv))) {
        inSospeso.add(cleanInv);
      }
    }
    _invitatiInSospeso = inSospeso;

    // Popola immediatamente sia i bonus/malus sia le sentenze F.E.A.R. dalla memoria locale di ApiService
    // così la targhetta "ASSEGNATO TRAMITE F.E.A.R." e il blocco storno sono attivi a millisecondo zero!
    final cachedBm = _apiService.bonusMalusList;
    if (cachedBm.isNotEmpty) {
      _allBonusMalus = List.from(cachedBm);
    }
    final cachedVars = _apiService.getCachedRichiesteVarEvento(_evento.id);
    if (cachedVars.isNotEmpty) {
      _richiesteVarEvento = List.from(cachedVars);
    }
  }

  // Getters
  Evento get evento => _evento;
  bool get isSyncing => _isSyncing;
  List<Votazione> get votazioniEvento => List.unmodifiable(_votazioniEvento);
  List<BonusMalus> get allBonusMalus => List.unmodifiable(_allBonusMalus);
  List<RichiestaVar> get richiesteVarEvento => List.unmodifiable(_richiesteVarEvento);
  Set<String> get invitatiInSospeso => Set.unmodifiable(_invitatiInSospeso);
  Set<String> get invitatiRifiutati => Set.unmodifiable(_invitatiRifiutati);
  List<String> get partecipantiConfermati => List.unmodifiable(_partecipantiConfermati);

  Utente? get currentUser => _apiService.currentUser;
  String get currentUserNick {
    final u = _apiService.currentUser;
    if (u == null) return 'Cloud';
    final nick = u.nickname.isNotEmpty ? u.nickname : (u.nome.isNotEmpty ? u.nome : 'Cloud');
    return _apiService.resolveNickname(nick);
  }
  String get creatore => _evento.propostoDa.isNotEmpty ? _apiService.resolveNickname(_evento.propostoDa) : 'Cloud';
  bool get isCreatore {
    return _apiService.isSamePerson(creatore, currentUserNick) ||
        _apiService.isSamePerson(creatore, _apiService.currentUser?.nome);
  }
  bool get isAnnullato => _evento.isAnnullato;
  bool get isInCorso => _evento.isInCorso;
  bool get isConcluso => _evento.isConcluso;
  bool get giaPartecipa {
    final curId = _apiService.currentUser?.id.trim().toLowerCase() ?? '';
    return _partecipantiConfermati.any((p) {
      if (curId.isNotEmpty && p.trim().toLowerCase() == curId) return true;
      return _apiService.isSamePerson(p, currentUserNick) ||
             _apiService.isSamePerson(p, _apiService.currentUser?.nome);
    });
  }

  bool get isInvitatoInSospeso {
    if (giaPartecipa || isCreatore) return false;
    final curId = _apiService.currentUser?.id.trim().toLowerCase() ?? '';
    return _invitatiInSospeso.any((i) {
      if (curId.isNotEmpty && i.trim().toLowerCase() == curId) return true;
      return _apiService.isSamePerson(i, currentUserNick) ||
          _apiService.isSamePerson(i, _apiService.currentUser?.nome);
    });
  }

  int get totalePartecipanti => _partecipantiConfermati.length;
  // Formula maggioranza assoluta: (N / 2).floor() + 1
  int get quorumCalcolato => totalePartecipanti <= 0 ? 1 : (totalePartecipanti / 2).floor() + 1;

  void inizializza() {
    calcolaCoerenzaInvitiEVotazioni();
    _aggiornaStatoTimerClassificaLive();
  }

  /// Attiva la sincronizzazione automatica della classifica SOLO quando l'evento è IN CORSO
  /// (nessun polling periodico quando l'evento è in programma o concluso!)
  void _aggiornaStatoTimerClassificaLive() {
    _startTransitionTimer?.cancel();
    _startTransitionTimer = null;

    if (_evento.isConcluso || _evento.isAnnullato) {
      _liveLeaderboardTimer?.cancel();
      _liveLeaderboardTimer = null;
      return;
    }

    if (_evento.isInCorso) {
      if (_liveLeaderboardTimer == null || !_liveLeaderboardTimer!.isActive) {
        _liveLeaderboardTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
          await calcolaCoerenzaInvitiEVotazioni();
          if (_evento.isConcluso || _evento.isAnnullato) {
            _liveLeaderboardTimer?.cancel();
            _liveLeaderboardTimer = null;
          }
        });
      }
    } else {
      // Evento ancora in programma: tieni spento il polling periodico e programma un singolo wakeup all'ora di inizio
      _liveLeaderboardTimer?.cancel();
      _liveLeaderboardTimer = null;
      final waitDur = _evento.data.difference(DateTime.now());
      if (!waitDur.isNegative && waitDur.inHours < 48) {
        _startTransitionTimer = Timer(waitDur + const Duration(seconds: 1), () async {
          await calcolaCoerenzaInvitiEVotazioni();
          _aggiornaStatoTimerClassificaLive();
        });
      }
    }
  }

  Future<void> calcolaCoerenzaInvitiEVotazioni() async {
    if (_isSyncing) return;
    _isSyncing = true;
    notifyListeners();
    try {
      // Esegue in PARALLELO tutte le chiamate di sincronizzazione (eventi, bonus/malus, utenti e richieste F.E.A.R.)
      // così _allBonusMalus e _richiesteVarEvento si aggiornano insieme senza mai creare finestre temporali disallineate!
      final results = await Future.wait<dynamic>([
        _apiService.getEventi().catchError((_) => <Evento>[]),
        _apiService.getBonusMalusList().catchError((_) => <BonusMalus>[]),
        _apiService.getUtenti().catchError((_) => <Utente>[]),
        _apiService.getRichiesteVarEvento(_evento.id).catchError((_) => <RichiestaVar>[]),
      ]);

      final updatedEvents = results[0] is List<Evento> ? results[0] as List<Evento> : const <Evento>[];
      for (final ev in updatedEvents) {
        if (ev.id.trim().isNotEmpty && ev.id.trim().toLowerCase() == _evento.id.trim().toLowerCase()) {
          _evento = ev;
          break;
        }
      }

      final creatoreNick = creatore;
      final List<String> confermati = [creatoreNick];
      final Set<String> inSospeso = {};
      final Set<String> rifiutatiSet = {};

      for (var p in _evento.partecipanti) {
        if (!confermati.any((c) => _apiService.isSamePerson(c, p))) {
          confermati.add(p);
        }
      }

      for (var rif in _evento.rifiutati) {
        final cleanRif = rif.trim();
        if (cleanRif.isNotEmpty &&
            !confermati.any((c) => _apiService.isSamePerson(c, cleanRif))) {
          rifiutatiSet.add(cleanRif);
        }
      }

      for (var inv in _evento.invitati) {
        final cleanInv = inv.trim();
        if (cleanInv.isNotEmpty &&
            !confermati.any((c) => _apiService.isSamePerson(c, cleanInv)) &&
            !rifiutatiSet.any((r) => _apiService.isSamePerson(r, cleanInv))) {
          inSospeso.add(cleanInv);
        }
      }

      final List<BonusMalus> bmList = results[1] is List<BonusMalus> ? results[1] as List<BonusMalus> : <BonusMalus>[];
      final List<RichiestaVar> varReqs = results[3] is List<RichiestaVar> ? results[3] as List<RichiestaVar> : <RichiestaVar>[];

      for (var bm in bmList) {
        final isSameEv = ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.id) ||
            ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.titolo);
        if (isSameEv) {
          for (var u in bm.assegnatoA) {
            if (u.trim().isNotEmpty && !confermati.any((c) => _apiService.isSamePerson(c, u))) {
              confermati.add(u.trim());
              inSospeso.removeWhere((i) => _apiService.isSamePerson(i, u));
              rifiutatiSet.removeWhere((r) => _apiService.isSamePerson(r, u));
            }
          }
        }
      }

      if (varReqs.isNotEmpty || _richiesteVarEvento.isEmpty) {
        _richiesteVarEvento = varReqs;
      }
      _partecipantiConfermati = confermati;
      _invitatiInSospeso = inSospeso;
      _invitatiRifiutati = rifiutatiSet;
      if (bmList.isNotEmpty) {
        _allBonusMalus = bmList;
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  List<MapEntry<String, int>> getSortedLeaderboardEntries() {
    final Map<String, int> puntiPerPartecipante = {};
    for (var p in _partecipantiConfermati) {
      puntiPerPartecipante[p] = 0;
    }

    for (var bm in _allBonusMalus) {
      final isSameEv = ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.id) ||
          ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.titolo);
      if (isSameEv || _allBonusMalus.length == 1) {
        for (var p in _partecipantiConfermati) {
          final count = bm.assegnatoA.where((u) => _apiService.isSamePerson(u, p)).length;
          if (count > 0) {
            puntiPerPartecipante[p] = (puntiPerPartecipante[p] ?? 0) + (bm.punti * count);
          }
        }
      }
    }

    return puntiPerPartecipante.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
  }

  EventTitles calcolaTitoli(List<MapEntry<String, int>> sortedEntries) {
    if (sortedEntries.isEmpty) return const EventTitles();

    final savedTitoli = _evento.titoliVincitori;

    String? campioneNick = sortedEntries.isNotEmpty ? sortedEntries.first.key : null;
    int campionePts = sortedEntries.isNotEmpty ? sortedEntries.first.value : 0;
    String? reMalusNick;
    int maxMalusVal = 0;
    String? giudiceNick;
    int maxAttivita = 0;
    String? fantasmaNick;
    int minAzioni = 0;
    String? sbirroNick;
    int maxSbirroVal = 0;
    String? giustiziereNick;
    int maxGiustiziereVal = 0;

    if (savedTitoli != null && savedTitoli.isNotEmpty) {
      if (savedTitoli['campione'] != null) {
        campioneNick = savedTitoli['campione'].toString();
        campionePts = (savedTitoli['campionePunti'] as num?)?.toInt() ?? campionePts;
      }
      reMalusNick = savedTitoli['reMalus']?.toString();
      maxMalusVal = (savedTitoli['reMalusPunti'] as num?)?.toInt() ?? 0;
      giudiceNick = savedTitoli['avvocato']?.toString();
      maxAttivita = (savedTitoli['avvocatoAzioni'] as num?)?.toInt() ?? 0;
      fantasmaNick = savedTitoli['fantasma']?.toString();
      minAzioni = (savedTitoli['fantasmaAzioni'] as num?)?.toInt() ?? 0;
      sbirroNick = savedTitoli['sbirro']?.toString();
      maxSbirroVal = (savedTitoli['sbirroDenunce'] as num?)?.toInt() ?? 0;
      giustiziereNick = savedTitoli['giustiziere']?.toString();
      maxGiustiziereVal = (savedTitoli['giustiziereApprovate'] as num?)?.toInt() ?? 0;
    } else {
      // 1. Campione: primo con punteggio maggiore (se >= 0)
      final campioneEntry = sortedEntries.first;
      campioneNick = campioneEntry.key;
      campionePts = campioneEntry.value;

      // 2. Re dei Malus: chi ha accumulato il maggior totale di punti malus negativi
      final Map<String, int> malusPunti = {};
      // 3. L'Avvocato: chi ha proposto o votato più volte
      final Map<String, int> attivitaUtenti = {};
      // 4. Per il Fantasma: totale azioni (ricevute + proposte + voti)
      final Map<String, int> azioniTotali = {};

      for (var p in _evento.partecipanti) {
        final pNorm = p.trim().toLowerCase();
        malusPunti[pNorm] = 0;
        attivitaUtenti[pNorm] = 0;
        azioniTotali[pNorm] = 0;
      }

      for (var bm in _allBonusMalus) {
        final isSameEv = bm.eventoId.trim().toLowerCase() == _evento.id.trim().toLowerCase() ||
            bm.eventoId.trim().toLowerCase() == _evento.titolo.trim().toLowerCase();
        if (!isSameEv && _allBonusMalus.length > 1) continue;

        // Escludi sanzioni d'ufficio del F.E.A.R. dalle proposte community
        final catUp = bm.categoria.toUpperCase();
        final bool isVarSanzione = catUp == 'VAR' ||
            catUp == 'FEAR' ||
            catUp == 'F.E.A.R.' ||
            bm.titolo.contains('Falsa Testimonianza') ||
            bm.descrizione.toLowerCase().contains('sanzione per denuncia');

        // Proposte da
        final prop = bm.propostoDa.trim().toLowerCase();
        if (!isVarSanzione && prop.isNotEmpty && attivitaUtenti.containsKey(prop)) {
          attivitaUtenti[prop] = (attivitaUtenti[prop] ?? 0) + 1;
          azioniTotali[prop] = (azioniTotali[prop] ?? 0) + 1;
        }

        // Assegnato a
        for (var u in bm.assegnatoA) {
          final uNorm = u.trim().toLowerCase();
          azioniTotali[uNorm] = (azioniTotali[uNorm] ?? 0) + 1;
          if (bm.punti < 0) {
            malusPunti[uNorm] = (malusPunti[uNorm] ?? 0) + bm.punti.abs();
          }
        }
      }

      for (var v in _votazioniEvento) {
        for (var u in v.votiUtenti.keys) {
          final uNorm = u.trim().toLowerCase();
          if (attivitaUtenti.containsKey(uNorm)) {
            attivitaUtenti[uNorm] = (attivitaUtenti[uNorm] ?? 0) + 1;
            azioniTotali[uNorm] = (azioniTotali[uNorm] ?? 0) + 1;
          }
        }
      }

      // Re dei Malus
      malusPunti.forEach((nickLower, tot) {
        if (tot > maxMalusVal) {
          maxMalusVal = tot;
          reMalusNick = _evento.partecipanti.firstWhere(
            (p) => p.trim().toLowerCase() == nickLower,
            orElse: () => nickLower,
          );
        }
      });

      // L'Avvocato
      attivitaUtenti.forEach((nickLower, count) {
        if (count > maxAttivita) {
          maxAttivita = count;
          giudiceNick = _evento.partecipanti.firstWhere(
            (p) => p.trim().toLowerCase() == nickLower,
            orElse: () => nickLower,
          );
        }
      });

      // Fantasma: chi ha fatto meno azioni in assoluto (escluso chi ha vinto come campione)
      minAzioni = 999999;
      if (_evento.partecipanti.length > 1) {
        for (var p in _evento.partecipanti) {
          final pLower = p.trim().toLowerCase();
          if (pLower == campioneNick.trim().toLowerCase()) continue;
          final azioni = azioniTotali[pLower] ?? 0;
          if (azioni < minAzioni) {
            minAzioni = azioni;
            fantasmaNick = p;
          }
        }
      }

      // 5. Lo Sbirro: chi ha effettuato più denunce malus al VAR
      final Map<String, int> sbirroCounts = {};
      // 6. Il Giustiziere: chi ha aperto più chiamate VAR convalidate e approvate
      final Map<String, int> giustiziereCounts = {};

      for (var r in _richiesteVarEvento) {
        final req = r.richiedente.trim().toLowerCase();
        if (r.isApprovata) {
          giustiziereCounts[req] = (giustiziereCounts[req] ?? 0) + 1;
        }
        if (r.isMalus) {
          sbirroCounts[req] = (sbirroCounts[req] ?? 0) + 1;
        }
      }

      sbirroCounts.forEach((nickLower, count) {
        if (count > maxSbirroVal) {
          maxSbirroVal = count;
          sbirroNick = _evento.partecipanti.firstWhere(
            (p) => p.trim().toLowerCase() == nickLower,
            orElse: () => nickLower,
          );
        }
      });

      giustiziereCounts.forEach((nickLower, count) {
        if (count > maxGiustiziereVal) {
          maxGiustiziereVal = count;
          giustiziereNick = _evento.partecipanti.firstWhere(
            (p) => p.trim().toLowerCase() == nickLower,
            orElse: () => nickLower,
          );
        }
      });
    }

    return EventTitles(
      campioneNick: campioneNick,
      campionePts: campionePts,
      reMalusNick: reMalusNick,
      maxMalusVal: maxMalusVal,
      giudiceNick: giudiceNick,
      maxAttivita: maxAttivita,
      fantasmaNick: fantasmaNick,
      minAzioni: minAzioni == 999999 ? 0 : minAzioni,
      sbirroNick: sbirroNick,
      maxSbirroVal: maxSbirroVal,
      giustiziereNick: giustiziereNick,
      maxGiustiziereVal: maxGiustiziereVal,
    );
  }

  List<Map<String, dynamic>> getIstanzeAssegnazioniGiocatore(String targetNick) {
    final List<Map<String, dynamic>> istanzeAssegnazioni = [];
    for (var bm in _allBonusMalus) {
      final isSameEv = ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.id) ||
          ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.titolo);
      if (isSameEv || _allBonusMalus.length == 1) {
        final List<int> userGlobalIndices = <int>[];
        for (int idx = 0; idx < bm.assegnatoA.length; idx++) {
          if (_apiService.isSamePerson(bm.assegnatoA[idx], targetNick)) {
            userGlobalIndices.add(idx);
          }
        }
        final int count = userGlobalIndices.length;
        if (count == 0) continue;

        final catUp = bm.categoria.toUpperCase();
        final titUp = bm.titolo.toUpperCase();
        final bool isVarCategory = catUp == 'VAR' ||
            catUp == 'FEAR' ||
            catUp == 'F.E.A.R.' ||
            titUp.contains('VAR') ||
            titUp.contains('FEAR') ||
            titUp.contains('F.E.A.R.') ||
            titUp.contains('FALSA TESTIMONIANZA');

        final approvedVarCount = _richiesteVarEvento.where((r) {
          if (!r.isApprovata) return false;
          final effectiveTarget = r.bersaglio.trim().isNotEmpty ? r.bersaglio : r.richiedente;
          if (!_apiService.isSamePerson(effectiveTarget, targetNick)) return false;
          return r.bonusMalusId == bm.id ||
              ApiService.normalizeKey(r.bonusMalusTitolo) == ApiService.normalizeKey(bm.titolo);
        }).length;

        final sanzioneVarCount = _richiesteVarEvento.where((r) =>
            r.sanzioneApplicata &&
            _apiService.isSamePerson(r.richiedente, targetNick) &&
            isVarCategory).length;

        final int totalVarFromRequests = approvedVarCount + sanzioneVarCount;

        // Legge direttamente i flag incorporati in BonusMalus (disponibili a millisecondo zero!)
        // e li riconcilia con _richiesteVarEvento per retrocompatibilità totale.
        final List<bool> instanceFearFlags = List<bool>.generate(count, (i) {
          if (isVarCategory) return true;
          final globalIdx = userGlobalIndices[i];
          return globalIdx < bm.assegnatoIsFear.length && bm.assegnatoIsFear[globalIdx];
        });

        int flaggedCount = instanceFearFlags.where((f) => f).length;
        for (int i = 0; i < count && flaggedCount < totalVarFromRequests; i++) {
          if (!instanceFearFlags[i]) {
            instanceFearFlags[i] = true;
            flaggedCount++;
          }
        }

        for (int i = 0; i < count; i++) {
          istanzeAssegnazioni.add({
            'bonus': bm,
            'numIstanza': i + 1,
            'totaleIstanze': count,
            'isVar': instanceFearFlags[i],
            'istanzaIndex': userGlobalIndices[i],
          });
        }
      }
    }
    return istanzeAssegnazioni;
  }

  Future<void> partecipaAdEvento() async {
    final nick = currentUserNick;
    await _apiService.partecipaAdEvento(_evento.id, nick);
    if (!_partecipantiConfermati.any((p) => _apiService.isSamePerson(p, nick))) {
      _partecipantiConfermati.add(nick);
    }
    _invitatiInSospeso.removeWhere((i) => _apiService.isSamePerson(i, nick));
    _aggiornaStatoTimerClassificaLive();
    notifyListeners();
  }

  /// Rifiuta un invito in sospeso direttamente dalla scheda Dettaglio Evento
  Future<String> rifiutaInvitoEvento() async {
    final msg = await _apiService.rifiutaInvitoEvento(_evento.id);
    final nick = currentUserNick;
    _invitatiInSospeso.removeWhere((i) => _apiService.isSamePerson(i, nick));
    _partecipantiConfermati.removeWhere((p) => _apiService.isSamePerson(p, nick));
    _invitatiRifiutati.add(nick);
    _aggiornaStatoTimerClassificaLive();
    notifyListeners();
    return msg;
  }

  /// Uscita volontaria dall'evento (consentita solo ai partecipanti non organizzatori)
  Future<({bool eventoAnnullato, String message})> esciDaEvento() async {
    final res = await _apiService.esciDaEvento(_evento.id);
    final nick = currentUserNick;
    _partecipantiConfermati.removeWhere((p) => _apiService.isSamePerson(p, nick));
    _invitatiInSospeso.removeWhere((p) => _apiService.isSamePerson(p, nick));
    _invitatiRifiutati.add(nick);
    if (res.eventoAnnullato) {
      _evento = _evento.copyWith(stato: 'annullato', partecipanti: List.from(_partecipantiConfermati));
    } else {
      _evento = _evento.copyWith(partecipanti: List.from(_partecipantiConfermati));
    }
    _aggiornaStatoTimerClassificaLive();
    notifyListeners();
    return res;
  }

  Future<String?> scattaFotoCopertina() async {
    final photo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 1080,
      maxHeight: 1080,
    );
    if (photo != null) {
      final bytes = await photo.readAsBytes();
      final b64 = 'data:image/png;base64,${base64Encode(bytes)}';
      await aggiornaCopertina(b64);
      return b64;
    }
    return null;
  }

  Future<String?> selezionaFotoCopertinaDaGalleria() async {
    final photo = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1080,
      maxHeight: 1080,
    );
    if (photo != null) {
      final bytes = await photo.readAsBytes();
      final b64 = 'data:image/png;base64,${base64Encode(bytes)}';
      await aggiornaCopertina(b64);
      return b64;
    }
    return null;
  }

  Future<void> aggiornaCopertina(String nuovaCopertina) async {
    await _apiService.aggiornaCopertinaEvento(_evento.id, nuovaCopertina);
    _evento = _evento.copyWith(copertinaUrl: nuovaCopertina);
    notifyListeners();
  }

  Future<void> annullaAssegnazioneBonus({
    required String bonusId,
    required String utenteDestinatario,
    required int punti,
    int? istanzaIndex,
  }) async {
    // Controllo preventivo: blocca lo storno SOLO se tutte le istanze di questa regola per il giocatore
    // provengono dal F.E.A.R. (se invece il giocatore ha 1 istanza F.E.A.R. + 1 istanza normale, lo storno
    // rimuove regolarmente l'istanza normale lasciando intatta quella del F.E.A.R.!).
    int totaleAssegnazioniGiocatore = 0;
    int totaleFearDaModello = 0;
    String resolvedBmId = bonusId;
    String resolvedBmTitoloNorm = ApiService.normalizeKey(bonusId);

    for (final bm in _allBonusMalus) {
      final isSameEv = ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.id) ||
          ApiService.normalizeKey(bm.eventoId) == ApiService.normalizeKey(_evento.titolo);
      if (!isSameEv && _allBonusMalus.length > 1) continue;

      if (bm.id == bonusId || ApiService.normalizeKey(bm.titolo) == ApiService.normalizeKey(bonusId)) {
        resolvedBmId = bm.id;
        resolvedBmTitoloNorm = ApiService.normalizeKey(bm.titolo);
        final catUp = bm.categoria.toUpperCase();
        final titUp = bm.titolo.toUpperCase();
        final bool isVarCategory = catUp == 'VAR' ||
            catUp == 'FEAR' ||
            catUp == 'F.E.A.R.' ||
            titUp.contains('VAR') ||
            titUp.contains('FEAR') ||
            titUp.contains('F.E.A.R.') ||
            titUp.contains('FALSA TESTIMONIANZA');
        if (isVarCategory) {
          throw Exception(
            'Non è consentito stornare una sanzione disciplinare applicata dal F.E.A.R.!',
          );
        }
        for (int idx = 0; idx < bm.assegnatoA.length; idx++) {
          if (_apiService.isSamePerson(bm.assegnatoA[idx], utenteDestinatario)) {
            totaleAssegnazioniGiocatore++;
            if (idx < bm.assegnatoIsFear.length && bm.assegnatoIsFear[idx]) {
              totaleFearDaModello++;
            }
          }
        }
      }
    }

    final int approvedFearFromRequests = _richiesteVarEvento.where((r) {
      if (!r.isApprovata) return false;
      final effectiveTarget = r.bersaglio.trim().isNotEmpty ? r.bersaglio : r.richiedente;
      if (!_apiService.isSamePerson(effectiveTarget, utenteDestinatario)) return false;
      return r.bonusMalusId == resolvedBmId ||
          ApiService.normalizeKey(r.bonusMalusTitolo) == resolvedBmTitoloNorm;
    }).length;

    final int effectiveFearCount = totaleFearDaModello > approvedFearFromRequests
        ? totaleFearDaModello
        : approvedFearFromRequests;

    if (effectiveFearCount > 0 && totaleAssegnazioniGiocatore <= effectiveFearCount) {
      throw Exception(
        'Non è consentito stornare un\'assegnazione o sanzione convalidata ufficialmente dal F.E.A.R.!',
      );
    }

    await _apiService.annullaAssegnazioneBonus(
      eventoId: _evento.id,
      bonusId: bonusId,
      utenteDestinatario: utenteDestinatario,
      punti: punti,
      istanzaIndex: istanzaIndex,
    );
    await calcolaCoerenzaInvitiEVotazioni();
  }

  Future<List<Utente>> getGiocatoriInvitabili() async {
    return await _apiService.getGiocatoriInvitabili();
  }

  Future<void> invitaAmiciAdEvento(List<String> daInvitare) async {
    await _apiService.invitaAmiciAdEvento(_evento.id, daInvitare);
    _invitatiInSospeso.addAll(daInvitare);
    notifyListeners();
  }

  String getAvatarPerUtente(String nick) {
    return _apiService.getAvatarPerUtente(nick);
  }

  Utente? getUtenteInMemoria(String nick) {
    return _apiService.getUtenteInMemoria(nick);
  }

  Future<List<Utente>> fetchUtenti() async {
    return await _apiService.getUtenti();
  }

  bool isMe(String nick) {
    final clean = nick.trim();
    if (clean.isEmpty) return false;
    return _apiService.isSamePerson(clean, currentUserNick) ||
        _apiService.isSamePerson(clean, _apiService.currentUser?.nome);
  }

  bool isGiaAmico(String nick) {
    final cur = _apiService.currentUser;
    if (cur != null && cur.amici.any((a) => _apiService.isSamePerson(a, nick))) {
      return true;
    }
    final freshMe = getUtenteInMemoria(currentUserNick);
    if (freshMe != null && freshMe.amici.any((a) => _apiService.isSamePerson(a, nick))) {
      return true;
    }
    final targetMem = getUtenteInMemoria(nick);
    if (targetMem != null && targetMem.amici.any((a) => _apiService.isSamePerson(a, currentUserNick))) {
      return true;
    }
    return false;
  }

  bool haRichiestaAmiciziaInviata(String nick) {
    if (_richiesteAmiciziaInviateSessione.any((r) => _apiService.isSamePerson(r, nick))) {
      return true;
    }
    final targetMem = getUtenteInMemoria(nick);
    if (targetMem != null &&
        targetMem.richiesteAmicizia.any(
          (r) => _apiService.isSamePerson((r['mittente'] ?? r['nome'] ?? '').toString(), currentUserNick),
        )) {
      return true;
    }
    return false;
  }

  List<String> get partecipantiSegnalabili {
    final List<String> lista = [];
    for (final p in _partecipantiConfermati) {
      final clean = p.trim();
      if (clean.isEmpty || isMe(clean)) continue;
      if (!lista.any((e) => _apiService.isSamePerson(e, clean))) {
        lista.add(clean);
      }
    }
    for (final inv in _invitatiInSospeso) {
      final clean = inv.trim();
      if (clean.isEmpty || isMe(clean)) continue;
      if (!lista.any((e) => _apiService.isSamePerson(e, clean))) {
        lista.add(clean);
      }
    }
    return lista;
  }

  Future<void> inviaRichiestaAmiciziaRapida(String targetNick) async {
    Utente? memUser = getUtenteInMemoria(targetNick);
    if (memUser == null || memUser.codiceAmico.trim().isEmpty) {
      try {
        await _apiService.getUtenti();
        memUser = getUtenteInMemoria(targetNick);
      } catch (_) {}
    }
    final identifier = (memUser != null && memUser.codiceAmico.trim().isNotEmpty)
        ? memUser.codiceAmico.trim()
        : targetNick.trim();
    await _apiService.inviaRichiestaAmicizia(identifier);
    _richiesteAmiciziaInviateSessione.add(targetNick.trim());
    notifyListeners();
  }

  Future<bool> inviaSegnalazionePartecipante({
    required String segnalato,
    required String motivo,
    String dettagli = '',
  }) async {
    final evTag = '[Evento: "${_evento.titolo}"]';
    final cleanDettagli = dettagli.trim().isEmpty ? evTag : '$evTag ${dettagli.trim()}';
    return await _apiService.inviaSegnalazione(
      segnalato: segnalato.trim(),
      motivo: motivo,
      dettagli: cleanDettagli,
    );
  }

  @override
  void dispose() {
    _liveLeaderboardTimer?.cancel();
    _startTransitionTimer?.cancel();
    super.dispose();
  }
}
