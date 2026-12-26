import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fanta_store_catalog.dart';
import '../models/utente.dart';
import '../services/admob_service.dart';
import '../services/api_service.dart';
import '../services/subscription_service.dart';
import '../widgets/app_toast.dart';
import '../widgets/acid_night_icons.dart';
import '../widgets/fanta_store_widgets.dart';
import 'fanta_store_modal.dart';

class FantaSpicciShopModal extends StatefulWidget {
  final VoidCallback? onBalanceUpdated;
  final FantaModalMode? openedFromStoreMode;

  const FantaSpicciShopModal({
    super.key,
    this.onBalanceUpdated,
    this.openedFromStoreMode,
  });

  static Future<void> mostra(
    BuildContext context, {
    VoidCallback? onBalanceUpdated,
    FantaModalMode? openedFromStoreMode,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (_) => FantaSpicciShopModal(
        onBalanceUpdated: onBalanceUpdated,
        openedFromStoreMode: openedFromStoreMode,
      ),
    );
  }

  @override
  State<FantaSpicciShopModal> createState() => _FantaSpicciShopModalState();
}

class _FantaSpicciShopModalState extends State<FantaSpicciShopModal> {
  final ApiService _apiService = ApiService();
  final SubscriptionService _subService = SubscriptionService.instance;

  bool _isClaimingDaily = false;
  bool _isLoadingVideo = false;
  bool _isTesterBuying = false;
  Timer? _countdownTimer;

  Utente get _utente => _apiService.currentUser ?? _apiService.getCurrentUser();
  bool get _isOfficialTester => TesterHelper.isOfficialTester(_utente.nickname);

  @override
  void initState() {
    super.initState();
    _subService.initialize();
    _subService.clearStatusMessage();
    _subService.addListener(_onSubChanged);
    _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  void _onSubChanged() {
    if (!mounted) return;
    final msg = _subService.lastStatusMessage;
    if (msg != null && msg.isNotEmpty) {
      if (_subService.lastStatusIsError) {
        AppToast.showWarning(context, 'Shop FantaSpicci', msg, const Duration(seconds: 4));
      } else {
        AppToast.showSuccess(context, 'Shop FantaSpicci', msg, const Duration(seconds: 4));
      }
      _subService.clearStatusMessage();
      widget.onBalanceUpdated?.call();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _subService.removeListener(_onSubChanged);
    super.dispose();
  }

  String _calcolaTempoAllaMezzanotte() {
    final now = DateTime.now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    final diff = nextMidnight.difference(now);
    final hh = diff.inHours;
    final mm = diff.inMinutes % 60;
    if (hh <= 0) {
      return '${mm <= 0 ? 1 : mm} min';
    }
    return '${hh}h ${mm.toString().padLeft(2, '0')}m';
  }

  Future<void> _riscattaBonusMezzanotte() async {
    if (_isClaimingDaily) return;
    setState(() => _isClaimingDaily = true);
    try {
      final res = await _apiService.riscattaBonusGiornalieroFs();
      if (!mounted) return;
      setState(() {});
      widget.onBalanceUpdated?.call();
      AppToast.showSuccess(
        context,
        '🎁 +${res.deltaFantaSpicci} FantaSpicci Riscattati!',
        'Il tuo regalo giornaliero è stato aggiunto al portafoglio! Torna domani dopo la mezzanotte.',
        const Duration(seconds: 4),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showWarning(
          context,
          'Regalo Giornaliero',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isClaimingDaily = false);
    }
  }

  Future<void> _guardaSpotPerFantaSpicci() async {
    if (_isLoadingVideo) return;
    final u = _utente;
    if (u.rewardedAdsToday >= 5) {
      AppToast.showInfo(
        context,
        'Limite giornaliero raggiunto 🎬',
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
    widget.onBalanceUpdated?.call();

    if (res.success) {
      AppToast.showSuccess(
        context,
        '🪙 +${res.deltaFantaSpicci} FantaSpicci!',
        res.remainingToday > 0
            ? 'Accreditati nel tuo portafoglio! Ti restano ${res.remainingToday} video oggi.'
            : 'Hai completato tutti i 5 bonus video di oggi (+50 FantaSpicci)!',
        const Duration(seconds: 4),
      );
    } else if (res.error != null) {
      AppToast.showWarning(context, 'Attenzione', res.error!);
    }
  }

  Future<void> _acquistaPacchetto(FantaSpicciPackSpec pack) async {
    final u = _utente;
    final bool testerActive = _isOfficialTester && u.isStoreTesterActive;

    if (testerActive) {
      if (_isTesterBuying) return;
      setState(() => _isTesterBuying = true);
      try {
        final res = await _apiService.acquistaPacchettoFantaSpicci(
          productId: pack.productId,
          platform: 'tester_preview',
        );
        if (!mounted) return;
        setState(() {});
        widget.onBalanceUpdated?.call();
        AppToast.showSuccess(
          context,
          '🧪 Simulazione Tester (+${res.deltaFantaSpicci} FS)',
          'Pacchetto di test accreditato! Spegnendo l\'interruttore Tester tornerai al tuo saldo reale.',
          const Duration(seconds: 4),
        );
      } catch (e) {
        if (mounted) {
          AppToast.showError(
            context,
            'Errore Simulazione',
            e.toString().replaceAll('Exception: ', ''),
          );
        }
      } finally {
        if (mounted) setState(() => _isTesterBuying = false);
      }
      return;
    }

    await _subService.buyFantaSpicciPack(pack);
  }

  String _formatNumber(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    final buf = StringBuffer();
    int count = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      buf.write(s[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buf.write('.');
      }
    }
    return buf.toString().split('').reversed.join();
  }

  void _apriNegozioPersonalizzazioni() {
    if (widget.openedFromStoreMode == FantaModalMode.negozio) {
      Navigator.of(context).pop();
      return;
    }
    final nav = Navigator.of(context);
    final rootCtx = nav.context;
    final cb = widget.onBalanceUpdated;
    nav.pop();
    if (widget.openedFromStoreMode == FantaModalMode.armadietto) {
      nav.pop();
    }
    Future.microtask(() {
      if (rootCtx.mounted) {
        FantaStoreModal.mostra(
          rootCtx,
          mode: FantaModalMode.negozio,
          onProfileUpdated: cb,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = _utente;
    final bool dailyClaimed = u.dailyFreeFsClaimedToday;
    final bool videoDone = u.rewardedAdsToday >= 5;
    final bool testerActive = _isOfficialTester && u.isStoreTesterActive;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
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

          // HEADER
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 12, 6),
            child: Row(
              children: [
                const FantaCoinIcon(size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Shop FantaSpicci',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                FantaSpicciBadge(amount: u.fantaSpicci, fontSize: 13),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                ),
              ],
            ),
          ),

          // ACCESSO DIRETTO BEN VISIBILE AL NEGOZIO PERSONALIZZAZIONI
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: InkWell(
              onTap: _apriNegozioPersonalizzazioni,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF3A1278), Color(0xFF1F1342)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFCEFF32), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6E10F7).withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFF100B20),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.75),
                          width: 1.2,
                        ),
                      ),
                      child: const FantaNegozioIcon(size: 30),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Negozio Personalizzazioni',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Accessori, Cornici e Targhette per il tuo profilo',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFFD8D2EE),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFCEFF32),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFCEFF32).withValues(alpha: 0.35),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.openedFromStoreMode == FantaModalMode.negozio
                                ? 'TORNA'
                                : 'NEGOZIO',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF100B20),
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: Color(0xFF100B20),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                6,
                16,
                MediaQuery.of(context).padding.bottom + 24,
              ),
              children: [
                // 1. REGALO GIORNALIERO GRATUITO (+20 FS OGNI MEZZANOTTE)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: dailyClaimed
                          ? [const Color(0xFF1B1433), const Color(0xFF100B20)]
                          : [
                              const Color(0xFFFFB547).withValues(alpha: 0.25),
                              const Color(0xFF6E10F7).withValues(alpha: 0.28),
                            ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: dailyClaimed
                          ? const Color(0xFF493B73)
                          : const Color(0xFFCEFF32),
                      width: dailyClaimed ? 1.1 : 1.6,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            padding: const EdgeInsets.all(6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF100B20),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: dailyClaimed
                                    ? const Color(0xFF35E08A)
                                    : const Color(0xFFCEFF32),
                              ),
                            ),
                            child: dailyClaimed
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: Color(0xFF35E08A),
                                    size: 26,
                                  )
                                : const Acid3dIcon(AcidNightAssets.regaloDaily, size: 32),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'REGALO GIORNALIERO GRATUITO',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: dailyClaimed
                                        ? const Color(0xFF6AF0AA)
                                        : const Color(0xFFCEFF32),
                                    letterSpacing: 0.4,
                                  ),
                                ),
                                Text(
                                  dailyClaimed
                                      ? 'Prossimi +20 FS disponibili a mezzanotte (tra ${_calcolaTempoAllaMezzanotte()})'
                                      : 'Ogni giorno a mezzanotte 20 FantaSpicci in regalo per te!',
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: const Color(0xFFD8D2EE),
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: (dailyClaimed || _isClaimingDaily)
                            ? null
                            : _riscattaBonusMezzanotte,
                        icon: _isClaimingDaily
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Color(0xFF100B20),
                                ),
                              )
                            : Icon(
                                dailyClaimed ? Icons.schedule_rounded : Icons.redeem_rounded,
                                size: 19,
                              ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                dailyClaimed
                                    ? 'GIÀ RISCATTATO OGGI • TORNA A MEZZANOTTE'
                                    : 'RISCATTA GRATIS +20 FANTASPICCI',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (!dailyClaimed) ...[
                              const SizedBox(width: 6),
                              const FantaCoinIcon(size: 16),
                            ],
                          ],
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFCEFF32),
                          foregroundColor: const Color(0xFF100B20),
                          disabledBackgroundColor: const Color(0xFF493B73),
                          disabledForegroundColor: const Color(0xFFAAA1C7),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. SPOT VIDEO VOLONTARI (+10 FS, MAX 5/GIORNO)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1433),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF493B73)),
                  ),
                  child: Row(
                    children: [
                      const Acid3dIcon(AcidNightAssets.ciakVideo, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Spot Video Gratuito (+10 FS)',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              videoDone
                                  ? 'Completati tutti i 5 video di oggi (+50 FS)'
                                  : 'Guardati oggi: ${u.rewardedAdsToday}/5',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFFAAA1C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: (_isLoadingVideo || videoDone)
                            ? null
                            : _guardaSpotPerFantaSpicci,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6E10F7),
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: const Color(0xFF493B73),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoadingVideo
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                videoDone ? '5/5 ✅' : 'GUARDA',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // 3. PACCHETTI SHOP FANTASPICCI A PAGAMENTO
                Row(
                  children: [
                    Text(
                      'PACCHETTI FANTASPICCI',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFCEFF32),
                        letterSpacing: 0.6,
                      ),
                    ),
                    const Spacer(),
                    if (testerActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6E10F7).withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFB99AFF)),
                        ),
                        child: Text(
                          '🧪 MODALITÀ TESTER ATTIVA',
                          style: GoogleFonts.poppins(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFD7C6FF),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                ...SubscriptionService.fantaSpicciPacks.map((pack) => _buildPackCard(pack)),

                const SizedBox(height: 8),
                Text(
                  'Acquisti una-tantum elaborati in sicurezza tramite Apple App Store / Google Play Store. I FantaSpicci acquistati vengono accreditati istantaneamente e non hanno alcuna scadenza.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: const Color(0xFF8177A8),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackCard(FantaSpicciPackSpec pack) {
    final bool isPopular = pack.productId == 'fs_pack_3000';
    final bool isLegendary = pack.productId == 'fs_pack_20000';
    final bool isBusyThis = (_subService.isProcessing &&
            _subService.activePurchasingProductId == pack.productId) ||
        _isTesterBuying;
    final String priceLabel = _subService.displayPriceForPack(pack);

    final Color accent = isLegendary
        ? const Color(0xFFFF4FB3)
        : (isPopular ? const Color(0xFFCEFF32) : const Color(0xFF55C7FF));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isLegendary
              ? [const Color(0xFF3A087F), const Color(0xFF1B1433)]
              : (isPopular
                  ? [const Color(0xFF1B1433), const Color(0xFF211044)]
                  : [const Color(0xFF1B1433), const Color(0xFF100B20)]),
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: (isPopular || isLegendary)
              ? accent.withValues(alpha: 0.85)
              : const Color(0xFF493B73),
          width: (isPopular || isLegendary) ? 1.5 : 1.1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF100B20),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.5)),
            ),
            child: Image.asset(
              pack.assetPath,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: accent.withValues(alpha: 0.5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLegendary) ...[
                        const Acid3dIcon(AcidNightAssets.vipCorona, size: 11.5),
                        const SizedBox(width: 4),
                      ] else if (isPopular) ...[
                        Icon(Icons.bolt_rounded, size: 12, color: accent),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        pack.badgeLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const FantaCoinIcon(size: 17),
                    const SizedBox(width: 5.5),
                    Flexible(
                      child: Text(
                        '${_formatNumber(pack.fantaSpicci)} FantaSpicci',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: (_subService.isProcessing || _isTesterBuying)
                ? null
                : () => _acquistaPacchetto(pack),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFCEFF32),
              foregroundColor: const Color(0xFF100B20),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
              minimumSize: const Size(88, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: isBusyThis
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Color(0xFF100B20),
                    ),
                  )
                : Text(
                    priceLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
