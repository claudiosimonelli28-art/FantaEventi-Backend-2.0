import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/utente.dart';
import '../services/api_service.dart';
import '../widgets/avatar_helper.dart';
import 'base_view_model.dart';

/// ViewModel dedicato alla schermata Profilo Utente e Bacheca Badge (MVVM).
///
/// Separa completamente:
/// - Recupero e sincronizzazione dello stato utente e badge
/// - Gestione conteggio titoli in bacheca
/// - Scatto fotocamera e selezione da galleria con conversione base64
/// - Gestione codice amico e invio richieste di amicizia
/// - Stato del completamento del tutorial e premio XP
/// - Filtro temporale dello storico attività
class ProfileViewModel extends BaseViewModel {
  final ApiService _apiService;
  final ImagePicker _picker;

  ProfileViewModel({
    ApiService? apiService,
    ImagePicker? picker,
  })  : _apiService = apiService ?? ApiService(),
        _picker = picker ?? ImagePicker();

  late Utente _utente;
  File? _fotoLocaleFile;
  int _filtroGiorniStorico = 1;
  int _countCampione = 0;
  int _countReMalus = 0;
  int _countAvvocato = 0;
  int _countFantasma = 0;
  int _countSbirro = 0;
  int _countGiustiziere = 0;
  bool _haGiaRiscattatoPremio = false;

  final List<String> _avatarsPredefiniti = const [
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1570295999919-56ceb5ecca61?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1580489944761-15a19d654956?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1539571696357-5a69c17a67c6?auto=format&fit=crop&w=400&q=80',
    'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=400&q=80',
  ];

  // --- GETTER STATO ---
  Utente get utente => _utente;
  File? get fotoLocaleFile => _fotoLocaleFile;
  int get filtroGiorniStorico => _filtroGiorniStorico;
  int get countCampione => _countCampione;
  int get countReMalus => _countReMalus;
  int get countAvvocato => _countAvvocato;
  int get countFantasma => _countFantasma;
  int get countSbirro => _countSbirro;
  int get countGiustiziere => _countGiustiziere;
  bool get haGiaRiscattatoPremio => _haGiaRiscattatoPremio;
  List<String> get avatarsPredefiniti => _avatarsPredefiniti;

  double get xpPercent =>
      (_utente.xp / (_utente.xpProssimoLivello == 0 ? 1 : _utente.xpProssimoLivello)).clamp(0.0, 1.0);

  List<String> get storicoFiltrato =>
      ApiService.filtraStorico(_utente.storicoVoti, maxGiorni: _filtroGiorniStorico);

  ImageProvider get currentAvatarImage {
    if (_fotoLocaleFile != null && _fotoLocaleFile!.existsSync()) {
      return FileImage(_fotoLocaleFile!);
    }
    final cur = _utente.avatarUrl;
    final isCurValid = cur.isNotEmpty &&
        !cur.contains('pravatar') &&
        !cur.contains('unsplash.com/photo-1535713875002') &&
        !cur.contains('1628157582853');
    final effectiveUrl = isCurValid ? cur : _apiService.getAvatarPerUtente(_utente.nickname);
    return getAvatarImageProvider(effectiveUrl);
  }

  String get rankTitle {
    final livello = _utente.livello;
    if (livello >= 10) return '👑 Leggenda Suprema degli Eventi';
    if (livello >= 7) return '🔥 Master Gamifier';
    if (livello >= 5) return '⚡ Anima della Festa';
    if (livello >= 3) return '🎲 Giocatore Esperto';
    return '🌱 Recluta Fanta Eventi';
  }

  // --- INIZIALIZZAZIONE ---
  void inizializza() {
    _utente = _apiService.currentUser ?? _apiService.getCurrentUser();
    _haGiaRiscattatoPremio = _apiService.hasRedeemedTutorialLocally;
    _aggiornaConteggiTitoli(_utente);
    caricaProfiloAggiornato();
  }

  void _aggiornaConteggiTitoli(Utente u) {
    _countCampione = u.countCampione;
    _countReMalus = u.countReMalus;
    _countAvvocato = u.countAvvocato;
    _countFantasma = u.countFantasma;
    _countSbirro = u.countSbirro;
    _countGiustiziere = u.countGiustiziere;
  }

  /// Sincronizza immediatamente lo stato del ViewModel con `ApiService().currentUser` (es. dopo premio XP spot o attivazione VIP No-Ads)
  void sincronizzaUtenteDaMemoria() {
    final cur = _apiService.currentUser;
    if (cur != null) {
      _utente = cur;
      _aggiornaConteggiTitoli(_utente);
      notifyListeners();
    }
  }

  Future<void> caricaProfiloAggiornato() async {
    try {
      // 1. Sincronizzazione prioritaria istantanea dell'utente corrente (<350ms)
      final updatedUser = await _apiService.syncCurrentUserFromDb();
      if (isDisposed) return;

      if (updatedUser != null) {
        _utente = updatedUser;
        _aggiornaConteggiTitoli(_utente);
        notifyListeners();
      }

      // Se la foto profilo in memoria è vuota o corrotta da vecchi avatar fake, recupera la vera foto dal server/database
      final cur = _utente.avatarUrl;
      final isCurValid = cur.isNotEmpty &&
          !cur.contains('pravatar') &&
          !cur.contains('unsplash.com/photo-1535713875002') &&
          !cur.contains('1628157582853');
      if (!isCurValid) {
        final realAvatar = await _apiService.fetchAvatarPerUtente(_utente.nickname);
        if (realAvatar.isNotEmpty && !isDisposed) {
          _utente = _utente.copyWith(avatarUrl: realAvatar);
          notifyListeners();
        }
      }

      final bool giaRiscattato = await _apiService.haGiaRiscattatoPremioTutorial();
      if (isDisposed) return;
      _haGiaRiscattatoPremio = giaRiscattato || _apiService.hasRedeemedTutorialLocally;
      notifyListeners();

      // 2. Riconciliazione in background non bloccante
      unawaited(_apiService.sanificaERiconciliaEventiETitoli());
    } catch (_) {}
  }

  void setFiltroGiorniStorico(int giorni) {
    if (_filtroGiorniStorico == giorni) return;
    _filtroGiorniStorico = giorni;
    notifyListeners();
  }

  // --- AMICIZIA ---
  Future<void> inviaRichiestaAmicizia(String code) async {
    final cleanCode = code.trim();
    if (cleanCode.isEmpty) return;

    clearError();
    try {
      await _apiService.inviaRichiestaAmicizia(cleanCode);
    } catch (e) {
      setError(e.toString().replaceAll('Exception: ', ''));
      rethrow;
    }
  }

  String resolveNickname(String? candidate) => _apiService.resolveNickname(candidate);

  Utente? getUtenteInMemoria(String nickname) => _apiService.getUtenteInMemoria(nickname);

  String getAvatarPerUtente(String nickname) => _apiService.getAvatarPerUtente(nickname);

  static String calcolaRankTitle(int livello) {
    if (livello >= 10) return '👑 Leggenda Suprema degli Eventi';
    if (livello >= 7) return '🔥 Master Gamifier';
    if (livello >= 5) return '⚡ Anima della Festa';
    if (livello >= 3) return '🎲 Giocatore Esperto';
    return '🌱 Recluta Fanta Eventi';
  }

  Future<Utente?> fetchDettagliAmicoAggiornati(String nickname) async {
    try {
      await _apiService.getUtenti();
      Utente? u = _apiService.getUtenteInMemoria(nickname);
      if (u != null) {
        final curAv = u.avatarUrl;
        final isValidAv = curAv.isNotEmpty &&
            !curAv.contains('pravatar') &&
            !curAv.contains('unsplash.com/photo-1535713875002') &&
            !curAv.contains('1628157582853');
        if (!isValidAv) {
          final realAv = await _apiService.fetchAvatarPerUtente(u.nickname);
          if (realAv.isNotEmpty) {
            u = u.copyWith(avatarUrl: realAv);
          }
        }
      }
      return u;
    } catch (_) {
      return _apiService.getUtenteInMemoria(nickname);
    }
  }

  // --- GESTIONE FOTO AVATAR ---
  Future<bool> scattaFotoConFotocamera() async {
    clearError();
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 78,
        maxWidth: 512,
        maxHeight: 512,
      );

      if (photo != null) {
        final bytes = await photo.readAsBytes();
        final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        await _apiService.aggiornaAvatarUtente(_utente.nickname, base64String);
        _fotoLocaleFile = null;
        _utente = _utente.copyWith(avatarUrl: base64String);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('Exception: ', '');
      setError(cleanMsg);
      rethrow;
    }
  }

  Future<bool> scegliFotoDaGalleria() async {
    clearError();
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 78,
        maxWidth: 512,
        maxHeight: 512,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        await _apiService.aggiornaAvatarUtente(_utente.nickname, base64String);
        _fotoLocaleFile = null;
        _utente = _utente.copyWith(avatarUrl: base64String);
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('Exception: ', '');
      setError(cleanMsg);
      rethrow;
    }
  }

  Future<void> impostaAvatarUrl(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return;

    clearError();
    try {
      await _apiService.aggiornaAvatarUtente(_utente.nickname, cleanUrl);
      _fotoLocaleFile = null;
      _utente = _utente.copyWith(avatarUrl: cleanUrl);
      notifyListeners();
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('Exception: ', '');
      setError(cleanMsg);
      rethrow;
    }
  }

  // --- TUTORIAL & GUIDA ---
  Future<void> concludiTutorial({required bool giaRiscattato}) async {
    _haGiaRiscattatoPremio = true;
    notifyListeners();

    try {
      await _apiService.segnaGuidaRegoleCompletata(awardXp: !giaRiscattato);
      await caricaProfiloAggiornato();
    } catch (_) {}
  }

  Future<void> saltaTutorialDefinitivamente() async {
    try {
      await _apiService.segnaGuidaRegoleCompletata(awardXp: false);
      _utente = _utente.copyWith(haVistoGuida: true);
      notifyListeners();
    } catch (_) {}
  }

  // --- LOGOUT ---
  Future<void> logout() async {
    await _apiService.logout();
  }

  // --- ELIMINAZIONE ACCOUNT ---
  Future<bool> eliminaAccount() async {
    setLoading(true);
    try {
      final success = await _apiService.eliminaAccount(
        utenteId: _utente.id,
        nickname: _utente.nickname,
        nome: _utente.nome,
      );
      return success;
    } finally {
      setLoading(false);
    }
  }

  // --- BLOCCO & SBLOCCO UTENTI (Apple UGC 1.2) ---
  bool get isCloudAdmin =>
      _utente.nickname.trim().toLowerCase() == 'cloud' ||
      _utente.nome.trim().toLowerCase() == 'cloud';

  Future<String?> verificaEventoAttivoInComune(String targetNick) async {
    return await _apiService.verificaEventoAttivoInComune(targetNick);
  }

  Future<bool> bloccaUtente(String targetNick) async {
    final cleanTarget = targetNick.trim();
    final ok = await _apiService.bloccaUtente(targetNick);
    if (ok) {
      final currentBloccati = List<String>.from(_utente.utentiBloccati);
      if (!currentBloccati.any((b) => b.toLowerCase() == cleanTarget.toLowerCase())) {
        currentBloccati.add(cleanTarget);
      }
      final currentAmici = List<String>.from(_utente.amici);
      currentAmici.removeWhere((a) => a.toLowerCase() == cleanTarget.toLowerCase());
      _utente = _utente.copyWith(utentiBloccati: currentBloccati, amici: currentAmici);
      notifyListeners();
      await caricaProfiloAggiornato();
    }
    return ok;
  }

  Future<bool> sbloccaUtente(String targetNick) async {
    final cleanTarget = targetNick.trim();
    // Aggiornamento ISTANTANEO in-memory (zero latenza UI)
    final currentBloccati = List<String>.from(_utente.utentiBloccati);
    currentBloccati.removeWhere((b) => b.toLowerCase() == cleanTarget.toLowerCase());
    final currentAmici = List<String>.from(_utente.amici);
    if (!currentAmici.any((a) => a.toLowerCase() == cleanTarget.toLowerCase())) {
      currentAmici.add(cleanTarget);
    }
    _utente = _utente.copyWith(utentiBloccati: currentBloccati, amici: currentAmici);
    notifyListeners();

    try {
      final ok = await _apiService.sbloccaUtente(targetNick);
      if (ok) {
        await caricaProfiloAggiornato();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<List<String>> getUtentiBloccati() async {
    return await _apiService.getUtentiBloccati();
  }

  // --- SEGNALAZIONI & MODERAZIONE ---
  Future<bool> inviaSegnalazione({
    required String segnalato,
    required String motivo,
    String dettagli = '',
  }) async {
    return await _apiService.inviaSegnalazione(
      segnalato: segnalato,
      motivo: motivo,
      dettagli: dettagli,
    );
  }

  Future<List<Map<String, dynamic>>> getSegnalazioni() async {
    return await _apiService.getSegnalazioni();
  }

  Future<bool> gestisciSegnalazione({
    required String segnalazioneId,
    required String azione,
    required String segnalato,
  }) async {
    return await _apiService.gestisciSegnalazione(
      segnalazioneId: segnalazioneId,
      azione: azione,
      segnalato: segnalato,
    );
  }
}
