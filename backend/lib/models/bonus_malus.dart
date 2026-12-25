import 'package:mongo_dart/mongo_dart.dart';
import '../utils/nickname_helper.dart';

class BonusMalus {
  final ObjectId? mongoId;
  final String id;
  final String titolo;
  final String descrizione;
  final int punti;
  final String categoria;
  final String propostoDa;
  final bool approvato;
  final String stato;
  final String eventoId;
  final List<String> assegnatoA;
  final List<bool> assegnatoIsFear;
  final bool riassegnabileMoltepliciVolte;

  BonusMalus({
    this.mongoId,
    required this.id,
    required this.titolo,
    required this.descrizione,
    required this.punti,
    required this.categoria,
    required this.propostoDa,
    this.approvato = false,
    this.stato = 'in_votazione',
    this.eventoId = '',
    this.assegnatoA = const [],
    this.assegnatoIsFear = const [],
    this.riassegnabileMoltepliciVolte = false,
  });

  bool get isBonus => punti >= 0;

  static bool isSanctionCategoryOrTitle(String categoria, String titolo) {
    final catUp = categoria.trim().toUpperCase();
    final titUp = titolo.trim().toUpperCase();
    return catUp == 'VAR' ||
        catUp == 'FEAR' ||
        catUp == 'F.E.A.R.' ||
        titUp.contains('VAR') ||
        titUp.contains('FEAR') ||
        titUp.contains('F.E.A.R.') ||
        titUp.contains('FALSA TESTIMONIANZA');
  }

  /// Allinea indice per indice `assegnatoIsFear` con `assegnatoA`, riconciliando sia i flag già salvati
  /// sul documento `BonusMalus` sia eventuali sentenze `RichiesteVar` approvate pregresse.
  static List<bool> computeAlignedFearFlags({
    required Map<String, dynamic> bmDoc,
    required List<Map<String, dynamic>> approvedVarDocs,
    required List<Map<String, dynamic>> uDocs,
  }) {
    final List<String> assList = (bmDoc['assegnatoA'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    if (assList.isEmpty) return <bool>[];

    final String bmCat = (bmDoc['categoria'] ?? '').toString();
    final String bmTit = (bmDoc['titolo'] ?? bmDoc['nome'] ?? '').toString();
    if (isSanctionCategoryOrTitle(bmCat, bmTit)) {
      return List<bool>.filled(assList.length, true, growable: true);
    }

    final List<bool> rawFlags = (bmDoc['assegnatoIsFear'] as List<dynamic>?)
            ?.map((e) => e == true)
            .toList() ??
        const <bool>[];
    final List<bool> flags = List<bool>.generate(
      assList.length,
      (i) => i < rawFlags.length ? rawFlags[i] : false,
      growable: true,
    );

    if (approvedVarDocs.isEmpty) return flags;

    final String bmId = bmDoc['_id'] is ObjectId
        ? (bmDoc['_id'] as ObjectId).oid
        : (bmDoc['_id']?.toString() ?? bmDoc['id']?.toString() ?? '').trim();
    final String bmEvNorm = NicknameHelper.normalizeKey((bmDoc['eventoId'] ?? '').toString());
    final String bmTitNorm = NicknameHelper.normalizeKey(bmTit);

    final List<Map<String, dynamic>> matchingVars = approvedVarDocs.where((r) {
      final stato = (r['stato'] ?? '').toString().trim().toLowerCase();
      if (stato != 'approvata' && stato != 'approvato') return false;

      final rEvNorm = NicknameHelper.normalizeKey((r['eventoId'] ?? '').toString());
      final rEvTitNorm = NicknameHelper.normalizeKey((r['eventoTitolo'] ?? '').toString());
      if (bmEvNorm.isNotEmpty &&
          rEvNorm.isNotEmpty &&
          rEvNorm != bmEvNorm &&
          rEvTitNorm != bmEvNorm) {
        return false;
      }

      final rBmId = (r['bonusMalusId'] ?? '').toString().trim();
      final rBmTitNorm = NicknameHelper.normalizeKey((r['bonusMalusTitolo'] ?? '').toString());
      return (bmId.isNotEmpty && rBmId == bmId) ||
          (bmTitNorm.isNotEmpty && rBmTitNorm == bmTitNorm);
    }).toList();

    if (matchingVars.isEmpty) return flags;

    final List<String> distinctUsers = <String>[];
    for (final u in assList) {
      if (!distinctUsers.any((x) => NicknameHelper.isSame(x, u, uDocs))) {
        distinctUsers.add(u);
      }
    }

    for (final targetUser in distinctUsers) {
      final int expectedFearCount = matchingVars.where((r) {
        final rawBersaglio = (r['bersaglio'] ?? '').toString().trim();
        final effectiveTarget = rawBersaglio.isNotEmpty
            ? rawBersaglio
            : (r['richiedente'] ?? '').toString().trim();
        return NicknameHelper.isSame(effectiveTarget, targetUser, uDocs);
      }).length;

      if (expectedFearCount <= 0) continue;

      int currentFlaggedCount = 0;
      for (int i = 0; i < assList.length; i++) {
        if (NicknameHelper.isSame(assList[i], targetUser, uDocs) && flags[i]) {
          currentFlaggedCount++;
        }
      }

      if (currentFlaggedCount < expectedFearCount) {
        for (int i = 0; i < assList.length && currentFlaggedCount < expectedFearCount; i++) {
          if (NicknameHelper.isSame(assList[i], targetUser, uDocs) && !flags[i]) {
            flags[i] = true;
            currentFlaggedCount++;
          }
        }
      }
    }

    return flags;
  }

  factory BonusMalus.fromMap(
    Map<String, dynamic> map, {
    List<bool>? alignedFearFlags,
  }) {
    ObjectId? mId = map['_id'] is ObjectId
        ? map['_id'] as ObjectId
        : (map['_id'] != null ? ObjectId.fromHexString(map['_id'].toString()) : null);

    final rawId = mId?.oid ?? (map['id'] ?? map['_id'] ?? '');
    final rawEvId = map['eventoId'] ?? map['eventoTitolo'] ?? '';

    final int rawPunti = (map['punti'] as num?)?.toInt() ?? 0;
    // Clamping di sicurezza su punti [-100, 100]
    final int safePunti = rawPunti > 100 ? 100 : (rawPunti < -100 ? -100 : rawPunti);

    final assList = (map['assegnatoA'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final rawFlags = alignedFearFlags ??
        (map['assegnatoIsFear'] as List<dynamic>?)
            ?.map((e) => e == true)
            .toList() ??
        const <bool>[];
    final titoloStr = map['titolo'] as String? ?? (map['nome'] as String? ?? 'Bonus');
    final catStr = map['categoria'] as String? ?? 'Generale';
    final bool allSanction = isSanctionCategoryOrTitle(catStr, titoloStr);
    final List<bool> safeFlags = List<bool>.generate(
      assList.length,
      (i) => allSanction ? true : (i < rawFlags.length ? rawFlags[i] : false),
    );

    return BonusMalus(
      mongoId: mId,
      id: rawId.toString(),
      titolo: titoloStr,
      descrizione: map['descrizione'] as String? ?? '',
      punti: safePunti,
      categoria: catStr,
      propostoDa: map['propostoDa'] as String? ?? (map['utente'] as String? ?? 'Anonimo'),
      approvato: map['approvato'] as bool? ?? (map['stato'] == 'approvato' || map['stato'] == 'confermato'),
      stato: map['stato'] as String? ?? 'in_votazione',
      eventoId: rawEvId.toString(),
      assegnatoA: assList,
      assegnatoIsFear: safeFlags,
      riassegnabileMoltepliciVolte: map['riassegnabileMoltepliciVolte'] as bool? ?? false,
    );
  }

  factory BonusMalus.fromJson(Map<String, dynamic> json) => BonusMalus.fromMap(json);

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'nome': titolo,
      'titolo': titolo,
      'descrizione': descrizione,
      'punti': punti,
      'categoria': categoria,
      'propostoDa': propostoDa,
      'approvato': approvato,
      'stato': stato,
      'eventoId': eventoId,
      'assegnatoA': assegnatoA,
      'assegnatoIsFear': assegnatoIsFear,
      'riassegnabileMoltepliciVolte': riassegnabileMoltepliciVolte,
    };
    if (mongoId != null) {
      map['_id'] = mongoId;
    }
    return map;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nome': titolo,
      'titolo': titolo,
      'descrizione': descrizione,
      'punti': punti,
      'categoria': categoria,
      'propostoDa': propostoDa,
      'approvato': approvato,
      'stato': stato,
      'eventoId': eventoId,
      'assegnatoA': assegnatoA,
      'assegnatoIsFear': assegnatoIsFear,
      'riassegnabileMoltepliciVolte': riassegnabileMoltepliciVolte,
    };
  }
}
