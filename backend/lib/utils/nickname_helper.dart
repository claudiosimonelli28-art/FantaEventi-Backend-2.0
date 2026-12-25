class NicknameHelper {
  /// Normalizza spazi multipli consecutivi e maiuscole/minuscole per confronti d'identità sicuri
  /// (es. "Andrej  koyMaschi" == "Andrej koyMaschi") senza alterare il nickname mostrato a schermo.
  static String normalizeKey(String? input) {
    if (input == null) return '';
    return input.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  /// Risolve rigorosamente qualsiasi nome o alias nel NICKNAME ufficiale di gioco.
  /// Il Nome e Cognome NON devono MAI apparire nelle notifiche, feed o votazioni.
  static String resolve(String? candidate, [List<Map<String, dynamic>>? utentiDocs]) {
    if (candidate == null) return 'Cloud';
    final trimmed = candidate.trim();
    if (trimmed.isEmpty) return 'Cloud';
    final lower = trimmed.toLowerCase();
    final norm = normalizeKey(trimmed);

    // Mappatura statica di sicurezza per gli account principali
    if (norm == 'claudio' || norm == 'cloud' || norm == 'claude') return 'Cloud';
    if (norm == 'filippo' || norm == 'pippoforte' || norm == 'pippo forte') return 'Pippoforte';
    if (norm == 'antonio' || norm == 'ugnom' || norm == 'ugnome') return 'Ugnom';

    if (utentiDocs != null) {
      for (var u in utentiDocs) {
        final nick = (u['nickname'] ?? u['username'] ?? '').toString().trim();
        final nome = (u['nome'] ?? '').toString().trim();
        final cognome = (u['cognome'] ?? '').toString().trim();
        if (nick.isNotEmpty) {
          final nickLower = nick.toLowerCase();
          final nickNorm = normalizeKey(nick);
          if (nickLower == lower || nickNorm == norm) return nick;
          if (nome.isNotEmpty && (nome.toLowerCase() == lower || normalizeKey(nome) == norm)) return nick;
          if (cognome.isNotEmpty) {
            final full = '$nome $cognome';
            if (full.toLowerCase() == lower || normalizeKey(full) == norm) return nick;
          }
          final user = (u['username'] ?? '').toString().trim();
          if (user.isNotEmpty && (user.toLowerCase() == lower || normalizeKey(user) == norm)) return nick;
        }
      }
    }
    return trimmed;
  }

  /// Verifica se due stringhe (nome, nickname o alias) appartengono alla stessa persona
  static bool isSame(String? a, String? b, [List<Map<String, dynamic>>? utentiDocs]) {
    if (a == null || b == null) return false;
    final rawNormA = normalizeKey(a);
    final rawNormB = normalizeKey(b);
    if (rawNormA.isEmpty || rawNormB.isEmpty) return false;
    if (rawNormA == rawNormB) return true;
    final nickA = normalizeKey(resolve(a, utentiDocs));
    final nickB = normalizeKey(resolve(b, utentiDocs));
    return nickA.isNotEmpty && nickA == nickB;
  }

  /// Restituisce la lista deduplicata dei SOLI partecipanti confermati dell'evento
  /// (organizzatore + partecipanti che hanno accettato l'invito, ESCLUSI gli invitati in sospeso e i rifiutati).
  static List<String> extractConfirmedParticipants(
    Map<String, dynamic> evDoc, [
    List<Map<String, dynamic>>? utentiDocs,
  ]) {
    if (evDoc.isEmpty) return const <String>[];
    final List<String> result = <String>[];
    final rawCreator = (evDoc['propostoDa'] ?? evDoc['creatore'] ?? '').toString().trim();
    final String creatorResolved = rawCreator.isNotEmpty ? resolve(rawCreator, utentiDocs) : '';
    if (creatorResolved.isNotEmpty) {
      result.add(creatorResolved);
    }

    final List<String> rifiutati = (evDoc['rifiutati'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        const <String>[];

    final List<dynamic> partList = (evDoc['partecipanti'] as List<dynamic>?) ?? const <dynamic>[];
    for (final item in partList) {
      final rawP = item.toString().trim();
      if (rawP.isEmpty) continue;
      final resolvedP = resolve(rawP, utentiDocs);
      if (resolvedP.isEmpty) continue;
      final bool isCreator = creatorResolved.isNotEmpty && isSame(resolvedP, creatorResolved, utentiDocs);
      if (!isCreator && rifiutati.any((r) => isSame(r, resolvedP, utentiDocs))) {
        continue;
      }
      if (!result.any((existing) => isSame(existing, resolvedP, utentiDocs))) {
        result.add(resolvedP);
      }
    }
    return result;
  }

  /// Verifica se un utente fa effettivamente parte dell'evento (organizzatore o partecipante confermato).
  /// Restituisce `false` per chi è rimasto solo in `invitati` senza accettare o per chi ha rifiutato/lasciato l'evento.
  static bool isConfirmedParticipant(
    Map<String, dynamic> evDoc,
    String? candidate, [
    List<Map<String, dynamic>>? utentiDocs,
  ]) {
    final clean = (candidate ?? '').trim();
    if (evDoc.isEmpty || clean.isEmpty) return false;
    final confirmed = extractConfirmedParticipants(evDoc, utentiDocs);
    return confirmed.any((p) => isSame(p, clean, utentiDocs));
  }
}
