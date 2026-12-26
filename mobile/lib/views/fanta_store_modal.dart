import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fanta_store_catalog.dart';
import '../models/utente.dart';
import '../services/admob_service.dart';
import '../services/api_service.dart';
import '../widgets/acid_night_icons.dart';
import '../widgets/app_toast.dart';
import '../widgets/fanta_store_widgets.dart';
import '../widgets/no_ads_vip_modal.dart';
import 'fanta_spicci_shop_modal.dart';

enum FantaModalMode {
  negozio,
  armadietto,
}

class FantaStoreModal extends StatefulWidget {
  final FantaModalMode mode;
  final VoidCallback? onProfileUpdated;

  const FantaStoreModal({
    super.key,
    this.mode = FantaModalMode.negozio,
    this.onProfileUpdated,
  });

  static Future<void> mostra(
    BuildContext context, {
    FantaModalMode mode = FantaModalMode.negozio,
    VoidCallback? onProfileUpdated,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (_) => FantaStoreModal(
        mode: mode,
        onProfileUpdated: onProfileUpdated,
      ),
    );
  }

  @override
  State<FantaStoreModal> createState() => _FantaStoreModalState();
}

class _FantaStoreModalState extends State<FantaStoreModal> {
  final ApiService _apiService = ApiService();

  FantaStoreCategory _selectedCategory = FantaStoreCategory.accessorio;
  String? _previewItemId;
  bool _isBusy = false;
  bool _isLoadingVideo = false;

  bool get _isNegozio => widget.mode == FantaModalMode.negozio;
  Utente get _utente => _apiService.currentUser ?? _apiService.getCurrentUser();
  bool get _isOfficialTester => TesterHelper.isOfficialTester(_utente.nickname);

  bool _possiedeOggetto(FantaStoreItem item, Utente u) {
    if (item.founderOnly) {
      return TesterHelper.founderTagIdForNickname(u.nickname) == item.id;
    }
    if (item.vipOnly) {
      return u.isNoAds;
    }
    return u.inventarioStore.contains(item.id);
  }

  bool _isEquipaggiato(FantaStoreItem item, Utente u) {
    switch (item.categoria) {
      case FantaStoreCategory.accessorio:
        return u.accessorioEquipaggiato == item.id;
      case FantaStoreCategory.cornice:
        return u.corniceEquipaggiata == item.id;
      case FantaStoreCategory.targhetta:
        return u.targhettaEquipaggiata == item.id;
    }
  }

  Future<void> _guardaSpotPerFantaSpicci() async {
    if (_isLoadingVideo || _isBusy) return;
    final u = _utente;
    if (u.rewardedAdsToday >= 5) {
      AppToast.showInfo(
        context,
        'Limite giornaliero raggiunto',
        'Hai già ottenuto tutti i 50 FantaSpicci video di oggi (5/5). Torna domani!',
      );
      return;
    }

    setState(() => _isLoadingVideo = true);
    final earned = await AdMobService.instance.showRewardedVideoForXp(
      onError: (msg) {
        if (mounted) {
          AppToast.showWarning(context, 'Spot non disponibile', msg);
        }
      },
    );

    if (!mounted) return;
    if (!earned) {
      setState(() => _isLoadingVideo = false);
      return;
    }

    final res = await _apiService.riscattaPremioSpot();
    if (!mounted) return;
    setState(() => _isLoadingVideo = false);
    widget.onProfileUpdated?.call();

    if (res.success) {
      AppToast.showSuccess(
        context,
        '+${res.deltaFantaSpicci} FantaSpicci accreditati!',
        res.remainingToday > 0
            ? 'Accreditati nel tuo portafoglio! Ti restano ${res.remainingToday} video oggi.'
            : 'Hai completato tutti i 5 bonus video di oggi (+50 FantaSpicci)!',
        const Duration(seconds: 4),
      );
    } else if (res.error != null) {
      AppToast.showWarning(context, 'Attenzione', res.error!);
    }
  }

  Future<void> _confermaEdAcquista(FantaStoreItem item) async {
    if (_isBusy) return;
    final u = _utente;
    final bool testerActive = _isOfficialTester && u.isStoreTesterActive;

    if (!testerActive && u.livello < item.livelloRichiesto) {
      AppToast.showInfo(
        context,
        'Oggetto Bloccato (Livello ${item.livelloRichiesto})',
        'Si sblocca al Livello ${item.livelloRichiesto}! Gioca eventi e vota regole con gli amici per salire di livello.',
        const Duration(seconds: 4),
      );
      return;
    }

    if (u.fantaSpicci < item.prezzo) {
      final mancanti = item.prezzo - u.fantaSpicci;
      AppToast.showWarning(
        context,
        'FantaSpicci insufficienti',
        testerActive
            ? 'Ti mancano $mancanti FantaSpicci di test! Usa il tasto "+500 FS" nel pannello Tester qui sopra.'
            : 'Ti mancano $mancanti FantaSpicci! Guarda uno spot video qui sopra o conquista il podio negli eventi.',
        const Duration(seconds: 4),
      );
      return;
    }

    final int costoEffettivo = item.prezzo;
    final int saldoDopo = (u.fantaSpicci - costoEffettivo) < 0 ? 0 : (u.fantaSpicci - costoEffettivo);

    final bool? confermato = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: item.primaryColor.withValues(alpha: 0.75), width: 1.5),
        ),
        title: Row(
          children: [
            const FantaNegozioIcon(size: 27),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Conferma Acquisto',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF160F2E), Color(0xFF100B20)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF493B73)),
              ),
              child: Column(
                children: [
                  FantaStoreItemVisualPreview(item: item, size: 60),
                  const SizedBox(height: 11),
                  Text(
                    item.nome,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.descrizione,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Prezzo:', style: GoogleFonts.inter(color: const Color(0xFFD8D2EE), fontSize: 13)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FantaCoinIcon(size: 17),
                    const SizedBox(width: 5),
                    Text(
                      '${item.prezzo} FantaSpicci',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFFCEFF32),
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Saldo dopo l\'acquisto:', style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12)),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FantaCoinIcon(size: 15),
                    const SizedBox(width: 4),
                    Text(
                      '$saldoDopo FS',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF35E08A),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB547).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFFFFB547).withValues(alpha: 0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.info_outline_rounded, color: Color(0xFFFFB547), size: 17),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'L\'acquisto è definitivo e non può essere annullato. Dopo la conferma troverai "${item.nome}" nel tuo Armadietto per indossarlo quando vuoi!',
                      style: GoogleFonts.inter(
                        color: const Color(0xFFE5FF8A),
                        fontSize: 11.3,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: Text(
              'ANNULLA',
              style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w600),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFCEFF32),
              foregroundColor: const Color(0xFF100B20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              'CONFERMA ACQUISTO',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );

    if (confermato != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await _apiService.acquistaOggettoStore(item.id, autoEquip: false);
      if (!mounted) return;
      setState(() {
        _previewItemId = null;
      });
      widget.onProfileUpdated?.call();
      AppToast.showSuccess(
        context,
        'Acquisto Completato!',
        'Puoi vedere e indossare "${item.nome}" e tutti i tuoi oggetti nella voce "Il Mio Armadietto"!',
        const Duration(seconds: 4),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Acquisto non riuscito',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _equipaggiaORimuovi(FantaStoreItem item, {required bool rimuovi}) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.equipaggiaOggettoStore(
        categoria: item.categoriaWire,
        itemId: rimuovi ? '' : item.id,
      );
      if (!mounted) return;
      setState(() {
        _previewItemId = null;
      });
      widget.onProfileUpdated?.call();
      AppToast.showSuccess(
        context,
        rimuovi ? 'Oggetto Rimosso' : 'Look Aggiornato!',
        rimuovi
            ? 'Hai tolto "${item.nome}".'
            : 'Ora indossi "${item.nome}" — tutti i giocatori lo vedranno!',
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Errore Armadietto',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _rimuoviCategoria(String categoriaWire, String label) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.equipaggiaOggettoStore(categoria: categoriaWire, itemId: '');
      if (!mounted) return;
      setState(() {
        _previewItemId = null;
      });
      widget.onProfileUpdated?.call();
      AppToast.showInfo(context, 'Rimosso', '$label rimosso dal tuo profilo.');
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'Errore', e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _toggleModalitaTester(bool attivo) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.eseguiAzioneTesterStore('toggle_tester', attivo: attivo);
      if (!mounted) return;
      setState(() {
        _previewItemId = null;
      });
      widget.onProfileUpdated?.call();
      AppToast.showSuccess(
        context,
        attivo ? 'Modalità Tester ATTIVA' : 'Modalità Tester SPENTA',
        attivo
            ? 'Ora puoi sbloccare tutto o ricaricare FantaSpicci di test mantenendo visibili i prezzi reali!'
            : 'Ripristinati il tuo saldo FantaSpicci reale (più eventuale bonus VIP attivo) e il tuo inventario reale.',
        const Duration(seconds: 4),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'Errore Tester', e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _eseguiComandoTester(String azione, String msgSuccesso) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _apiService.eseguiAzioneTesterStore(azione);
      if (!mounted) return;
      setState(() {
        _previewItemId = null;
      });
      widget.onProfileUpdated?.call();
      AppToast.showSuccess(context, 'Tester Negozio', msgSuccesso);
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'Errore Tester', e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = _utente;
    final previewItem = _previewItemId != null ? FantaStoreCatalog.byId[_previewItemId!] : null;

    final String liveAccessorio = (previewItem?.categoria == FantaStoreCategory.accessorio)
        ? previewItem!.id
        : u.accessorioEquipaggiato;
    final String liveCornice = (previewItem?.categoria == FantaStoreCategory.cornice)
        ? previewItem!.id
        : u.corniceEquipaggiata;
    final String liveTarghetta = (previewItem?.categoria == FantaStoreCategory.targhetta)
        ? previewItem!.id
        : u.targhettaEquipaggiata;

    final String avatarUrl = u.avatarUrl.isNotEmpty
        ? u.avatarUrl
        : _apiService.getAvatarPerUtente(u.nickname);

    final List<FantaStoreItem> displayedItems = _isNegozio
        ? FantaStoreCatalog.storeByCategory(_selectedCategory)
        : FantaStoreCatalog.byCategory(_selectedCategory)
            .where((item) => _possiedeOggetto(item, u))
            .toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.91,
      decoration: const BoxDecoration(
        color: Color(0xFF100B20),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Color(0xFFCEFF32), width: 1.6)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF5D4E89),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // HEADER CON SALDO FANTASPICCI & CHIUDI
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      _isNegozio
                          ? const FantaNegozioIcon(size: 27)
                          : const FantaArmadiettoIcon(size: 27),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _isNegozio ? 'Negozio' : 'Il Mio Armadietto',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B1433),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF493B73)),
                        ),
                        child: Text(
                          'Liv. ${u.livello}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF55C7FF),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () async {
                    await FantaSpicciShopModal.mostra(
                      context,
                      openedFromStoreMode: widget.mode,
                      onBalanceUpdated: () {
                        if (mounted) setState(() {});
                        widget.onProfileUpdated?.call();
                      },
                    );
                    if (mounted) setState(() {});
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: FantaSpicciBadge(amount: u.fantaSpicci, fontSize: 13),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                ),
              ],
            ),
          ),

          // ANTEPRIMA LIVE DEL PROFILO GIOCATORE (Mostra sempre al massimo 1 Targhetta!)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF211740), Color(0xFF120C24)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: previewItem != null
                    ? const Color(0xFFCEFF32).withValues(alpha: 0.78)
                    : const Color(0xFF493B73),
                width: previewItem != null ? 1.5 : 1.1,
              ),
            ),
            child: Row(
              children: [
                DecoratedUserAvatar(
                  avatarUrl: avatarUrl,
                  nickname: u.nickname,
                  radius: 30,
                  accessorioId: liveAccessorio,
                  corniceId: liveCornice,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '@${u.nickname}',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      if (liveTarghetta.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        UserTarghettaPill(targhettaId: liveTarghetta, compact: true),
                      ] else ...[
                        const SizedBox(height: 3),
                        Text(
                          _isNegozio
                              ? 'Tocca un oggetto del negozio per provarlo in anteprima!'
                              : 'Nessuna targhetta indossata — scegline una sotto!',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                        ),
                      ],
                      if (previewItem != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(Icons.visibility_rounded, size: 13.5, color: Color(0xFFCEFF32)),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Prova: ${previewItem.nome}',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFCEFF32),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => setState(() => _previewItemId = null),
                              child: Text(
                                'Ripristina',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  decoration: TextDecoration.underline,
                                  color: const Color(0xFFAAA1C7),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // INTERRUTTORE TESTER ON/OFF (VISIBILE ESCLUSIVAMENTE A CLOUD & ZIO GAB NEL NEGOZIO)
          if (_isNegozio && _isOfficialTester)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF211044).withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: u.isStoreTesterActive
                      ? const Color(0xFFCEFF32).withValues(alpha: 0.8)
                      : const Color(0xFF9A45FF).withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.science_rounded, color: Color(0xFFB99AFF), size: 19),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Modalità Tester Negozio (Cloud & Zio Gab)',
                              style: GoogleFonts.poppins(
                                fontSize: 11.2,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFFD7C6FF),
                              ),
                            ),
                            Text(
                              u.isStoreTesterActive
                                  ? 'ATTIVA: sblocca tutto o carica FS di test (prezzi reali sempre visibili)'
                                  : 'SPENTA: saldo e oggetti reali attivi',
                              style: GoogleFonts.inter(
                                fontSize: 10.2,
                                color: u.isStoreTesterActive
                                    ? const Color(0xFFE5FF8A)
                                    : const Color(0xFFD8D2EE),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        height: 32,
                        child: Switch(
                          value: u.isStoreTesterActive,
                          activeThumbColor: const Color(0xFFCEFF32),
                          onChanged: _isBusy ? null : _toggleModalitaTester,
                        ),
                      ),
                    ],
                  ),
                  if (u.isStoreTesterActive) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _buildTesterChip(
                          leading: const Icon(Icons.lock_open_rounded, size: 13, color: Color(0xFF100B20)),
                          label: 'Sblocca Tutto',
                          color: const Color(0xFF35E08A),
                          textDark: true,
                          onTap: () => _eseguiComandoTester(
                            'sblocca_tutto',
                            'Tutti gli oggetti di test sono ora disponibili nel tuo Armadietto!',
                          ),
                        ),
                        _buildTesterChip(
                          leading: const FantaCoinIcon(size: 14),
                          label: '+500 FS',
                          color: const Color(0xFFCEFF32),
                          textDark: true,
                          onTap: () => _eseguiComandoTester(
                            'ricarica_spicci',
                            '+500 FantaSpicci di test aggiunti!',
                          ),
                        ),
                        _buildTesterChip(
                          leading: const Icon(Icons.refresh_rounded, size: 13, color: Colors.white),
                          label: 'Reset Test',
                          color: const Color(0xFF5D4E89),
                          onTap: () => _eseguiComandoTester(
                            'reset_tester',
                            'Inventario di test azzerato e saldo test riportato a 500 FS.',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          // FILTRI CATEGORIA 3D ACID NIGHT (ACCESSORI | CORNICI | TARGHETTE)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: _buildCategoryChip(
                    cat: FantaStoreCategory.accessorio,
                    icon: const Acid3dIcon(AcidNightAssets.vipCorona, size: 16),
                    label: 'Accessori',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildCategoryChip(
                    cat: FantaStoreCategory.cornice,
                    icon: const FantaFrameCategoryMiniIcon(size: 15),
                    label: 'Cornici',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildCategoryChip(
                    cat: FantaStoreCategory.targhetta,
                    icon: const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 16),
                    label: 'Targhette',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // CONTENUTO SCROLLABILE
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.of(context).padding.bottom + 24,
              ),
              children: [
                if (_isNegozio) ...[
                  _buildGuadagnaFantaSpicciBox(u),
                  const SizedBox(height: 12),
                ] else ...[
                  _buildSlotAttiviBar(u),
                  const SizedBox(height: 12),
                ],

                if (displayedItems.isEmpty)
                  _buildEmptyArmadiettoState()
                else
                  ...displayedItems.map((item) => _buildStoreItemCard(item, u)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTesterChip({
    required Widget leading,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool textDark = false,
  }) {
    return InkWell(
      onTap: _isBusy ? null : onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            leading,
            const SizedBox(width: 4.5),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: textDark ? const Color(0xFF100B20) : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryChip({
    required FantaStoreCategory cat,
    required Widget icon,
    required String label,
  }) {
    final bool selected = _selectedCategory == cat;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = cat),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8.5, horizontal: 6),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF6E10F7), Color(0xFF3A087F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : const Color(0xFF1B1433),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? const Color(0xFFCEFF32) : const Color(0xFF493B73),
            width: selected ? 1.4 : 1.0,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF6E10F7).withValues(alpha: 0.35),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 5.5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : const Color(0xFFAAA1C7),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuadagnaFantaSpicciBox(Utente u) {
    final bool videoDone = u.rewardedAdsToday >= 5;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1B1433),
            const Color(0xFF6E10F7).withValues(alpha: 0.24),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const FantaCoinIcon(size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ottieni FantaSpicci Gratuiti',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF493B73)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 13.5),
                    const SizedBox(width: 4),
                    Text(
                      'Podio: 1°+25 • 2°+15 • 3°+10',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFCEFF32),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () async {
              await FantaSpicciShopModal.mostra(
                context,
                openedFromStoreMode: widget.mode,
                onBalanceUpdated: () {
                  if (mounted) setState(() {});
                  widget.onProfileUpdated?.call();
                },
              );
              if (mounted) setState(() {});
            },
            icon: u.dailyFreeFsClaimedToday
                ? const FantaCoinIcon(size: 19)
                : const Acid3dIcon(AcidNightAssets.regaloDaily, size: 20),
            label: Text(
              u.dailyFreeFsClaimedToday
                  ? 'SHOP FANTASPICCI (+20 FS Riscattati Oggi)'
                  : 'RISCATTA GRATIS +20 FS & SHOP FANTASPICCI',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 11.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: u.dailyFreeFsClaimedToday
                  ? const Color(0xFF100B20)
                  : const Color(0xFF35E08A),
              foregroundColor: u.dailyFreeFsClaimedToday
                  ? Colors.white
                  : const Color(0xFF100B20),
              side: BorderSide(
                color: u.dailyFreeFsClaimedToday
                    ? const Color(0xFFCEFF32).withValues(alpha: 0.65)
                    : const Color(0xFF6AF0AA),
              ),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: (_isLoadingVideo || videoDone) ? null : _guardaSpotPerFantaSpicci,
            icon: _isLoadingVideo
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF100B20)),
                  )
                : (videoDone
                    ? const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF35E08A))
                    : const Acid3dIcon(AcidNightAssets.ciakVideo, size: 20)),
            label: Text(
              videoDone
                  ? 'Tutti i 5 video di oggi completati (+50 FS)'
                  : 'Guarda 1 Video → +10 FantaSpicci (${u.rewardedAdsToday}/5 oggi)',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFCEFF32),
              foregroundColor: const Color(0xFF100B20),
              disabledBackgroundColor: const Color(0xFF493B73),
              disabledForegroundColor: const Color(0xFFAAA1C7),
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () async {
              await NoAdsVipModal.mostra(context);
              if (mounted) {
                setState(() {});
                widget.onProfileUpdated?.call();
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFFD54F).withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  const Acid3dIcon(AcidNightAssets.vipCorona, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      u.isNoAds
                          ? 'VIP No-Ads Attivo: Cornice VIP Gold e Targhetta VIP Club sbloccate nel tuo Armadietto!'
                          : 'VIP No-Ads (2,49 €/mese): +250 FantaSpicci ogni mese + Cornice & Targhetta VIP!',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFE5FF8A),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFFCEFF32), size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotAttiviBar(Utente u) {
    final acc = u.accessorioEquipaggiato.isNotEmpty ? FantaStoreCatalog.byId[u.accessorioEquipaggiato] : null;
    final cor = u.corniceEquipaggiata.isNotEmpty ? FantaStoreCatalog.byId[u.corniceEquipaggiata] : null;
    final tag = u.targhettaEquipaggiata.isNotEmpty ? FantaStoreCatalog.byId[u.targhettaEquipaggiata] : null;

    Widget buildSlotRow(Widget icon, String slotTitle, FantaStoreItem? item, String wire) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.5),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 7),
            Text(
              '$slotTitle: ',
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFFAAA1C7)),
            ),
            Expanded(
              child: Text(
                item?.nome ?? 'Nessuno',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: item != null ? Colors.white : const Color(0xFF8177A8),
                ),
              ),
            ),
            if (item != null)
              TextButton(
                onPressed: _isBusy ? null : () => _rimuoviCategoria(wire, slotTitle),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '✕ Togli',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF8A96),
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF493B73)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Look Attivo (max 1 Accessorio + 1 Cornice + 1 Targhetta):',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFCEFF32),
            ),
          ),
          const SizedBox(height: 5),
          buildSlotRow(
            const Acid3dIcon(AcidNightAssets.vipCorona, size: 15),
            'Accessorio',
            acc,
            'accessorio',
          ),
          buildSlotRow(
            const FantaFrameCategoryMiniIcon(size: 14),
            'Cornice',
            cor,
            'cornice',
          ),
          buildSlotRow(
            const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 15),
            'Targhetta',
            tag,
            'targhetta',
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyArmadiettoState() {
    final onProfileUpdatedCb = widget.onProfileUpdated;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF493B73)),
      ),
      child: Column(
        children: [
          const FantaArmadiettoIcon(size: 56),
          const SizedBox(height: 10),
          Text(
            'Nessun oggetto in questa categoria',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Non hai ancora sbloccato oggetti qui. Apri il "Negozio" per acquistarli con i tuoi FantaSpicci!',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFFAAA1C7)),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () {
              final nav = Navigator.of(context);
              final rootCtx = nav.context;
              nav.pop();
              Future.microtask(() {
                if (rootCtx.mounted) {
                  FantaStoreModal.mostra(
                    rootCtx,
                    mode: FantaModalMode.negozio,
                    onProfileUpdated: onProfileUpdatedCb,
                  );
                }
              });
            },
            icon: const FantaNegozioIcon(size: 20),
            label: Text(
              'APRI IL NEGOZIO',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFCEFF32),
              foregroundColor: const Color(0xFF100B20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoreItemCard(FantaStoreItem item, Utente u) {
    final bool posseduto = _possiedeOggetto(item, u);
    final bool equipaggiato = _isEquipaggiato(item, u);
    final bool testerActive = _isOfficialTester && u.isStoreTesterActive;
    final bool lockedByLevel = !testerActive && !posseduto && u.livello < item.livelloRichiesto;
    final bool isPreviewing = _previewItemId == item.id;

    return GestureDetector(
      onTap: () {
        setState(() {
          _previewItemId = isPreviewing ? null : item.id;
        });
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF21183E), Color(0xFF16102B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(17),
          border: Border.all(
            color: (!_isNegozio && equipaggiato)
                ? const Color(0xFF35E08A)
                : (isPreviewing
                    ? const Color(0xFFCEFF32)
                    : item.primaryColor.withValues(alpha: 0.40)),
            width: ((!_isNegozio && equipaggiato) || isPreviewing) ? 1.6 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF080512).withValues(alpha: 0.45),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    item.primaryColor.withValues(alpha: 0.18),
                    const Color(0xFF100B20),
                  ],
                  radius: 0.9,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: item.primaryColor.withValues(alpha: 0.45),
                ),
              ),
              child: FantaStoreItemVisualPreview(
                item: item,
                size: 46,
                compactTarghettaEmblem: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        item.nome,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                        decoration: BoxDecoration(
                          color: item.rarColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: item.rarColor.withValues(alpha: 0.55)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (item.founderOnly || item.vipOnly) ...[
                              const Acid3dIcon(AcidNightAssets.vipCorona, size: 11),
                              const SizedBox(width: 3.5),
                            ],
                            Text(
                              item.founderOnly
                                  ? 'FONDATORE'
                                  : (item.vipOnly
                                      ? 'VIP'
                                      : 'Liv. ${item.livelloRichiesto} • ${item.rarLabel}'),
                              style: GoogleFonts.poppins(
                                fontSize: 9.2,
                                fontWeight: FontWeight.w700,
                                color: item.rarColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3.5),
                  Text(
                    item.descrizione,
                    style: GoogleFonts.inter(
                      fontSize: 11.2,
                      color: const Color(0xFFAAA1C7),
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _isNegozio
                ? _buildNegozioActionButton(
                    item: item,
                    posseduto: posseduto,
                    lockedByLevel: lockedByLevel,
                  )
                : _buildArmadiettoActionButton(
                    item: item,
                    equipaggiato: equipaggiato,
                  ),
          ],
        ),
      ),
    );
  }

  /// Pulsante azione nel NEGOZIO: mostra SEMPRE il prezzo reale con l'icona 3D FantaSpicci!
  Widget _buildNegozioActionButton({
    required FantaStoreItem item,
    required bool posseduto,
    required bool lockedByLevel,
  }) {
    if (posseduto) {
      return Container(
        constraints: const BoxConstraints(minWidth: 88),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF064532).withValues(alpha: 0.38),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.72)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF6AF0AA)),
                const SizedBox(width: 3.5),
                Text(
                  'Sbloccato',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF6AF0AA),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FantaCoinIcon(size: 12),
                const SizedBox(width: 3.5),
                Text(
                  '${item.prezzo} FS',
                  style: GoogleFonts.poppins(
                    fontSize: 9.8,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFAAA1C7),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (lockedByLevel) {
      return OutlinedButton(
        onPressed: () => _confermaEdAcquista(item),
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFF5D4E89)),
          backgroundColor: const Color(0xFF100B20),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          minimumSize: const Size(88, 40),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 11.5, color: Color(0xFFAAA1C7)),
                const SizedBox(width: 3.5),
                Text(
                  'Liv. ${item.livelloRichiesto}',
                  style: GoogleFonts.poppins(
                    fontSize: 10.2,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFAAA1C7),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FantaCoinIcon(size: 13),
                const SizedBox(width: 3.5),
                Text(
                  '${item.prezzo}',
                  style: GoogleFonts.poppins(
                    fontSize: 10.8,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFCEFF32),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return ElevatedButton(
      onPressed: _isBusy ? null : () => _confermaEdAcquista(item),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFCEFF32),
        foregroundColor: const Color(0xFF100B20),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        minimumSize: const Size(88, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'COMPRA',
            style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 1),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FantaCoinIcon(size: 14),
              const SizedBox(width: 4),
              Text(
                '${item.prezzo}',
                style: GoogleFonts.poppins(fontSize: 11.4, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Pulsante azione nell'ARMADIETTO: permette di indossare, sostituire o togliere
  Widget _buildArmadiettoActionButton({
    required FantaStoreItem item,
    required bool equipaggiato,
  }) {
    return ElevatedButton(
      onPressed: _isBusy ? null : () => _equipaggiaORimuovi(item, rimuovi: equipaggiato),
      style: ElevatedButton.styleFrom(
        backgroundColor: equipaggiato ? const Color(0xFF064532) : const Color(0xFF35E08A),
        foregroundColor: equipaggiato ? Colors.white : const Color(0xFF100B20),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        minimumSize: const Size(88, 38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: equipaggiato
              ? const BorderSide(color: Color(0xFF6AF0AA))
              : BorderSide.none,
        ),
      ),
      child: Text(
        equipaggiato ? '✓ TOGLI' : 'INDOSSA',
        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }
}
