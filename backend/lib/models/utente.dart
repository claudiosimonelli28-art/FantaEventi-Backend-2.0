import 'package:mongo_dart/mongo_dart.dart';
import '../utils/fanta_store_items.dart';
import '../utils/italian_time.dart';

class XpProgression {
  /// XP necessari per completare un livello e passare a quello successivo: (livello + 1) * 1000.
  /// Livello 1 -> 2: 2000 XP
  /// Livello 2 -> 3: 3000 XP
  /// Livello 3 -> 4: 4000 XP
  /// Livello 4 -> 5: 5000 XP
  static int xpNecessariPerLivello(int level) => (level < 1 ? 1 : level + 1) * 1000;

  /// Ricalcola livello, XP nel livello corrente e XP necessari partendo dagli XP cumulativi totali
  static ({int livello, int xp, int xpProssimoLivello, int xpTotali}) calcolaProgressione({
    required int xpTotali,
  }) {
    int level = 1;
    int curXp = xpTotali < 0 ? 0 : xpTotali;
    int needed = xpNecessariPerLivello(level);

    while (curXp >= needed) {
      curXp -= needed;
      level++;
      needed = xpNecessariPerLivello(level);
    }

    return (
      livello: level,
      xp: curXp,
      xpProssimoLivello: needed,
      xpTotali: xpTotali < 0 ? 0 : xpTotali,
    );
  }

  /// Calcola gli XP cumulativi totali partendo da livello e XP parziali nel livello
  static int calcolaXpTotaliDaLivello(int level, int xpNelLivello) {
    int sum = 0;
    for (int l = 1; l < level; l++) {
      sum += xpNecessariPerLivello(l);
    }
    return sum + (xpNelLivello < 0 ? 0 : xpNelLivello);
  }

  /// Aggiunge XP garantendo avanzamento di livello progressivo con conservazione dello scarto (carry-over)
  static ({int livello, int xp, int xpProssimoLivello, int xpTotali}) aggiungiXp({
    required int livelloAttuale,
    required int xpLivelloAttuale,
    required int deltaXp,
    int? xpTotaliAttuali,
  }) {
    if (deltaXp <= 0) {
      final needed = xpNecessariPerLivello(livelloAttuale);
      final tot = xpTotaliAttuali ?? calcolaXpTotaliDaLivello(livelloAttuale, xpLivelloAttuale);
      return (
        livello: livelloAttuale < 1 ? 1 : livelloAttuale,
        xp: xpLivelloAttuale,
        xpProssimoLivello: needed,
        xpTotali: tot,
      );
    }

    int level = livelloAttuale < 1 ? 1 : livelloAttuale;
    int curXp = xpLivelloAttuale + deltaXp;
    int needed = xpNecessariPerLivello(level);

    while (curXp >= needed) {
      curXp -= needed;
      level++;
      needed = xpNecessariPerLivello(level);
    }

    final int newTotali = (xpTotaliAttuali != null)
        ? (xpTotaliAttuali + deltaXp)
        : calcolaXpTotaliDaLivello(level, curXp);

    return (
      livello: level,
      xp: curXp,
      xpProssimoLivello: needed,
      xpTotali: newTotali,
    );
  }
}

class Utente {
  final ObjectId? mongoId;
  final String id;
  final String nome;
  final String cognome;
  final String nickname;
  final String email;
  final String password;
  final String ruolo;
  final String avatarUrl;
  final int livello;
  final int xp;
  final int xpProssimoLivello;
  final int xpTotali;
  final int puntiTotali;
  final List<String> badgeList;
  final List<String> storicoVoti;
  final String codiceAmico;
  final List<String> amici;
  final List<Map<String, dynamic>> richiesteAmicizia;
  final List<Map<String, dynamic>> badgeVincitore;
  final int countGiudice;
  final int countReMalus;
  final int countFantasma;
  final int countSbirro;
  final int countGiustiziere;
  final bool haVistoGuida;
  final List<String> fcmTokens;
  final String dataRegistrazione;
  final List<String> utentiBloccati;
  final bool isBanned;
  final bool isNoAds;
  final int rewardedAdsToday;
  final int fantaSpicci;
  final List<String> inventarioStore;
  final String accessorioEquipaggiato;
  final String corniceEquipaggiata;
  final String targhettaEquipaggiata;
  final bool isStoreTesterActive;
  final bool dailyFreeFsClaimedToday;

  /// Calcola i FantaSpicci reali guadagnati da spot video e podi (escludendo bonus VIP preview o ricariche Tester)
  static int extractRealFantaSpicciFromMap(Map<String, dynamic> map) {
    if (map.containsKey('fantaSpicciReali') && map['fantaSpicciReali'] != null) {
      final v = (map['fantaSpicciReali'] as num?)?.toInt() ?? 0;
      return v < 0 ? 0 : v;
    }
    final rawNick = (map['nickname'] ?? map['username'] ?? map['nome'] ?? '').toString().trim();
    if (!FantaStoreItems.isOfficialTesterNickname(rawNick)) {
      final v = (map['fantaSpicci'] as num?)?.toInt() ?? 0;
      return v < 0 ? 0 : v;
    }
    // Per Cloud e Zio Gab alla prima migrazione da Build 234: ricostruiamo i soli FS reali da spot video e podi
    int realEarned = 0;
    final storico = map['storicoVoti'];
    if (storico is List) {
      final plusRegex = RegExp(r'\+(\d+)\s*FantaSpicci');
      final minusRegex = RegExp(r'-(\d+)\s*FantaSpicci');
      for (final entry in storico) {
        final s = entry?.toString() ?? '';
        if (s.contains('Spot Video FantaStore completato') || s.contains('Premio Podio')) {
          final m = plusRegex.firstMatch(s);
          if (m != null) {
            realEarned += int.tryParse(m.group(1) ?? '0') ?? 0;
          }
        } else if (s.contains('Sbloccato') && s.contains('FantaStore')) {
          final m = minusRegex.firstMatch(s);
          if (m != null) {
            realEarned -= int.tryParse(m.group(1) ?? '0') ?? 0;
          }
        }
      }
    }
    return realEarned < 0 ? 0 : realEarned;
  }

  /// Estrae l'inventario reale acquistato fuori dalla modalità Tester (escludendo oggetti VIP/Founder dinamici)
  static List<String> extractRealInventarioFromMap(Map<String, dynamic> map) {
    if (map.containsKey('inventarioStoreReale') && map['inventarioStoreReale'] is List) {
      return (map['inventarioStoreReale'] as List<dynamic>)
          .map((e) => e.toString().trim())
          .where((s) =>
              s.isNotEmpty &&
              s != 'cor_vip_gold' &&
              s != 'tag_vip_club' &&
              !s.startsWith('tag_founder_') &&
              !s.startsWith('tag_cofounder_'))
          .toSet()
          .toList();
    }
    final rawNick = (map['nickname'] ?? map['username'] ?? map['nome'] ?? '').toString().trim();
    if (FantaStoreItems.isOfficialTesterNickname(rawNick)) {
      // Eventuali sblocchi fatti da Cloud in Build 234 erano in modalità tester a costo 0
      return <String>[];
    }
    return (map['inventarioStore'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) =>
                s.isNotEmpty &&
                s != 'cor_vip_gold' &&
                s != 'tag_vip_club' &&
                !s.startsWith('tag_founder_') &&
                !s.startsWith('tag_cofounder_'))
            .toSet()
            .toList() ??
        <String>[];
  }

  Utente({
    this.mongoId,
    required this.id,
    required this.nome,
    this.cognome = '',
    String? nickname,
    required this.email,
    this.password = '',
    this.ruolo = 'partecipante',
    required this.avatarUrl,
    required this.livello,
    required this.xp,
    required this.xpProssimoLivello,
    this.xpTotali = 0,
    required this.puntiTotali,
    required this.badgeList,
    required this.storicoVoti,
    required this.codiceAmico,
    required this.amici,
    required this.richiesteAmicizia,
    required this.badgeVincitore,
    this.countGiudice = 0,
    this.countReMalus = 0,
    this.countFantasma = 0,
    this.countSbirro = 0,
    this.countGiustiziere = 0,
    this.haVistoGuida = false,
    this.fcmTokens = const [],
    this.dataRegistrazione = '',
    this.utentiBloccati = const [],
    this.isBanned = false,
    this.isNoAds = false,
    this.rewardedAdsToday = 0,
    this.fantaSpicci = 0,
    this.inventarioStore = const [],
    this.accessorioEquipaggiato = '',
    this.corniceEquipaggiata = '',
    this.targhettaEquipaggiata = '',
    this.isStoreTesterActive = false,
    this.dailyFreeFsClaimedToday = false,
  }) : nickname = (nickname != null && nickname.isNotEmpty) ? nickname : (nome.isNotEmpty ? nome : 'Utente');

  String get username => nickname;
  int get countAvvocato => countGiudice;
  int get countCampione => badgeVincitore.length;

  factory Utente.fromMap(Map<String, dynamic> map) {
    final rawName = (map['nome'] ?? '').toString().trim();
    final rawNick = (map['nickname'] ?? map['username'] ?? '').toString().trim();
    final parsedNome = rawName.isNotEmpty ? rawName : (rawNick.isNotEmpty ? rawNick : 'Utente');
    final parsedNick = rawNick.isNotEmpty ? rawNick : parsedNome;

    int parsedLivello = (map['livello'] as num?)?.toInt() ?? 1;
    int parsedXp = (map['xp'] as num?)?.toInt() ?? ((map['puntiEsperienza'] as num?)?.toInt() ?? 100);
    int parsedXpProssimo = (map['xpProssimoLivello'] as num?)?.toInt() ?? 2000;
    int parsedXpTotali = (map['xpTotali'] as num?)?.toInt() ?? 0;

    if (parsedXpTotali > 0) {
      final prog = XpProgression.calcolaProgressione(xpTotali: parsedXpTotali);
      parsedLivello = prog.livello;
      parsedXp = prog.xp;
      parsedXpProssimo = prog.xpProssimoLivello;
    } else if (parsedXp >= parsedXpProssimo || parsedXpProssimo <= 1000) {
      final prog = XpProgression.calcolaProgressione(xpTotali: parsedXp);
      parsedLivello = prog.livello;
      parsedXp = prog.xp;
      parsedXpProssimo = prog.xpProssimoLivello;
      parsedXpTotali = prog.xpTotali;
    } else {
      parsedXpProssimo = XpProgression.xpNecessariPerLivello(parsedLivello);
      parsedXpTotali = XpProgression.calcolaXpTotaliDaLivello(parsedLivello, parsedXp);
    }

    String friendCode = map['codiceAmico'] as String? ?? '';
    if (friendCode.isEmpty) {
      final String idPart = parsedNick.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
      final String codeSeed = idPart.length >= 3 ? idPart.substring(0, 3) : 'FE';
      final int numSeed = (parsedNick.hashCode.abs() % 8999) + 1000;
      friendCode = 'FE-$codeSeed$numSeed';
    }

    final String rawAvatar = (map['avatarUrl'] ?? map['foto'] ?? '').toString().trim();
    final String parsedAvatar = (rawAvatar.isNotEmpty && !rawAvatar.contains('pravatar.cc'))
        ? rawAvatar
        : '';

    ObjectId? mId = map['_id'] is ObjectId
        ? map['_id'] as ObjectId
        : (map['_id'] != null ? ObjectId.fromHexString(map['_id'].toString()) : null);

    final String parsedId = mId?.oid ?? (map['id'] as String? ?? map['_id']?.toString() ?? '');
    String parsedCognome = (map['cognome'] ?? '').toString().trim();
    if (parsedCognome.toLowerCase() == 'null') {
      parsedCognome = '';
    }

    String parsedDataReg = (map['dataRegistrazione'] ?? map['dataCreazione'] ?? map['creatoIl'] ?? map['data'] ?? '').toString();
    if (parsedDataReg.isEmpty && parsedId.length >= 8) {
      try {
        final sec = int.tryParse(parsedId.substring(0, 8), radix: 16);
        if (sec != null && sec > 1600000000) {
          final dt = DateTime.fromMillisecondsSinceEpoch(sec * 1000).toLocal();
          parsedDataReg = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
        }
      } catch (_) {}
    }
    if (parsedDataReg.isEmpty) {
      parsedDataReg = 'Attivo dal 2026';
    }

    final List<String> mergedBadges = [];
    for (final field in ['badgeList', 'badges']) {
      final rawList = map[field];
      if (rawList is List) {
        for (final item in rawList) {
          final s = item?.toString().trim() ?? '';
          if (s.isNotEmpty && !mergedBadges.contains(s)) {
            mergedBadges.add(s);
          }
        }
      }
    }
    if (mergedBadges.isEmpty) {
      mergedBadges.add('🎉 Partecipante FantaEventi');
    }

    final String todayStr = ItalianTime.now().toIso8601String().substring(0, 10);
    final String savedAdDate = (map['dailySpotFsDate'] ?? '').toString().trim();
    final int parsedRewardedToday = (savedAdDate == todayStr)
        ? ((map['dailySpotFsCount'] as num?)?.toInt() ?? 0)
        : 0;
    final bool parsedDailyFreeClaimed =
        (map['lastDailyFreeFsDate'] ?? '').toString().trim() == todayStr;

    final bool parsedNoAds = map['isNoAds'] == true;
    final bool isOfficialTester = FantaStoreItems.isOfficialTesterNickname(parsedNick);
    final bool parsedStoreTesterActive = isOfficialTester && (map['isStoreTesterActive'] == true);
    final String? founderTagId = FantaStoreItems.founderTagIdForNickname(parsedNick);

    final int realFs = extractRealFantaSpicciFromMap(map);
    final String noAdsPlatform = (map['noAdsPlatform'] ?? '').toString().trim();
    final int vipPreviewBonusFs = parsedNoAds
        ? ((map['vipPreviewBonusFs'] as num?)?.toInt() ??
            (noAdsPlatform == 'admin_preview' ? 250 : 0))
        : 0;
    final int testerFs = (map['testerFantaSpicci'] as num?)?.toInt() ?? 500;

    final int parsedFantaSpicci = parsedStoreTesterActive
        ? (testerFs < 0 ? 0 : testerFs)
        : (realFs + (vipPreviewBonusFs < 0 ? 0 : vipPreviewBonusFs));

    final Set<String> effectiveInvSet = <String>{
      ...extractRealInventarioFromMap(map),
    };
    if (founderTagId != null) {
      effectiveInvSet.add(founderTagId);
    }
    if (parsedNoAds) {
      effectiveInvSet.add('cor_vip_gold');
      effectiveInvSet.add('tag_vip_club');
    }
    if (parsedStoreTesterActive) {
      if (map['testerUnlockAll'] == true) {
        for (final it in FantaStoreItems.purchasableItems) {
          effectiveInvSet.add(it.id);
        }
      }
      final testerInvRaw = map['testerInventarioStore'];
      if (testerInvRaw is List) {
        for (final e in testerInvRaw) {
          final s = e.toString().trim();
          if (s.isNotEmpty &&
              !s.startsWith('tag_founder_') &&
              !s.startsWith('tag_cofounder_') &&
              s != 'cor_vip_gold' &&
              s != 'tag_vip_club') {
            effectiveInvSet.add(s);
          }
        }
      }
    }
    final List<String> parsedInventario = effectiveInvSet.toList();

    String rawAcc = (map['accessorioEquipaggiato'] ?? '').toString().trim();
    String rawCor = (map['corniceEquipaggiata'] ?? '').toString().trim();
    String rawTag = (map['targhettaEquipaggiata'] ?? '').toString().trim();
    final bool tagInit = map['targhettaInitialized'] == true;

    // Se un Fondatore o Co-Fondatore (Cloud, Zio Gab, Ale04) non ha ancora scelto/tolto la targhetta, parte con la propria
    if (founderTagId != null && !tagInit && rawTag.isEmpty) {
      rawTag = founderTagId;
    }

    // Qualsiasi oggetto non presente nell'inventario attivo (es. Tester spento o VIP scaduto) viene tolto automaticamente
    if (rawAcc.isNotEmpty && !effectiveInvSet.contains(rawAcc)) rawAcc = '';
    if (rawCor.isNotEmpty && !effectiveInvSet.contains(rawCor)) rawCor = '';
    if (rawTag.isNotEmpty && !effectiveInvSet.contains(rawTag)) rawTag = '';

    return Utente(
      mongoId: mId,
      id: parsedId,
      nome: parsedNome,
      cognome: parsedCognome,
      nickname: parsedNick,
      email: map['email'] as String? ?? '',
      password: (map['password'] ?? map['passwordHash'] ?? '').toString(),
      ruolo: map['ruolo'] as String? ?? 'partecipante',
      avatarUrl: parsedAvatar,
      livello: parsedLivello,
      xp: parsedXp,
      xpProssimoLivello: parsedXpProssimo,
      xpTotali: parsedXpTotali,
      puntiTotali: (map['puntiTotali'] as num?)?.toInt() ?? 0,
      badgeList: mergedBadges,
      storicoVoti: (map['storicoVoti'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      codiceAmico: friendCode,
      amici: (map['amici'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      richiesteAmicizia: (map['richiesteAmicizia'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
      badgeVincitore: (map['badgeVincitore'] as List<dynamic>?)
              ?.map((e) => Map<String, dynamic>.from(e as Map))
              .toList() ??
          [],
      countGiudice: (map['countGiudice'] as num?)?.toInt() ?? (map['countAvvocato'] as num?)?.toInt() ?? 0,
      countReMalus: (map['countReMalus'] as num?)?.toInt() ?? 0,
      countFantasma: (map['countFantasma'] as num?)?.toInt() ?? 0,
      countSbirro: (map['countSbirro'] as num?)?.toInt() ?? 0,
      countGiustiziere: (map['countGiustiziere'] as num?)?.toInt() ?? 0,
      haVistoGuida: map['haVistoGuida'] == true,
      fcmTokens: (map['fcmTokens'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      dataRegistrazione: parsedDataReg,
      utentiBloccati: (map['utentiBloccati'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      isBanned: map['isBanned'] == true,
      isNoAds: parsedNoAds,
      rewardedAdsToday: parsedRewardedToday,
      fantaSpicci: parsedFantaSpicci < 0 ? 0 : parsedFantaSpicci,
      inventarioStore: parsedInventario,
      accessorioEquipaggiato: rawAcc,
      corniceEquipaggiata: rawCor,
      targhettaEquipaggiata: rawTag,
      isStoreTesterActive: parsedStoreTesterActive,
      dailyFreeFsClaimedToday: parsedDailyFreeClaimed,
    );
  }

  factory Utente.fromJson(Map<String, dynamic> json) => Utente.fromMap(json);

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'nome': nome,
      'cognome': cognome,
      'nickname': nickname,
      'username': nickname,
      'email': email,
      'password': password,
      'ruolo': ruolo,
      'avatarUrl': avatarUrl,
      'livello': livello,
      'xp': xp,
      'xpProssimoLivello': xpProssimoLivello,
      'xpTotali': xpTotali,
      'puntiTotali': puntiTotali,
      'puntiEsperienza': xpTotali,
      'badgeList': badgeList,
      'storicoVoti': storicoVoti,
      'codiceAmico': codiceAmico,
      'amici': amici,
      'richiesteAmicizia': richiesteAmicizia,
      'badgeVincitore': badgeVincitore,
      'countGiudice': countGiudice,
      'countAvvocato': countGiudice,
      'countReMalus': countReMalus,
      'countFantasma': countFantasma,
      'countSbirro': countSbirro,
      'countGiustiziere': countGiustiziere,
      'haVistoGuida': haVistoGuida,
      'fcmTokens': fcmTokens,
      'dataRegistrazione': dataRegistrazione,
      'utentiBloccati': utentiBloccati,
      'isBanned': isBanned,
      'isNoAds': isNoAds,
      'rewardedAdsToday': rewardedAdsToday,
      'fantaSpicci': fantaSpicci,
      'inventarioStore': inventarioStore,
      'accessorioEquipaggiato': accessorioEquipaggiato,
      'corniceEquipaggiata': corniceEquipaggiata,
      'targhettaEquipaggiata': targhettaEquipaggiata,
      'isStoreTesterActive': isStoreTesterActive,
      'dailyFreeFsClaimedToday': dailyFreeFsClaimedToday,
    };
    if (mongoId != null) {
      map['_id'] = mongoId;
    }
    return map;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': nome,
      'cognome': cognome,
      'nickname': nickname,
      'username': nickname,
      'email': email,
      'ruolo': ruolo,
      'avatarUrl': avatarUrl,
      'livello': livello,
      'xp': xp,
      'xpProssimoLivello': xpProssimoLivello,
      'xpTotali': xpTotali,
      'puntiTotali': puntiTotali,
      'badgeList': badgeList,
      'storicoVoti': storicoVoti,
      'codiceAmico': codiceAmico,
      'amici': amici,
      'richiesteAmicizia': richiesteAmicizia,
      'badgeVincitore': badgeVincitore,
      'utentiBloccati': utentiBloccati,
      'isBanned': isBanned,
      'isNoAds': isNoAds,
      'rewardedAdsToday': rewardedAdsToday,
      'fantaSpicci': fantaSpicci,
      'inventarioStore': inventarioStore,
      'accessorioEquipaggiato': accessorioEquipaggiato,
      'corniceEquipaggiata': corniceEquipaggiata,
      'targhettaEquipaggiata': targhettaEquipaggiata,
      'isStoreTesterActive': isStoreTesterActive,
      'dailyFreeFsClaimedToday': dailyFreeFsClaimedToday,
      'countGiudice': countGiudice,
      'countAvvocato': countGiudice,
      'countReMalus': countReMalus,
      'countFantasma': countFantasma,
      'countSbirro': countSbirro,
      'countGiustiziere': countGiustiziere,
      'haVistoGuida': haVistoGuida,
      'fcmTokens': fcmTokens,
      'dataRegistrazione': dataRegistrazione,
    };
  }
}
