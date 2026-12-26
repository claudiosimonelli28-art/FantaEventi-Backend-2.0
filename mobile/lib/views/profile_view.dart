import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/utente.dart';
import '../services/api_service.dart';
import '../services/push_notification_service.dart';
import '../widgets/avatar_helper.dart';
import '../widgets/vip_badge.dart';
import 'login_view.dart';
import '../viewmodels/profile_view_model.dart';
import '../services/tutorial_controller.dart';
import '../widgets/tutorial_spotlight_overlay.dart';
import '../widgets/app_toast.dart';
import '../widgets/context_info_modal.dart';
import '../widgets/fanta_store_widgets.dart';
import '../widgets/acid_night_icons.dart';
import '../widgets/no_ads_vip_modal.dart';
import '../services/admob_service.dart';
import 'fanta_spicci_shop_modal.dart';
import 'gdpr_privacy_view.dart';

class ProfileView extends StatefulWidget {
  final bool openModerationOnStart;
  final bool openFriendsOnStart;

  const ProfileView({
    super.key,
    this.openModerationOnStart = false,
    this.openFriendsOnStart = false,
  });

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final ProfileViewModel _viewModel = ProfileViewModel();
  final _codiceAmicoInputController = TextEditingController();
  bool _isLoggingOut = false;

  Future<void> _eseguiLogout([BuildContext? modalContext]) async {
    if (_isLoggingOut) return;
    _isLoggingOut = true;

    if (modalContext != null && modalContext.mounted) {
      Navigator.of(modalContext).pop();
    }

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1433),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF493B73)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(color: Color(0xFF8B6CFF)),
                const SizedBox(height: 18),
                Text(
                  'Disconnessione in corso...',
                  style: GoogleFonts.poppins(color: Colors.white, fontSize: 13, decoration: TextDecoration.none),
                ),
              ],
            ),
          ),
        ),
      );
    }

    try {
      await _viewModel.logout();
    } catch (_) {}

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    _viewModel.inizializza();
    if (widget.openModerationOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mostraModalCentroModerazione();
        }
      });
    } else if (widget.openFriendsOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mostraModalAmici();
        }
      });
    }
  }

  @override
  void dispose() {
    _codiceAmicoInputController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _inviaRichiestaAmicizia() async {
    final code = _codiceAmicoInputController.text.trim();
    if (code.isEmpty) return;

    try {
      await _viewModel.inviaRichiestaAmicizia(code);
      _codiceAmicoInputController.clear();
      if (!mounted) return;
      AppToast.showSuccess(
        context,
        'Richiesta Inviata 👥',
        'Richiesta di amicizia inviata con successo!',
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(
        context,
        'Errore invio richiesta',
        e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  void _concludiTutorial() async {
    final bool giaRiscattato = _viewModel.haGiaRiscattatoPremio || ApiService().hasRedeemedTutorialLocally;
    final int userLevel = _viewModel.utente.livello;
    final String badgeAwarded = userLevel >= 2 ? '🎓 Pioniero FantaEventi' : '🌱 Recluta FantaEventi';

    // 1. Rimuovi il banner immediatamente: zero attese
    TutorialController.instance.completeTutorial(context);

    // 2. Salva in background senza bloccare la UI tramite ViewModel
    _viewModel.concludiTutorial(giaRiscattato: giaRiscattato);

    // 3. Mostra subito la modale celebrativa
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFCEFF32), width: 2),
        ),
        title: Column(
          children: [
            const Text('🏆', style: TextStyle(fontSize: 44)),
            const SizedBox(height: 8),
            Text(
              'TUTORIAL COMPLETATO!',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                color: const Color(0xFFCEFF32),
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              giaRiscattato
                  ? 'Ottimo ripasso! Conosci tutte le funzionalità principali di FantaEventi:'
                  : 'Fantastico! Ora conosci tutte le meccaniche di FantaEventi:',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: const Color(0xFFD8D2EE), fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF6E10F7)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF35E08A), size: 16),
                      const SizedBox(width: 8),
                      Text('Creazione Eventi & Regole', style: GoogleFonts.inter(fontSize: 12, color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF35E08A), size: 16),
                      const SizedBox(width: 8),
                      Text('Votazioni Live & Quorum', style: GoogleFonts.inter(fontSize: 12, color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF35E08A), size: 16),
                      const SizedBox(width: 8),
                      Text('Centro Notifiche & Inviti', style: GoogleFonts.inter(fontSize: 12, color: Colors.white)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF35E08A), size: 16),
                      const SizedBox(width: 8),
                      Text('Foto Selfie & Codice Amico', style: GoogleFonts.inter(fontSize: 12, color: Colors.white)),
                    ],
                  ),
                  const Divider(color: Color(0xFF493B73), height: 16),
                  Text(
                    giaRiscattato ? 'BADGE CONFERMATO AL PROFILO:' : 'BADGE SPECIALE SBLOCCATO:',
                    style: GoogleFonts.poppins(fontSize: 10, color: const Color(0xFFAAA1C7), fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(badgeAwarded, style: GoogleFonts.poppins(fontSize: 14, color: const Color(0xFFCEFF32), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    giaRiscattato
                        ? 'ℹ️ Premio di +100 XP già riscosso in precedenza'
                        : '+100 Punti XP Aggiunti al tuo Profilo! 🚀',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: giaRiscattato ? const Color(0xFFAAA1C7) : const Color(0xFF55C7FF),
                      fontWeight: giaRiscattato ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCEFF32),
                foregroundColor: const Color(0xFF100B20),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                'INIZIA A GIOCARE! 🚀',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialIncompletoCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B1433), Color(0xFF100B20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.8), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
            blurRadius: 16,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🎓', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'TUTORIAL NON COMPLETATO',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFFCEFF32),
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5C6C).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFF5C6C)),
                ),
                child: Text(
                  'IN SOSPESO',
                  style: GoogleFonts.poppins(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF5C6C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Non hai ancora terminato il tutorial guidato! Completalo per scoprire tutte le funzionalità di gioco e ritirare subito il tuo premio di +100 XP e il badge Pioniero.',
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: const Color(0xFFD8D2EE),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _riprendiTutorial,
                  icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFF100B20), size: 22),
                  label: Text(
                    'RIPRENDI IL TUTORIAL',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: const Color(0xFF100B20),
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFCEFF32),
                    foregroundColor: const Color(0xFF100B20),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _riprendiTutorial() async {
    final savedStage = await TutorialController.instance.getSavedStage();
    if (savedStage == TutorialStage.step10_in_profile) {
      TutorialController.instance.setStage(TutorialStage.step10_in_profile);
      if (mounted) setState(() {});
    } else {
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  // MODALE CONVERSIONE PUNTI FANTA -> FANTASPICCI (20 PUNTI FANTA = 1 FANTASPICCIO)
  void _mostraModalConversionePuntiFanta() {
    final utenteSnapshot = _viewModel.utente;
    final int maxBlocchiIniziali =
        utenteSnapshot.puntiTotali >= 20 ? (utenteSnapshot.puntiTotali ~/ 20) : 0;
    int blocchiSelezionati = maxBlocchiIniziali > 0 ? maxBlocchiIniziali : 1;
    bool isConverting = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setConvState) {
            final curUser = _viewModel.utente;
            final int puntiAttuali = curUser.puntiTotali;
            final int maxBlocchi = puntiAttuali >= 20 ? (puntiAttuali ~/ 20) : 0;
            if (maxBlocchi > 0 && blocchiSelezionati > maxBlocchi) {
              blocchiSelezionati = maxBlocchi;
            }
            if (blocchiSelezionati < 1) {
              blocchiSelezionati = 1;
            }

            final bool canConvert = maxBlocchi >= 1;
            final int puntiDaScalare = canConvert ? (blocchiSelezionati * 20) : 0;
            final int puntiResidui = canConvert ? (puntiAttuali - puntiDaScalare) : puntiAttuali;
            final int spicciDaAccreditare = canConvert ? blocchiSelezionati : 0;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8177A8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFCEFF32).withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Center(
                          child: FantaCoinIcon(size: 26),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Converti Punti Fanta',
                              style: GoogleFonts.poppins(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Tasso ufficiale: 20 Punti Fanta = 1 FantaSpiccio',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFCEFF32),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: isConverting ? null : () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF100B20),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF493B73)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                'Punti Fanta attuali',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFFAAA1C7),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$puntiAttuali PT',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFCEFF32),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 36, color: const Color(0xFF493B73)),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                'Saldo FantaSpicci',
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: const Color(0xFFAAA1C7),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${curUser.fantaSpicci} FS',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF6AF0AA),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const FantaCoinIcon(size: 18),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (!canConvert)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF100B20),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFFFB547).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        puntiAttuali < 0
                            ? 'Hai un saldo negativo di $puntiAttuali Punti Fanta. Recupera punti positivi negli eventi (almeno 20 PT) per convertirli in FantaSpicci!'
                            : 'Ti servono almeno 20 Punti Fanta per ottenere 1 FantaSpiccio (te ne mancano ${20 - puntiAttuali} PT). Gioca un evento o apri lo Shop FantaSpicci!',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          height: 1.4,
                          color: const Color(0xFFE5FF8A),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF100B20),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Scegli quanti FantaSpicci riscattare',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFD8D2EE),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton.filled(
                                onPressed: (!isConverting && blocchiSelezionati > 1)
                                    ? () => setConvState(() => blocchiSelezionati--)
                                    : null,
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B1433),
                                  disabledBackgroundColor: const Color(0xFF1B1433).withValues(alpha: 0.4),
                                ),
                                icon: const Icon(Icons.remove_rounded, color: Colors.white),
                              ),
                              const SizedBox(width: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1B1433),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: const Color(0xFFCEFF32)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '+$spicciDaAccreditare FS',
                                      style: GoogleFonts.poppins(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: const Color(0xFFCEFF32),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const FantaCoinIcon(size: 20),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              IconButton.filled(
                                onPressed: (!isConverting && blocchiSelezionati < maxBlocchi)
                                    ? () => setConvState(() => blocchiSelezionati++)
                                    : null,
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFF1B1433),
                                  disabledBackgroundColor: const Color(0xFF1B1433).withValues(alpha: 0.4),
                                ),
                                icon: const Icon(Icons.add_rounded, color: Colors.white),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: (!isConverting && blocchiSelezionati != maxBlocchi)
                                    ? () => setConvState(() => blocchiSelezionati = maxBlocchi)
                                    : null,
                                child: Text(
                                  'MAX ($maxBlocchi)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF55C7FF),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Divider(color: Color(0xFF493B73), height: 1),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Punti Fanta scalati dal profilo:',
                                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                              ),
                              Text(
                                '-$puntiDaScalare PT',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFFFF8A96),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Punti Fanta residui sul profilo:',
                                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                              ),
                              Text(
                                '$puntiResidui PT',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: isConverting
                          ? null
                          : () async {
                              setConvState(() => isConverting = true);
                              try {
                                final res = await ApiService().convertiPuntiFantaInSpicci(
                                  blocchi: blocchiSelezionati,
                                );
                                _viewModel.sincronizzaUtenteDaMemoria();
                                if (mounted) setState(() {});
                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                                if (!mounted) return;
                                final fsGain = res.spicciOttenuti;
                                final ptUsed = res.puntiSpesi;
                                AppToast.showSuccess(
                                  context,
                                  'Conversione Completata 🪙',
                                  'Hai convertito $ptUsed Punti Fanta in +$fsGain FantaSpicci!',
                                );
                              } catch (e) {
                                if (modalCtx.mounted) {
                                  setConvState(() => isConverting = false);
                                }
                                if (!mounted) return;
                                AppToast.showError(
                                  context,
                                  'Conversione non riuscita',
                                  e.toString().replaceFirst('Exception: ', ''),
                                );
                              }
                            },
                      icon: isConverting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Color(0xFF100B20),
                              ),
                            )
                          : const FantaCoinIcon(size: 20),
                      label: Text(
                        isConverting
                            ? 'CONVERSIONE IN CORSO...'
                            : 'CONVERTI $puntiDaScalare PT → +$spicciDaAccreditare FANTASPICCI',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFCEFF32),
                        foregroundColor: const Color(0xFF100B20),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: isConverting
                        ? null
                        : () async {
                            Navigator.of(sheetCtx).pop();
                            await FantaSpicciShopModal.mostra(
                              context,
                              onBalanceUpdated: () {
                                _viewModel.sincronizzaUtenteDaMemoria();
                                if (mounted) setState(() {});
                              },
                            );
                            _viewModel.sincronizzaUtenteDaMemoria();
                            if (mounted) setState(() {});
                          },
                    icon: const CenteredEmoji('🎁', fontSize: 16),
                    label: Text(
                      curUser.dailyFreeFsClaimedToday
                          ? 'Apri Shop FantaSpicci'
                          : 'Apri Shop FantaSpicci (+20 FS Gratis Oggi!)',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF6AF0AA),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF35E08A)),
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // MODALE CON LA LISTA COMPLETA DEGLI AMICI
  void _mostraModalAmici() {
    bool didTriggerLiveRefresh = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setFriendsModalState) {
            if (!didTriggerLiveRefresh) {
              didTriggerLiveRefresh = true;
              ApiService().getUtenti().then((_) {
                if (modalCtx.mounted) {
                  setFriendsModalState(() {});
                }
              }).catchError((_) {});
            }
            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              minChildSize: 0.4,
              maxChildSize: 0.92,
              expand: false,
              builder: (context, scrollController) {
                final amiciList = _viewModel.utente.amici;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8177A8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Text('👥', style: TextStyle(fontSize: 22)),
                          const SizedBox(width: 8),
                          Text(
                            'I Tuoi Amici (${amiciList.length})',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                  Text(
                    'Elenco completo dei tuoi compagni e dettagli del loro profilo',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: amiciList.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.people_outline_rounded, size: 48, color: Color(0xFF8177A8)),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Nessun amico ancora aggiunto',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Condividi il tuo Codice Amico per collegarti con i tuoi amici!',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: amiciList.length,
                            itemBuilder: (context, index) {
                              final rawAmico = amiciList[index];
                              final amicoUtente = _viewModel.getUtenteInMemoria(rawAmico);
                              final resolvedNick = _viewModel.resolveNickname(
                                  amicoUtente?.nickname.isNotEmpty == true ? amicoUtente!.nickname : rawAmico);
                              final displayName = '@$resolvedNick';
                              final avatarUrl = (amicoUtente?.avatarUrl.isNotEmpty == true) ? amicoUtente!.avatarUrl : _viewModel.getAvatarPerUtente(resolvedNick);
                              final friendCode = amicoUtente?.codiceAmico ?? '';
                              final points = amicoUtente?.puntiTotali ?? 0;
                              final level = amicoUtente?.livello ?? 1;
                              final bool isAmicoVip = VipBadge.isVip(amicoUtente);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF100B20),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isAmicoVip
                                        ? const Color(0xFFCEFF32).withValues(alpha: 0.65)
                                        : const Color(0xFF493B73),
                                    width: isAmicoVip ? 1.3 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => _mostraSchedaRiepilogoAmico(
                                          resolvedNick: resolvedNick,
                                          initialUtente: amicoUtente,
                                          initialAvatarUrl: avatarUrl,
                                        ),
                                        child: Row(
                                          children: [
                                            DecoratedUserAvatar.fromUtente(
                                              utente: amicoUtente,
                                              fallbackNickname: resolvedNick,
                                              fallbackAvatarUrl: avatarUrl,
                                              radius: 22,
                                              fallbackBorderColor: isAmicoVip
                                                  ? const Color(0xFFCEFF32)
                                                  : const Color(0xFF35E08A).withValues(alpha: 0.6),
                                              fallbackBorderWidth: isAmicoVip ? 2.0 : 1.5,
                                              bottomRightBadge: isAmicoVip
                                                  ? Container(
                                                      width: 20,
                                                      height: 20,
                                                      alignment: Alignment.center,
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF100B20),
                                                        shape: BoxShape.circle,
                                                        border: Border.all(color: const Color(0xFFCEFF32), width: 1),
                                                      ),
                                                      child: const CenteredEmoji('👑', fontSize: 10.5),
                                                    )
                                                  : null,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    displayName,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: GoogleFonts.poppins(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                  if (amicoUtente?.targhettaEquipaggiata.isNotEmpty == true) ...[
                                                    const SizedBox(height: 3),
                                                    UserTarghettaPill(
                                                      targhettaId: amicoUtente!.targhettaEquipaggiata,
                                                      compact: true,
                                                    ),
                                                  ],
                                                  const SizedBox(height: 2),
                                                  Row(
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFF1B1433),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Text(
                                                          'Liv. $level',
                                                          style: GoogleFonts.inter(
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w600,
                                                            color: const Color(0xFFCEFF32),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        '$points PT',
                                                        style: GoogleFonts.inter(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                          color: const Color(0xFF35E08A),
                                                        ),
                                                      ),
                                                      if (friendCode.isNotEmpty) ...[
                                                        const SizedBox(width: 6),
                                                        Flexible(
                                                          child: Text(
                                                            '• $friendCode',
                                                            overflow: TextOverflow.ellipsis,
                                                            style: GoogleFonts.inter(
                                                              fontSize: 11,
                                                              color: const Color(0xFFAAA1C7),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      icon: const Icon(Icons.more_vert_rounded, color: Color(0xFFAAA1C7), size: 20),
                                      color: const Color(0xFF1B1433),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: const BorderSide(color: Color(0xFF493B73)),
                                      ),
                                      onSelected: (val) {
                                        if (val == 'segnala') {
                                          _mostraDialogSegnalaUtente(resolvedNick);
                                        } else if (val == 'blocca') {
                                          _confermaBloccoUtente(resolvedNick, onBlocked: () {
                                            setFriendsModalState(() {});
                                          });
                                        }
                                      },
                                      itemBuilder: (ctx) => [
                                        PopupMenuItem(
                                          value: 'segnala',
                                          child: Row(
                                            children: [
                                              const Icon(Icons.flag_rounded, color: Color(0xFFFFB547), size: 18),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Segnala Utente',
                                                style: GoogleFonts.poppins(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                                              ),
                                            ],
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'blocca',
                                          child: Row(
                                            children: [
                                              const Icon(Icons.block_rounded, color: Color(0xFFFF5C6C), size: 18),
                                              const SizedBox(width: 10),
                                              Text(
                                                'Blocca Utente',
                                                style: GoogleFonts.poppins(color: const Color(0xFFFF5C6C), fontSize: 13, fontWeight: FontWeight.bold),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  },
);
  }

  // BANNER RIEPILOGATIVO AMICO (Foto ingrandita, Livello/XP, Statistiche e Bacheca Titoli — senza email o dati privati)
  void _mostraSchedaRiepilogoAmico({
    required String resolvedNick,
    required Utente? initialUtente,
    required String initialAvatarUrl,
  }) {
    Utente? amico = initialUtente;
    String effectiveAvatar = initialAvatarUrl;
    bool hasRequestedFresh = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!hasRequestedFresh) {
              hasRequestedFresh = true;
              _viewModel.fetchDettagliAmicoAggiornati(resolvedNick).then((fresh) {
                if (fresh != null && sheetCtx.mounted) {
                  setSheetState(() {
                    amico = fresh;
                    if (fresh.avatarUrl.isNotEmpty) {
                      effectiveAvatar = fresh.avatarUrl;
                    }
                  });
                }
              });
            }

            final int livello = amico?.livello ?? 1;
            final int xp = amico?.xp ?? 0;
            final int xpMax = (amico?.xpProssimoLivello ?? 2000) <= 0 ? 2000 : (amico?.xpProssimoLivello ?? 2000);
            final double xpPct = (xp / xpMax).clamp(0.0, 1.0);
            final int puntiFanta = amico?.puntiTotali ?? 0;
            final List<Map<String, dynamic>> vittorie = amico?.badgeVincitore ?? const [];
            final int numBadge = amico?.badgeList.length ?? 0;
            final bool isVip = VipBadge.isVip(amico);
            final String rankLabel = ProfileViewModel.calcolaRankTitle(livello);

            final int cCampione = amico?.countCampione ?? vittorie.length;
            final int cReMalus = amico?.countReMalus ?? 0;
            final int cAvvocato = amico?.countAvvocato ?? 0;
            final int cFantasma = amico?.countFantasma ?? 0;
            final int cSbirro = amico?.countSbirro ?? 0;
            final int cGiustiziere = amico?.countGiustiziere ?? 0;

            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.5,
              maxChildSize: 0.92,
              expand: false,
              builder: (context, scrollCtrl) {
                return SingleChildScrollView(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFF8177A8),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Header superiore con pulsante chiudi
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Scheda Giocatore',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFAAA1C7),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => Navigator.of(sheetCtx).pop(),
                            icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                          ),
                        ],
                      ),

                      // FOTO PROFILO INGRANDITA (cliccabile per zoom a tutto schermo)
                      GestureDetector(
                        onTap: () {
                          showDialog(
                            context: sheetCtx,
                            builder: (dCtx) => Dialog(
                              backgroundColor: Colors.transparent,
                              insetPadding: const EdgeInsets.all(24),
                              child: Stack(
                                alignment: Alignment.topRight,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(24),
                                    child: Container(
                                      color: const Color(0xFF100B20),
                                      child: InteractiveViewer(
                                        minScale: 1.0,
                                        maxScale: 3.5,
                                        child: Image(
                                          image: getAvatarImageProvider(effectiveAvatar),
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: CircleAvatar(
                                      backgroundColor: Colors.black54,
                                      child: IconButton(
                                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                                        onPressed: () => Navigator.of(dCtx).pop(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                        child: DecoratedUserAvatar.fromUtente(
                          utente: amico,
                          fallbackNickname: resolvedNick,
                          fallbackAvatarUrl: effectiveAvatar,
                          radius: 52,
                          fallbackBorderColor: isVip ? const Color(0xFFCEFF32) : const Color(0xFF6E10F7),
                          fallbackBorderWidth: 3.5,
                          bottomRightBadge: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF100B20),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFCEFF32).withValues(alpha: 0.8),
                                width: 1.2,
                              ),
                            ),
                            child: CenteredEmoji(
                              isVip ? '👑' : '🔍',
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      Text(
                        '@$resolvedNick',
                        style: GoogleFonts.poppins(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      if (amico?.targhettaEquipaggiata.isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        UserTarghettaPill(targhettaId: amico!.targhettaEquipaggiata),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        rankLabel,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFCEFF32),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // PROGRESSO LIVELLO & XP
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF100B20),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF493B73)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF6E10F7).withValues(alpha: 0.22),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFF6E10F7).withValues(alpha: 0.6)),
                                      ),
                                      child: Text(
                                        'LIVELLO $livello',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFFB99AFF),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Progresso XP',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFAAA1C7),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '$xp / $xpMax XP',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFCEFF32),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: xpPct,
                                minHeight: 10,
                                backgroundColor: const Color(0xFF1B1433),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6E10F7)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // STATISTICHE RIEPILOGATIVE (Punti Fanta, Vittorie, Badge)
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF100B20),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$puntiFanta',
                                    style: GoogleFonts.poppins(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFCEFF32),
                                    ),
                                  ),
                                  Text(
                                    'Punti Fanta',
                                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF100B20),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${vittorie.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF35E08A),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Vittorie',
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 15),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF100B20),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF6E10F7).withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '$numBadge',
                                    style: GoogleFonts.poppins(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFB99AFF),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Badge',
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 15),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // BACHECA DEI TITOLI RIEPILOGATIVA
                      Row(
                        children: [
                          const Acid3dIcon(AcidNightAssets.campione, size: 20),
                          const SizedBox(width: 7),
                          Text(
                            'Bacheca dei Titoli',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/campione.png',
                              label: 'Campione',
                              count: cCampione,
                              color: const Color(0xFFCEFF32),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/re_malus.png',
                              label: 'Re Malus',
                              count: cReMalus,
                              color: const Color(0xFFFF5C6C),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/avvocato.png',
                              label: 'Avvocato',
                              count: cAvvocato,
                              color: const Color(0xFF55C7FF),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/fantasma.png',
                              label: 'Fantasma',
                              count: cFantasma,
                              color: const Color(0xFFAAA1C7),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/sbirro.png',
                              label: 'Lo Sbirro',
                              count: cSbirro,
                              color: const Color(0xFFFF8A3D),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildBachecaBadge(
                              assetPath: 'assets/titoli/giustiziere.png',
                              label: 'Giustiziere',
                              count: cGiustiziere,
                              color: const Color(0xFF35E08A),
                            ),
                          ),
                        ],
                      ),

                      // EVENTUALI TROFEI VINTI (Riepilogo compatto fino alle ultime 3 vittorie)
                      if (vittorie.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 20),
                            const SizedBox(width: 7),
                            Text(
                              'Ultime Vittorie (${vittorie.length})',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...vittorie.reversed.take(3).map((v) {
                          final evName = (v['evento'] ?? 'Evento').toString();
                          final pts = v['punti'] ?? 0;
                          return Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF100B20),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.45)),
                            ),
                            child: Row(
                              children: [
                                const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    evName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$pts PT',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFCEFF32),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (vittorie.length > 3)
                          Text(
                            '+ altre ${vittorie.length - 3} vittorie in bacheca',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFFAAA1C7),
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // MODALE CON LA BACHECA VITTORIE / SALA TROFEI
  void _mostraModalVittorie() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            final vittorie = _viewModel.utente.badgeVincitore;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8177A8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 27),
                          const SizedBox(width: 9),
                          Text(
                            'Sala Trofei (${vittorie.length})',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                  Text(
                    'Tutti gli eventi in cui hai conquistato il 1° posto',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: vittorie.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Opacity(
                                    opacity: 0.55,
                                    child: Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 58),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Nessun trofeo conquistato al momento',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Conquista il primo posto nei tuoi prossimi eventi per arricchire la tua sala trofei!',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: vittorie.length,
                            itemBuilder: (context, index) {
                              final b = vittorie[index];
                              final evName = b['evento'] ?? 'Evento';
                              final pts = b['punti'] ?? 0;
                              String dataStr = '';
                              if (b['data'] != null) {
                                try {
                                  final dt = DateTime.parse(b['data'].toString());
                                  dataStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
                                } catch (_) {}
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF2A2050), Color(0xFF100B20)],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: const Color(0xFFCEFF32).withValues(alpha: 0.72),
                                    width: 1.4,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFCEFF32).withValues(alpha: 0.14),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      padding: const EdgeInsets.all(6),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF100B20),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFFCEFF32).withValues(alpha: 0.65),
                                          width: 1.2,
                                        ),
                                      ),
                                      child: const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 34),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFCEFF32).withValues(alpha: 0.16),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: const Color(0xFFCEFF32).withValues(alpha: 0.5),
                                              ),
                                            ),
                                            child: Text(
                                              '1° POSTO UFFICIALE',
                                              style: GoogleFonts.poppins(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                color: const Color(0xFFCEFF32),
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            '$evName',
                                            style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.5,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Punteggio: $pts PT',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                  color: const Color(0xFFCEFF32),
                                                ),
                                              ),
                                              if (dataStr.isNotEmpty)
                                                Text(
                                                  dataStr,
                                                  style: GoogleFonts.inter(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w500,
                                                    color: const Color(0xFFAAA1C7),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // MODALE CON LA LISTA COMPLETA DEI BADGE SBLOCCATI
  void _mostraModalBadge() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          expand: false,
          builder: (context, scrollController) {
            final badges = _viewModel.utente.badgeList;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF8177A8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 27),
                          const SizedBox(width: 9),
                          Text(
                            'Badge Sbloccati (${badges.length})',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                  Text(
                    'Tutti i badge e le partecipazioni agli eventi della tua carriera',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: badges.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Opacity(
                                    opacity: 0.55,
                                    child: Acid3dIcon(AcidNightAssets.medagliaBadge, size: 56),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Nessun badge sbloccato',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Partecipa ai tuoi primi eventi per sbloccare i tuoi badge ufficiali!',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: badges.length,
                            itemBuilder: (context, index) {
                              final badge = badges[index];
                              final visual = AcidBadgeStyler.resolveVisual(badge);
                              final cleanTitle = AcidBadgeStyler.cleanText(badge);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF100B20),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: visual.accentColor.withValues(alpha: 0.45),
                                    width: 1.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: visual.accentColor.withValues(alpha: 0.08),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 42,
                                      height: 42,
                                      padding: const EdgeInsets.all(5),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: visual.accentColor.withValues(alpha: 0.14),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: visual.accentColor.withValues(alpha: 0.45),
                                        ),
                                      ),
                                      child: Acid3dIcon(visual.assetPath, size: 28),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        cleanTitle,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // APRE LA VERA FOTOCAMERA FISICA DEL TELEFONO
  Future<void> _scattaFotoConFotocamera() async {
    try {
      final success = await _viewModel.scattaFotoConFotocamera();
      if (success && mounted) {
        AppToast.showSuccess(
          context,
          'Foto Salvata 📸',
          'Foto avatar salvata con successo nel tuo profilo!',
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(
        context,
        'Errore Salvataggio Foto',
        e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  // APRE LA VERA GALLERIA FOTO DEL TELEFONO
  Future<void> _scegliFotoDaGalleria() async {
    try {
      final success = await _viewModel.scegliFotoDaGalleria();
      if (success && mounted) {
        AppToast.showSuccess(
          context,
          'Foto Salvata 🖼️',
          'Foto dalla galleria salvata nel tuo profilo!',
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showError(
        context,
        'Errore Salvataggio Foto',
        e.toString().replaceAll('Exception: ', ''),
      );
    }
  }

  void _apriFotoProfiloFullScreen(ImageProvider avatarImage, String displayNick) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      barrierDismissible: true,
      builder: (dialogCtx) {
        final double maxSide = (MediaQuery.of(dialogCtx).size.width * 0.86).clamp(240.0, 380.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(dialogCtx).pop(),
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0).abs() > 260) {
              Navigator.of(dialogCtx).pop();
            }
          },
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: GestureDetector(
                      onTap: () {}, // Evita chiusura toccando direttamente la foto
                      child: InteractiveViewer(
                        panEnabled: true,
                        minScale: 0.85,
                        maxScale: 4.5,
                        boundaryMargin: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: maxSide,
                              height: maxSide,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(32),
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFCEFF32), Color(0xFF6E10F7)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF6E10F7).withValues(alpha: 0.45),
                                    blurRadius: 28,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(28),
                                child: Container(
                                  color: const Color(0xFF160F2E),
                                  child: Image(
                                    image: avatarImage,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              displayNick,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pizzica con due dita per fare zoom • Scorri giù per chiudere',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFFAAA1C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 16,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B1433).withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.6)),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                        tooltip: 'Chiudi anteprima',
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _mostraModalCambioFoto() {
    final customUrlController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.72),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.42,
        maxChildSize: 0.92,
        expand: false,
        shouldCloseOnMinExtent: true,
        builder: (sheetCtx, scrollController) {
          final displayNick = _viewModel.utente.nickname.isNotEmpty
              ? '@${_viewModel.utente.nickname}'
              : _viewModel.utente.nome;
          final currentImg = _viewModel.currentAvatarImage;

          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 320) {
                Navigator.pop(ctx);
              }
            },
            child: Container(
              decoration: const BoxDecoration(
                color: Color(0xFF1B1433),
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                border: Border(
                  top: BorderSide(color: Color(0xFFCEFF32), width: 1.4),
                ),
              ),
              child: ListView(
                controller: scrollController,
                physics: const ClampingScrollPhysics(),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(
                  left: 20.0,
                  right: 20.0,
                  top: 12.0,
                  bottom: MediaQuery.of(ctx).viewInsets.bottom + 28.0,
                ),
                children: [
                  Center(
                    child: Container(
                      width: 46,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8177A8),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF100B20),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF493B73)),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 21,
                          ),
                          tooltip: 'Torna indietro',
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Foto Profilo',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(width: 40, height: 40),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // ANTEPRIMA CLICCABILE DELLA FOTO ATTUALE (TOCCA PER INGRANDIRE A TUTTO SCHERMO)
                  Center(
                    child: GestureDetector(
                      onTap: () => _apriFotoProfiloFullScreen(currentImg, displayNick),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFFCEFF32), Color(0xFF6E10F7)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFCEFF32).withValues(alpha: 0.3),
                                  blurRadius: 16,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              radius: 62,
                              backgroundColor: const Color(0xFF493B73),
                              backgroundImage: currentImg,
                            ),
                          ),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF100B20),
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFFCEFF32), width: 1.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.zoom_out_map_rounded,
                                size: 15,
                                color: Color(0xFFCEFF32),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      displayNick,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFE9E5F8),
                      ),
                    ),
                  ),
                  Center(
                    child: GestureDetector(
                      onTap: () => _apriFotoProfiloFullScreen(currentImg, displayNick),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                        child: Text(
                          'Tocca l\'immagine per ingrandirla',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFCEFF32).withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0xFF493B73), thickness: 1),
                  const SizedBox(height: 12),

                  Text(
                    'Vuoi cambiare la tua foto?',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),

                  // OPZIONE 1: SCATTA UNA FOTO IN QUESTO MOMENTO (Fotocamera Reale)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _scattaFotoConFotocamera();
                    },
                    icon: const Icon(Icons.camera_alt_rounded, color: Color(0xFF100B20), size: 20),
                    label: Text(
                      'Scatta una foto adesso',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: const Color(0xFF100B20), fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFCEFF32),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // OPZIONE 2: CARICA DALLA TUA GALLERIA (Galleria Reale)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _scegliFotoDaGalleria();
                    },
                    icon: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 20),
                    label: Text(
                      'Carica dalla galleria',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6E10F7),
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // OPZIONE 3: SCEGLI UNO DEI 10 PERSONAGGI UFFICIALI FANTAEVENTI
                  Text(
                    'Oppure scegli uno dei 10 Personaggi FantaEventi:',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFCEFF32),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _viewModel.avatarsPredefiniti.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.76,
                    ),
                    itemBuilder: (context, index) {
                      final url = _viewModel.avatarsPredefiniti[index];
                      final label = index < ProfileViewModel.presetAvatarLabels.length
                          ? ProfileViewModel.presetAvatarLabels[index]
                          : 'Avatar ${index + 1}';
                      final bool isSelected = _viewModel.utente.avatarUrl.trim() == url;
                      return GestureDetector(
                        onTap: () async {
                          Navigator.pop(ctx);
                          try {
                            await _viewModel.impostaAvatarUrl(url);
                            if (mounted) {
                              AppToast.showSuccess(
                                this.context,
                                'Personaggio Selezionato ✨',
                                'Ora indossi il personaggio "$label"!',
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              AppToast.showError(
                                this.context,
                                'Errore Salvataggio Foto',
                                e.toString().replaceAll('Exception: ', ''),
                              );
                            }
                          }
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFFCEFF32)
                                      : const Color(0xFF6E10F7).withValues(alpha: 0.75),
                                  width: isSelected ? 2.5 : 1.6,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: const Color(0xFFCEFF32).withValues(alpha: 0.35),
                                          blurRadius: 10,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: CircleAvatar(
                                radius: 23,
                                backgroundColor: const Color(0xFF1B1433),
                                backgroundImage: getAvatarImageProvider(url),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                fontSize: 9.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? const Color(0xFFCEFF32) : const Color(0xFFD8D2EE),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),

                  // OPZIONE 4: CUSTOM URL
                  TextField(
                    controller: customUrlController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Oppure incolla URL foto...',
                      hintStyle: const TextStyle(color: Color(0xFF8177A8), fontSize: 12),
                      prefixIcon: const Icon(Icons.link, color: Color(0xFF6E10F7)),
                      filled: true,
                      fillColor: const Color(0xFF100B20),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  ElevatedButton(
                    onPressed: () async {
                      final newUrl = customUrlController.text.trim();
                      if (newUrl.isNotEmpty) {
                        Navigator.pop(ctx);
                        try {
                          await _viewModel.impostaAvatarUrl(newUrl);
                          if (mounted) {
                            AppToast.showSuccess(
                              context,
                              'Avatar Aggiornato ✨',
                              'Foto profilo aggiornata con successo!',
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            AppToast.showError(
                              context,
                              'Errore Salvataggio Foto',
                              e.toString().replaceAll('Exception: ', ''),
                            );
                          }
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF493B73),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      'SALVA URL FOTO',
                      style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final utente = _viewModel.utente;
        final double xpPercent = _viewModel.xpPercent;
        final ImageProvider avatarImage = _viewModel.currentAvatarImage;
        final bool isTutorialStep10 = TutorialController.instance.stage == TutorialStage.step10_in_profile;

        return PopScope(
          canPop: !isTutorialStep10,
          child: Scaffold(
            backgroundColor: const Color(0xFF100B20),
            appBar: AppBar(
              automaticallyImplyLeading: !isTutorialStep10,
              backgroundColor: const Color(0xFF1B1433),
              title: Text(
                'Profilo Giocatore',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              iconTheme: const IconThemeData(color: Colors.white),
              actions: [
                IconButton(
                  icon: const Icon(Icons.info_outline_rounded, color: Color(0xFFCEFF32), size: 24),
                  tooltip: 'Guida Profilo',
                  onPressed: () => ContextInfoModal.mostra(context, tipo: ContextInfoType.profilo),
                ),
                IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B6CFF).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFB99AFF), width: 1.2),
                    ),
                    child: const Icon(Icons.manage_accounts_rounded, color: Color(0xFFC9B8FF), size: 20),
                  ),
                  tooltip: 'Area Riservata & Dati Account',
                  onPressed: _mostraModalGestioneAccount,
                ),
              ],
            ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                if (isTutorialStep10) ...[
                  TutorialStepBanner(
                    stepTag: 'Tappa 4 di 4 • Profilo & Codice Amico',
                    title: 'Personalizza il tuo Profilo & Connettiti!',
                    description: '1) FOTO: Tocca la fotocamera qui sotto per scattare un selfie reale con la fotocamera, caricare dalla galleria o scegliere un avatar!\n2) CODICE AMICO: È il tuo codice personale univoco. Copialo per inviarlo agli amici su WhatsApp, e incolla il loro codice per aggiungerli!',
                    onSkip: TutorialController.instance.canSkip
                        ? () {
                            TutorialController.instance.skipTutorial();
                            setState(() {});
                          }
                        : null,
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 20),
                    child: ElevatedButton.icon(
                      onPressed: _concludiTutorial,
                      icon: Text(_viewModel.haGiaRiscattatoPremio ? '✅' : '🏆', style: const TextStyle(fontSize: 22)),
                      label: Text(
                        _viewModel.haGiaRiscattatoPremio
                            ? 'COMPLETA IL TUTORIAL (PREMIO GIÀ RISCATTATO)'
                            : 'COMPLETA IL TUTORIAL E RITIRA +100 XP',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w900, fontSize: 12.5),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _viewModel.haGiaRiscattatoPremio ? const Color(0xFF493B73) : const Color(0xFFCEFF32),
                        foregroundColor: _viewModel.haGiaRiscattatoPremio ? const Color(0xFFF7F5FF) : const Color(0xFF100B20),
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: _viewModel.haGiaRiscattatoPremio ? const BorderSide(color: Color(0xFF8177A8), width: 1.2) : BorderSide.none,
                        ),
                        elevation: 6,
                      ),
                    ),
                  ),
                ] else if (!utente.haVistoGuida) ...[
                  _buildTutorialIncompletoCard(),
                ],
              // Avatar & Basic Info Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1B1433), Color(0xFF100B20)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFF493B73)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6E10F7).withValues(alpha: 0.15),
                      blurRadius: 15,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _mostraModalCambioFoto,
                      child: DecoratedUserAvatar(
                        avatarUrl: utente.avatarUrl,
                        nickname: utente.nickname.isNotEmpty ? utente.nickname : utente.nome,
                        radius: 46,
                        overrideImageProvider: avatarImage,
                        accessorioId: utente.accessorioEquipaggiato,
                        corniceId: utente.corniceEquipaggiata,
                        fallbackBorderColor: const Color(0xFFCEFF32),
                        fallbackBorderWidth: 3.5,
                        bottomRightBadge: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Color(0xFFCEFF32),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt_rounded,
                            size: 16,
                            color: Color(0xFF100B20),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Scatta una foto o scegli dalla galleria',
                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFCEFF32), fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      utente.nickname.isNotEmpty ? utente.nickname : utente.nome,
                      style: GoogleFonts.poppins(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    if (utente.targhettaEquipaggiata.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      UserTarghettaPill(targhettaId: utente.targhettaEquipaggiata),
                    ],
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: () async {
                        await FantaSpicciShopModal.mostra(
                          context,
                          onBalanceUpdated: () {
                            _viewModel.sincronizzaUtenteDaMemoria();
                            if (mounted) setState(() {});
                          },
                        );
                        _viewModel.sincronizzaUtenteDaMemoria();
                        if (mounted) setState(() {});
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: FantaSpicciBadge(
                        amount: utente.fantaSpicci,
                        showLabel: true,
                        fontSize: 13,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _viewModel.rankTitle,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFCEFF32),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      utente.email,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: const Color(0xFFAAA1C7),
                      ),
                    ),
                    const SizedBox(height: 20),

                    const SizedBox(height: 16),

                    // Codice Amico & Condivisione
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF100B20),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.5)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Il tuo Codice Amico:',
                                    style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                  ),
                                  SelectableText(
                                    utente.codiceAmico,
                                    style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFFCEFF32)),
                                  ),
                                ],
                              ),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(ClipboardData(text: utente.codiceAmico));
                                  if (!context.mounted) return;
                                  AppToast.showSuccess(
                                    context,
                                    'Codice Copiato 📲',
                                    'Codice Amico ${utente.codiceAmico} copiato negli appunti!',
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF100B20)),
                                label: const Text('COPIA'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFCEFF32),
                                  foregroundColor: const Color(0xFF100B20),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Level XP Progress Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF100B20),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF493B73)),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Progresso XP Livello',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFAAA1C7),
                                ),
                              ),
                              Text(
                                '${utente.xp} / ${utente.xpProssimoLivello} XP',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFCEFF32),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: xpPercent,
                              minHeight: 12,
                              backgroundColor: const Color(0xFF1B1433),
                              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6E10F7)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Sali di livello giocando eventi e votando regole per sbloccare nuovi oggetti nel FantaStore!',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: const Color(0xFFAAA1C7),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Stats Quick Row
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _mostraModalConversionePuntiFanta,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1433),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFCEFF32).withValues(alpha: 0.35),
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${utente.puntiTotali}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFCEFF32),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Punti Fanta',
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            fontSize: 11,
                                            color: const Color(0xFFCEFF32),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const FantaCoinIcon(size: 14),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _mostraModalAmici,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1433),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${utente.amici.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF35E08A),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Amici',
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Acid3dIcon(AcidNightAssets.amici, size: 15),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: InkWell(
                            onTap: _mostraModalVittorie,
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1433),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: const Color(0xFF6E10F7).withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    '${utente.badgeVincitore.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF6E10F7),
                                    ),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          'Vittorie',
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 15),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // CARD ABBONAMENTO VIP NO-ADS
              InkWell(
                onTap: () async {
                  await NoAdsVipModal.mostra(context);
                  if (mounted) {
                    _viewModel.sincronizzaUtenteDaMemoria();
                  }
                },
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: utente.isNoAds
                          ? [const Color(0xFF063B2B), const Color(0xFF1B1433)]
                          : [const Color(0xFF1B1433), const Color(0xFF211044)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: utente.isNoAds
                          ? const Color(0xFF35E08A).withValues(alpha: 0.7)
                          : const Color(0xFFCEFF32).withValues(alpha: 0.6),
                      width: 1.3,
                    ),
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
                            color: (utente.isNoAds ? const Color(0xFF35E08A) : const Color(0xFFCEFF32))
                                .withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Acid3dIcon(AcidNightAssets.vipCorona, size: 30),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              utente.isNoAds ? 'VIP No-Ads Attivo' : 'Diventa VIP — No Ads + 250 FS/mese',
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              utente.isNoAds
                                  ? 'Zero pubblicità, +250 FantaSpicci/mese e oggetti VIP attivi'
                                  : 'Zero pubblicità + 250 FantaSpicci ogni mese + Set VIP (2,49 €/mese)',
                              style: GoogleFonts.inter(
                                fontSize: 11.5,
                                color: const Color(0xFFD8D2EE),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFCEFF32), size: 15),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // BACHECA TITOLI E RICONOSCIMENTI
              _buildBachecaTitoli(),
              const SizedBox(height: 16),

              // BACHECA VITTORIE (Card Compatta Cliccabile)
              InkWell(
                onTap: _mostraModalVittorie,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1433),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFCEFF32).withValues(alpha: 0.35),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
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
                            color: const Color(0xFFCEFF32).withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 31),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Bacheca Vittorie',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFCEFF32).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${utente.badgeVincitore.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFCEFF32),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tocca per ammirare la sala trofei nei dettagli',
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFCEFF32), size: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // BADGE SBLOCCATI (Card Compatta Cliccabile)
              InkWell(
                onTap: _mostraModalBadge,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1433),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF6E10F7).withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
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
                            color: const Color(0xFF6E10F7).withValues(alpha: 0.65),
                          ),
                        ),
                        child: const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 31),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Badge Sbloccati',
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6E10F7).withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${utente.badgeList.length}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFFB99AFF),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tocca per visualizzare la lista dei tuoi badge ed eventi',
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFB99AFF), size: 16),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // AGGIUNGI AMICO PER CODICE AMICO
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1B1433),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF493B73)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Acid3dIcon(AcidNightAssets.amici, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          'Aggiungi Amico per Codice',
                          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _codiceAmicoInputController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Es. FE-7391...',
                              hintStyle: const TextStyle(color: Color(0xFF8177A8), fontSize: 13),
                              filled: true,
                              fillColor: const Color(0xFF100B20),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.paste_rounded, color: Color(0xFFCEFF32), size: 20),
                                tooltip: 'Incolla dagli appunti',
                                onPressed: () async {
                                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                                  if (data?.text != null && data!.text!.trim().isNotEmpty) {
                                    setState(() {
                                      _codiceAmicoInputController.text = data.text!.trim();
                                    });
                                    if (!context.mounted) return;
                                    AppToast.showSuccess(
                                      context,
                                      'Codice Incollato 📋',
                                      'Codice incollato dagli appunti!',
                                    );
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton(
                          onPressed: _inviaRichiestaAmicizia,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6E10F7),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          child: Text('INVIA', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Storico Attività con Filtro Temporale (24h, 3gg, 7gg)
              Row(
                children: [
                  const Acid3dIcon(AcidNightAssets.storicoAttivita, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Storico Voti & Attività',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      selected: _viewModel.filtroGiorniStorico == 1,
                      label: const Text('Ultime 24 ore'),
                      selectedColor: const Color(0xFF6E10F7),
                      backgroundColor: const Color(0xFF1B1433),
                      labelStyle: TextStyle(
                        color: _viewModel.filtroGiorniStorico == 1 ? Colors.white : const Color(0xFFAAA1C7),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) => _viewModel.setFiltroGiorniStorico(1),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      selected: _viewModel.filtroGiorniStorico == 3,
                      label: const Text('Ultimi 3 giorni'),
                      selectedColor: const Color(0xFF6E10F7),
                      backgroundColor: const Color(0xFF1B1433),
                      labelStyle: TextStyle(
                        color: _viewModel.filtroGiorniStorico == 3 ? Colors.white : const Color(0xFFAAA1C7),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) => _viewModel.setFiltroGiorniStorico(3),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      selected: _viewModel.filtroGiorniStorico == 7,
                      label: const Text('Ultimi 7 giorni'),
                      selectedColor: const Color(0xFF6E10F7),
                      backgroundColor: const Color(0xFF1B1433),
                      labelStyle: TextStyle(
                        color: _viewModel.filtroGiorniStorico == 7 ? Colors.white : const Color(0xFFAAA1C7),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      onSelected: (_) => _viewModel.setFiltroGiorniStorico(7),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  final storicoFiltrato = _viewModel.storicoFiltrato;
                  if (storicoFiltrato.isEmpty) {
                    return Text(
                      'Nessuna attività registrata nel periodo selezionato.',
                      style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 13),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: storicoFiltrato.length,
                    itemBuilder: (context, index) {
                      return AcidActivityLogCard(rawItem: storicoFiltrato[index]);
                    },
                  );
              },
            ),
            ],
          ),
        ),
      ),
    ),
  );
      },
    );
}

  void _mostraModalGestioneAccount() {
    final utente = _viewModel.utente;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100B20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5D4E89),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF8B6CFF).withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.manage_accounts_rounded, color: Color(0xFFB99AFF), size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Area Riservata',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Informazioni personali e gestione account',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFFAAA1C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // SCHEDA DATI ACCOUNT
                  Text(
                    'INFORMAZIONI PERSONALI',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: const Color(0xFFB99AFF),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF493B73)),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow(
                          icon: Icons.person_rounded,
                          label: 'Nome',
                          value: utente.nome,
                        ),
                        if (utente.cognome.isNotEmpty) ...[
                          const Divider(color: Color(0xFF493B73), height: 20),
                          _buildInfoRow(
                            icon: Icons.badge_outlined,
                            label: 'Cognome',
                            value: utente.cognome,
                          ),
                        ],
                        const Divider(color: Color(0xFF493B73), height: 20),
                        _buildInfoRow(
                          icon: Icons.sports_esports_rounded,
                          label: 'Nickname in Gioco',
                          value: '@${utente.nickname}',
                          valueColor: const Color(0xFFCEFF32),
                        ),
                        const Divider(color: Color(0xFF493B73), height: 20),
                        _buildInfoRow(
                          icon: Icons.alternate_email_rounded,
                          label: 'Email',
                          value: utente.email,
                        ),
                        const Divider(color: Color(0xFF493B73), height: 20),
                        _buildInfoRow(
                          icon: Icons.key_rounded,
                          label: 'Codice Amico',
                          value: utente.codiceAmico,
                          trailing: IconButton(
                            icon: const Icon(Icons.copy_rounded, color: Color(0xFFCEFF32), size: 18),
                            tooltip: 'Copia codice',
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: utente.codiceAmico));
                              AppToast.showSuccess(context, 'Codice Amico copiato negli appunti!');
                            },
                          ),
                        ),
                        const Divider(color: Color(0xFF493B73), height: 20),
                        _buildInfoRow(
                          icon: Icons.calendar_today_rounded,
                          label: 'Data di Iscrizione',
                          value: utente.dataRegistrazione,
                        ),
                        const Divider(color: Color(0xFF493B73), height: 20),
                        _buildInfoRow(
                          icon: Icons.verified_user_outlined,
                          label: 'Stato Profilo',
                          value: 'Attivo & Verificato',
                          valueColor: const Color(0xFF35E08A),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (_viewModel.isCloudAdmin) ...[
                    // AMMINISTRAZIONE COMMUNITY (ESCLUSIVO PER CLOUD)
                    Text(
                      '👑 AMMINISTRAZIONE COMMUNITY',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: const Color(0xFFFFB547),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFFFFB547).withValues(alpha: 0.12),
                            const Color(0xFF1B1433),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFFFB547).withValues(alpha: 0.4), width: 1.5),
                      ),
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB547).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.shield_rounded, color: Color(0xFFFFB547), size: 22),
                        ),
                        title: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Centro Moderazione',
                                style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFB547).withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'ADMIN',
                                style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFFE5FF8A)),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          'Esamina segnalazioni, ammonisci o banna',
                          style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFD8D2EE)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFFFB547), size: 14),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _mostraModalCentroModerazione();
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // NOTIFICHE & SUONI PERSONALIZZATI
                  Text(
                    'NOTIFICHE & SUONI PERSONALIZZATI',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: const Color(0xFFCEFF32),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.3)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.music_note_rounded, color: Color(0xFFCEFF32), size: 22),
                      ),
                      title: Row(
                        children: [
                          Text(
                            'Suoni Notifiche',
                            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF35E08A).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'PERSONALIZZABILI',
                              style: GoogleFonts.poppins(fontSize: 8, fontWeight: FontWeight.w700, color: const Color(0xFF6AF0AA)),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        'Personalizza il suono per Bonus, Malus, F.E.A.R., Regole ed Inviti',
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                      ),
                      trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8177A8), size: 14),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _mostraModalPersonalizzazioneSuoni();
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // TUTELA DELLA COMMUNITY, PRIVACY & GDPR
                  Text(
                    'TUTELA DELLA COMMUNITY, PRIVACY & GDPR',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: const Color(0xFF35E08A),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF493B73)),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF5C6C).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.block_rounded, color: Color(0xFFFF8A96), size: 20),
                          ),
                          title: Row(
                            children: [
                              Text(
                                'Utenti Bloccati',
                                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF5C6C).withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${utente.utentiBloccati.length}',
                                  style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.w700, color: const Color(0xFFFFB3BA)),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            'Gestisci e sblocca gli utenti che hai bloccato',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8177A8), size: 14),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _mostraModalUtentiBloccati();
                          },
                        ),
                        const Divider(color: Color(0xFF493B73), height: 1),
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.tune_rounded, color: Color(0xFFCEFF32), size: 20),
                          ),
                          title: Text(
                            'Preferenze Privacy Annunci (GDPR)',
                            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                          subtitle: Text(
                            'Gestisci o revoca il consenso per gli annunci personalizzati',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8177A8), size: 14),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            AdMobService.instance.showPrivacyOptionsForm(context);
                          },
                        ),
                        const Divider(color: Color(0xFF493B73), height: 1),
                        ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            padding: const EdgeInsets.all(6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFF100B20),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.55)),
                            ),
                            child: const Acid3dIcon(AcidNightAssets.feMonogramma, size: 22),
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  'GDPR, Privacy Policy & Termini',
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF35E08A).withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.5)),
                                ),
                                child: Text(
                                  '2.0',
                                  style: GoogleFonts.poppins(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF6AF0AA),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            'Informativa completa GDPR, F.E.A.R., Album IA, FantaStore & Termini',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFFCEFF32), size: 14),
                          onTap: () {
                            final nav = Navigator.of(context);
                            Navigator.of(ctx).pop();
                            nav.push(
                              MaterialPageRoute(builder: (_) => const GdprPrivacyView()),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // SICUREZZA & PASSWORD
                  Text(
                    'SICUREZZA & SESSIONE',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: const Color(0xFFAAA1C7),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFF493B73)),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF4D8DFF).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.lock_reset_rounded, color: Color(0xFF83B5FF), size: 20),
                          ),
                          title: Text(
                            'Reimposta Password',
                            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                          subtitle: Text(
                            'Invia codice di verifica per cambiare password',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8177A8), size: 14),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            _mostraDialogReimpostaPassword();
                          },
                        ),
                        const Divider(color: Color(0xFF493B73), height: 1),
                        ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF5C6C).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.logout_rounded, color: Color(0xFFFF8A96), size: 20),
                          ),
                          title: Text(
                            'Disconnetti (Logout)',
                            style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                          subtitle: Text(
                            'Termina la sessione su questo dispositivo',
                            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF8177A8), size: 14),
                          onTap: () => _eseguiLogout(ctx),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // ZONA PERICOLO - ELIMINAZIONE ACCOUNT
                  Text(
                    'ZONA PERICOLO',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: const Color(0xFFFF5C6C),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFFF5C6C).withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Eliminazione Definitiva Account',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFFB3BA),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Questa operazione rimuoverà irreversibilmente il tuo profilo, i punteggi, i badge e la cronologia delle votazioni conforme alle policy di privacy.',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: const Color(0xFFAAA1C7),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF5C6C), size: 18),
                            label: Text(
                              'Elimina Definitivamente Account',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFFF5C6C),
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFFF5C6C), width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _confermaEliminazioneAccount();
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF8177A8), size: 18),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: valueColor ?? Colors.white,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }

  void _confermaEliminazioneAccount() {
    final utente = _viewModel.utente;
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1B1433),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFFF5C6C), width: 1.5),
          ),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Color(0xFFFF5C6C), size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Eliminare l\'account?',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.white),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Attenzione: questa azione è irreversibile.',
                style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFFFFB3BA)),
              ),
              const SizedBox(height: 10),
              Text(
                'Tutti i dati dell\'utente "${utente.nome}", inclusi ${utente.puntiTotali} punti totali, ${utente.badgeList.length} badge e lo storico completo delle votazioni, verranno eliminati per sempre dal database.',
                style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7), height: 1.4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(
                'Annulla',
                style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w600),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF5C6C),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.of(dialogCtx).pop();
                _eseguiEliminazioneAccount();
              },
              child: Text(
                'Sì, Elimina per sempre',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _eseguiEliminazioneAccount() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF1B1433),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF493B73)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: Color(0xFFFF5C6C)),
              const SizedBox(height: 16),
              Text(
                'Eliminazione account in corso...',
                style: GoogleFonts.poppins(color: Colors.white, fontSize: 13, decoration: TextDecoration.none),
              ),
            ],
          ),
        ),
      ),
    );

    final success = await _viewModel.eliminaAccount();

    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (success) {
      AppToast.showSuccess(context, 'Account eliminato con successo. Arrivederci!');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginView()),
        (route) => false,
      );
    } else {
      AppToast.showError(context, 'Impossibile eliminare l\'account. Riprova più tardi.');
    }
  }

  void _mostraDialogReimpostaPassword() {
    final utente = _viewModel.utente;
    showDialog(
      context: context,
      builder: (dCtx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1B1433),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.lock_reset_rounded, color: Color(0xFF83B5FF), size: 24),
              const SizedBox(width: 10),
              Text(
                'Reimposta Password',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white),
              ),
            ],
          ),
          content: Text(
            'Vuoi richiedere un codice di verifica alla tua email (${utente.email}) per reimpostare la tua password?',
            style: GoogleFonts.inter(fontSize: 12.5, color: const Color(0xFFAAA1C7), height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: Text('Chiudi', style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4D8DFF),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.of(dCtx).pop();
                try {
                  await ApiService().richiediCodiceReset(utente.email);
                  if (mounted) {
                    AppToast.showSuccess(context, 'Codice di verifica inviato a ${utente.email}!');
                  }
                } catch (e) {
                  if (mounted) {
                    AppToast.showError(context, 'Errore nell\'invio del codice: $e');
                  }
                }
              },
              child: Text('Invia Codice', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBachecaTitoli() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFCEFF32).withValues(alpha: 0.3),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Acid3dIcon(AcidNightAssets.campione, size: 23),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bacheca Titoli & Riconoscimenti',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Titoli conquistati negli eventi conclusi a cui hai partecipato.',
            style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
          ),
          const SizedBox(height: 14),
          Row(
              children: [
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/campione.png',
                    label: 'Campione',
                    count: _viewModel.countCampione,
                    color: const Color(0xFFCEFF32),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/re_malus.png',
                    label: 'Re Malus',
                    count: _viewModel.countReMalus,
                    color: const Color(0xFFFF5C6C),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/avvocato.png',
                    label: 'Avvocato',
                    count: _viewModel.countAvvocato,
                    color: const Color(0xFF55C7FF),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/fantasma.png',
                    label: 'Fantasma',
                    count: _viewModel.countFantasma,
                    color: const Color(0xFFAAA1C7),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/sbirro.png',
                    label: 'Lo Sbirro',
                    count: _viewModel.countSbirro,
                    color: const Color(0xFFFF8A3D),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildBachecaBadge(
                    assetPath: 'assets/titoli/giustiziere.png',
                    label: 'Giustiziere',
                    count: _viewModel.countGiustiziere,
                    color: const Color(0xFF35E08A),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
  }

  Widget _buildBachecaBadge({
    required String assetPath,
    required String label,
    required int count,
    required Color color,
  }) {
    final bool hasTitle = count > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF100B20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasTitle ? color.withValues(alpha: 0.4) : const Color(0xFF493B73),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: hasTitle ? 1.0 : 0.42,
            child: Image.asset(
              assetPath,
              width: 28,
              height: 28,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: hasTitle ? Colors.white : const Color(0xFF8177A8),
                  ),
                ),
                Text(
                  hasTitle ? '$count ${count == 1 ? "volta" : "volte"}' : 'Non ancora',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: hasTitle ? FontWeight.w600 : FontWeight.normal,
                    color: hasTitle ? color : const Color(0xFF8177A8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _mostraModalPersonalizzazioneSuoni() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF100B20),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSoundModalState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.88,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              expand: false,
              builder: (scrollCtx, scrollController) {
                return SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5D4E89),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.music_note_rounded, color: Color(0xFFCEFF32), size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Suoni & Notifiche',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              'Personalizza suonerie ed effetti per ogni evento',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                color: const Color(0xFFAAA1C7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Box esplicativo
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF8B6CFF).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded, color: Color(0xFFB99AFF), size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Ogni tipo di notifica possiede un canale dedicato. Con "Scegli Suono" puoi impostare qualsiasi suoneria del tuo smartphone, una traccia audio o una registrazione vocale!',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: const Color(0xFFD8D2EE),
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 1. ASSEGNAZIONE BONUS
                  _buildSoundChannelCard(
                    title: 'Assegnazione Bonus',
                    badge: 'BONUS',
                    badgeColor: const Color(0xFF35E08A),
                    subtitle: 'Ricezione di un bonus o guadagno di punti',
                    icon: Icons.emoji_events_rounded,
                    iconColor: const Color(0xFFCEFF32),
                    channelId: 'fantaeventi_bonus',
                    testTitle: '🏆 Bonus Assegnato! (+50 PT)',
                    testBody: 'Hai ricevuto un nuovo bonus per l\'evento di stasera!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 2. ASSEGNAZIONE MALUS
                  _buildSoundChannelCard(
                    title: 'Assegnazione Malus',
                    badge: 'MALUS',
                    badgeColor: const Color(0xFFFF5C6C),
                    subtitle: 'Subito un malus o penalità di punteggio',
                    icon: Icons.dangerous_rounded,
                    iconColor: const Color(0xFFFF5C6C),
                    channelId: 'fantaeventi_malus',
                    testTitle: '💀 Malus Assegnato! (-30 PT)',
                    testBody: 'Ti è stata inflitta una penalità durante la festa!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 3. DECISIONI F.E.A.R. & ARBITRO
                  _buildSoundChannelCard(
                    title: 'F.E.A.R. & Sentenze Giudice',
                    badge: 'F.E.A.R. LIVE',
                    badgeColor: const Color(0xFF55C7FF),
                    subtitle: 'Nomina a Giudice, testimonianza o esito contestazione',
                    icon: Icons.gavel_rounded,
                    iconColor: const Color(0xFF55C7FF),
                    channelId: 'fantaeventi_var',
                    testTitle: '📺 Chiamata al F.E.A.R.!',
                    testBody: 'Sei stato nominato Giudice per una contestazione!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 4. NUOVE REGOLE APPROVATE
                  _buildSoundChannelCard(
                    title: 'Nuove Regole Approvate',
                    badge: 'REGOLA',
                    badgeColor: const Color(0xFF35E08A),
                    subtitle: 'Quando una proposta supera il quorum ed entra nel catalogo',
                    icon: Icons.verified_rounded,
                    iconColor: const Color(0xFF35E08A),
                    channelId: 'fantaeventi_rules',
                    testTitle: '🎉 Nuova Regola Approvata!',
                    testBody: 'La regola proposta ha raggiunto il quorum ed è ora attiva nel catalogo!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 5. NUOVE PROPOSTE & VOTAZIONI
                  _buildSoundChannelCard(
                    title: 'Nuove Proposte da Votare',
                    badge: 'VOTI',
                    badgeColor: const Color(0xFFFFB547),
                    subtitle: 'Quando un partecipante propone un nuovo Bonus/Malus',
                    icon: Icons.how_to_vote_rounded,
                    iconColor: const Color(0xFFFFB547),
                    channelId: 'fantaeventi_channel',
                    testTitle: '⚡ Nuova Proposta da Votare!',
                    testBody: 'Cloud ha proposto un nuovo Bonus da votare nella tua lega!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 6. INVITI AD EVENTI & AMICIZIE
                  _buildSoundChannelCard(
                    title: 'Inviti & Richieste Amicizia',
                    badge: 'SOCIAL',
                    badgeColor: const Color(0xFF9A45FF),
                    subtitle: 'Nuovi inviti ad eventi o conferme di amicizia',
                    icon: Icons.celebration_rounded,
                    iconColor: const Color(0xFF9A45FF),
                    channelId: 'fantaeventi_invites',
                    testTitle: '🎉 Nuovo Invito ad Evento!',
                    testBody: 'Cloud ti ha invitato ad una nuova sfida FantaEventi!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 12),

                  // 7. GENERALI (Ultimi 10 minuti, Evento concluso e tutti gli altri avvisi)
                  _buildSoundChannelCard(
                    title: 'Generali',
                    badge: 'GENERALI',
                    badgeColor: const Color(0xFF24A9E8),
                    subtitle: 'Tutti gli altri tipi di notifiche',
                    icon: Icons.notifications_active_rounded,
                    iconColor: const Color(0xFF55C7FF),
                    channelId: 'fantaeventi_general',
                    testTitle: '⏳ Ultimi 10 Minuti di Evento!',
                    testBody: 'Affrettati a fare più bonus possibili ed evita i malus per scalare la classifica!',
                    onStateChanged: () => setSoundModalState(() {}),
                  ),
                  const SizedBox(height: 22),

                  // Tasto impostazioni generali app
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.settings_outlined, color: Color(0xFFAAA1C7), size: 18),
                      label: Text(
                        'Tutte le Impostazioni Notifiche App',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFD8D2EE),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF493B73), width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        PushNotificationService.instance.openChannelSettings(null);
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
          },
        );
      },
    );
  }

  Future<void> _apriSelettoreSuonoIOS({
    required String channelId,
    required String channelTitle,
    VoidCallback? onUpdated,
  }) async {
    final currentLabel = PushNotificationService.instance.getCustomIosSoundLabel(channelId);
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sCtx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8177A8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.music_note_rounded, color: Color(0xFFCEFF32), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Suono: $channelTitle',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                currentLabel != null && currentLabel.isNotEmpty
                    ? 'Attivo ora: 🎵 $currentLabel'
                    : 'Attivo ora: 🔔 Suono predefinito iPhone',
                style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.library_music_rounded, color: Color(0xFF100B20), size: 18),
                  label: Text(
                    'Scegli file audio dal tuo iPhone',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF100B20),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFCEFF32),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    Navigator.of(sCtx).pop();
                    try {
                      final pickedName = await PushNotificationService.instance.pickCustomIosSound(channelId);
                      if (pickedName != null && pickedName.isNotEmpty) {
                        onUpdated?.call();
                        if (mounted) {
                          AppToast.showSuccess(
                            context,
                            'Suono Impostato! 🎵',
                            '"$pickedName" attivato per $channelTitle!',
                          );
                        }
                      }
                    } catch (e) {
                      if (mounted) {
                        AppToast.showError(
                          context,
                          'Formato non supportato',
                          'Scegli un file audio valido (.mp3, .m4a, .wav o .caf).',
                        );
                      }
                    }
                  },
                ),
              ),
              if (currentLabel != null && currentLabel.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.restore_rounded, color: Color(0xFFD8D2EE), size: 18),
                    label: Text(
                      'Ripristina suono predefinito iPhone',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFFD8D2EE),
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF5D4E89)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () async {
                      Navigator.of(sCtx).pop();
                      await PushNotificationService.instance.resetCustomIosSound(channelId);
                      onUpdated?.call();
                      if (mounted) {
                        AppToast.showInfo(
                          context,
                          'Suono Ripristinato 🔔',
                          'Ripristinato il suono predefinito iPhone per $channelTitle.',
                        );
                      }
                    },
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSoundChannelCard({
    required String title,
    required String badge,
    required Color badgeColor,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required String channelId,
    required String testTitle,
    required String testBody,
    VoidCallback? onStateChanged,
  }) {
    final iosSoundLabel = Platform.isIOS
        ? PushNotificationService.instance.getCustomIosSoundLabel(channelId)
        : null;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF493B73)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            badge,
                            style: GoogleFonts.poppins(
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              color: badgeColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: const Color(0xFFAAA1C7),
                      ),
                    ),
                    if (Platform.isIOS) ...[
                      const SizedBox(height: 4),
                      Text(
                        (iosSoundLabel != null && iosSoundLabel.isNotEmpty)
                            ? '🎵 Suono attivo: $iosSoundLabel'
                            : '🔔 Suono predefinito iPhone',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: (iosSoundLabel != null && iosSoundLabel.isNotEmpty)
                              ? const Color(0xFF35E08A)
                              : const Color(0xFF8177A8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.tune_rounded, size: 15, color: Color(0xFFCEFF32)),
                  label: Text(
                    'Scegli Suono',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFCEFF32),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: const Color(0xFFCEFF32).withValues(alpha: 0.5), width: 1),
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    if (Platform.isIOS) {
                      _apriSelettoreSuonoIOS(
                        channelId: channelId,
                        channelTitle: title,
                        onUpdated: onStateChanged,
                      );
                    } else {
                      PushNotificationService.instance.openChannelSettings(channelId);
                    }
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.play_arrow_rounded, size: 16, color: Colors.white),
                  label: Text(
                    'Test Notifica',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B6CFF),
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    PushNotificationService.instance.triggerTestNotification(
                      channelId: channelId,
                      title: testTitle,
                      body: testBody,
                    );
                    AppToast.showSuccess(
                      context,
                      'Notifica Inviata 🔔',
                      'Ascolta il suono della notifica nella tendina!',
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _mostraAvvisoStessoEventoBlocco(String eventoTitolo) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFCEFF32), width: 1.4),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Color(0xFFCEFF32), size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Blocco non disponibile',
                style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          'Al momento siete entrambi nello stesso evento ("$eventoTitolo"), quindi non puoi bloccarlo.\n\nUna volta concluso l\'evento potrai bloccarlo.',
          style: GoogleFonts.inter(color: const Color(0xFFD8D2EE), fontSize: 13, height: 1.45),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFCEFF32),
                foregroundColor: const Color(0xFF100B20),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => Navigator.of(dCtx).pop(),
              child: Text('HO CAPITO', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confermaBloccoUtente(String targetNick, {VoidCallback? onBlocked}) async {
    final sharedEvTitle = await _viewModel.verificaEventoAttivoInComune(targetNick);
    if (!mounted) return;
    if (sharedEvTitle != null) {
      _mostraAvvisoStessoEventoBlocco(sharedEvTitle);
      return;
    }

    final rootCtx = context;
    showDialog(
      context: rootCtx,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1B1433),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.block_rounded, color: Color(0xFFFF5C6C), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Bloccare @$targetNick?',
                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sei sicuro di voler bloccare @$targetNick?',
                style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Text(
                '• Verrà rimosso permanentemente dalla tua lista amici.\n'
                '• Non potrete più invitarvi a vicenda ad eventi né interagire nel gioco.\n'
                '• Riceverà una notifica che lo informa del blocco.',
                style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF35E08A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFF35E08A), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Potrai sbloccarlo in qualsiasi momento dalla tua Area Riservata nella sezione "Utenti Bloccati".',
                        style: GoogleFonts.inter(color: const Color(0xFFA0F7C8), fontSize: 11, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('ANNULLA', style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF5C6C),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.of(ctx).pop();
                try {
                  final ok = await _viewModel.bloccaUtente(targetNick);
                  if (!rootCtx.mounted) return;
                  if (ok) {
                    if (onBlocked != null) onBlocked();
                    setState(() {});
                    AppToast.showSuccess(rootCtx, 'Utente Bloccato 🚫', '@$targetNick è stato bloccato e rimosso dagli amici.');
                  } else {
                    AppToast.showError(rootCtx, 'Errore', 'Impossibile completare il blocco sul server.');
                  }
                } catch (e) {
                  if (!rootCtx.mounted) return;
                  final msg = e.toString().replaceAll('Exception: ', '');
                  AppToast.showWarning(rootCtx, 'Blocco non disponibile', msg, const Duration(seconds: 5));
                }
              },
              child: Text('SÌ, BLOCCA', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _mostraDialogSegnalaUtente(String targetNick) {
    final rootCtx = context;
    String motivoSelezionato = 'Profilo o foto offensiva';
    final dettagliCtrl = TextEditingController();

    showDialog(
      context: rootCtx,
      builder: (ctx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) => AlertDialog(
          backgroundColor: const Color(0xFF1B1433),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.flag_rounded, color: Color(0xFFFFB547), size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Segnala @$targetNick',
                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Seleziona il motivo della segnalazione:',
                  style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                ),
                const SizedBox(height: 10),
                ...['Profilo o foto offensiva', 'Comportamento scorretto nel gioco', 'Spam o messaggi indesiderati', 'Altro'].map((m) {
                  final isSelected = motivoSelezionato == m;
                  return InkWell(
                    onTap: () => setDlgState(() => motivoSelezionato = m),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                            color: isSelected ? const Color(0xFFFFB547) : const Color(0xFF8177A8),
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              m,
                              style: GoogleFonts.inter(
                                color: isSelected ? Colors.white : const Color(0xFFD8D2EE),
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 14),
                TextField(
                  controller: dettagliCtrl,
                  maxLines: 3,
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Dettagli aggiuntivi (facoltativo)...',
                    hintStyle: GoogleFonts.inter(color: const Color(0xFF8177A8), fontSize: 12),
                    filled: true,
                    fillColor: const Color(0xFF100B20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('ANNULLA', style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w600)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB547),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final dettagliText = dettagliCtrl.text.trim();
                Navigator.of(ctx).pop();
                final ok = await _viewModel.inviaSegnalazione(
                  segnalato: targetNick,
                  motivo: motivoSelezionato,
                  dettagli: dettagliText,
                );
                if (rootCtx.mounted) {
                  if (ok) {
                    AppToast.showSuccess(
                      rootCtx,
                      'Segnalazione Inviata 🛡️',
                      'Grazie! La segnalazione su @$targetNick è stata ricevuta dall\'Amministrazione.',
                    );
                  } else {
                    AppToast.showError(rootCtx, 'Errore', 'Impossibile inviare la segnalazione. Riprova.');
                  }
                }
              },
              child: Text('INVIA', style: GoogleFonts.poppins(color: const Color(0xFF100B20), fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _mostraModalUtentiBloccati() {
    final Set<String> unblockingNicks = {};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final bloccati = _viewModel.utente.utentiBloccati;
          return DraggableScrollableSheet(
            initialChildSize: 0.6,
            minChildSize: 0.4,
            maxChildSize: 0.85,
            expand: false,
            builder: (_, scrollController) => Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.block_rounded, color: Color(0xFFFF5C6C), size: 24),
                      const SizedBox(width: 10),
                      Text(
                        'Utenti Bloccati',
                        style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  Text(
                    'Gli utenti in questa lista non possono interagire con te. Puoi sbloccarli in qualsiasi momento.',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: bloccati.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF35E08A), size: 48),
                                const SizedBox(height: 12),
                                Text(
                                  'Nessun utente bloccato',
                                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Non hai bloccato alcun giocatore.',
                                  style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                                ),
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: scrollController,
                            itemCount: bloccati.length,
                            itemBuilder: (context, index) {
                              final nick = bloccati[index];
                              final isUnblocking = unblockingNicks.contains(nick);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF100B20),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFF493B73)),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: const Color(0xFF493B73),
                                      child: Text(
                                        nick.isNotEmpty ? nick[0].toUpperCase() : '?',
                                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        '@$nick',
                                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 14),
                                      ),
                                    ),
                                    ElevatedButton.icon(
                                      icon: isUnblocking
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                            )
                                          : const Icon(Icons.lock_open_rounded, size: 14, color: Colors.white),
                                      label: Text(
                                        isUnblocking ? 'Sblocco...' : 'Sblocca',
                                        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF35E08A),
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      onPressed: isUnblocking
                                          ? null
                                          : () async {
                                              setModalState(() {
                                                unblockingNicks.add(nick);
                                              });
                                              final ok = await _viewModel.sbloccaUtente(nick);
                                              if (mounted) {
                                                setModalState(() {
                                                  unblockingNicks.remove(nick);
                                                });
                                                setState(() {});
                                                if (ok) {
                                                  AppToast.showSuccess(context, 'Utente Sbloccato', '@$nick è stato sbloccato e riaggiunto agli amici.');
                                                } else {
                                                  AppToast.showError(context, 'Errore', 'Impossibile sbloccare l\'utente. Riprova.');
                                                }
                                              }
                                            },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _mostraModalCentroModerazione() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _viewModel.getSegnalazioni(),
        builder: (context, snapshot) {
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          final segnalazioni = snapshot.data ?? [];

          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.5,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollController) => StatefulBuilder(
              builder: (context, setSheetState) => Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFB547).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.shield_rounded, color: Color(0xFFFFB547), size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Centro Moderazione',
                                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              Text(
                                'Gestione segnalazioni community (Apple Guideline 1.2)',
                                style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (isLoading)
                      const Expanded(child: Center(child: CircularProgressIndicator(color: Color(0xFFFFB547))))
                    else if (segnalazioni.isEmpty)
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.verified_user_rounded, color: Color(0xFF35E08A), size: 48),
                              const SizedBox(height: 12),
                              Text('Nessuna segnalazione', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text('Tutti gli utenti stanno rispettando le regole!', style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12)),
                            ],
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: ListView.builder(
                          controller: scrollController,
                          itemCount: segnalazioni.length,
                          itemBuilder: (context, index) {
                            final s = segnalazioni[index];
                            final id = s['id'] ?? '';
                            final segnalatore = s['segnalatore'] ?? '';
                            final segnalato = s['segnalato'] ?? '';
                            final motivo = s['motivo'] ?? '';
                            final dettagli = s['dettagli'] ?? '';
                            final stato = (s['stato'] ?? 'in_attesa').toString();

                            Color statoColor = const Color(0xFFFFB547);
                            if (stato == 'ammonito') statoColor = const Color(0xFF55C7FF);
                            if (stato == 'bannato') statoColor = const Color(0xFFFF5C6C);
                            if (stato == 'archiviata' || stato == 'riabilitato') statoColor = const Color(0xFF35E08A);

                            final bool isGiaAmmonito = ApiService().haAmmonizioneAttiva(
                              segnalato,
                              segnalazioni,
                              excludeId: id,
                            );

                            Future<void> eseguiConConferma(String rawAzione) async {
                              final bool giaAmmonitoOra = ApiService().haAmmonizioneAttiva(
                                segnalato,
                                segnalazioni,
                                excludeId: id,
                              );
                              final String azione = (rawAzione == 'ammonisci' && giaAmmonitoOra)
                                  ? 'banna_seconda_ammonizione'
                                  : rawAzione;

                              final confermato = await _confermaAzioneModerazione(
                                context: context,
                                azione: azione,
                                segnalato: segnalato,
                              );
                              if (confermato != true) return;

                              final ok = await _viewModel.gestisciSegnalazione(
                                segnalazioneId: id,
                                azione: azione,
                                segnalato: segnalato,
                              );
                              if (!ok || !context.mounted) return;

                              if (azione == 'ammonisci') {
                                AppToast.showSuccess(context, '1ª Ammonizione Inviata', 'Richiamo ufficiale inviato a @$segnalato.');
                                setSheetState(() {
                                  s['stato'] = 'ammonito';
                                  s['ammonizioneScontata'] = false;
                                  for (var item in segnalazioni) {
                                    if (ApiService().isSamePerson((item['segnalato'] ?? '').toString(), segnalato)) {
                                      item['giaAmmonito'] = true;
                                    }
                                  }
                                });
                              } else if (azione == 'banna_seconda_ammonizione') {
                                AppToast.showSuccess(context, '2ª Ammonizione: Account Sospeso', '@$segnalato ha raggiunto 2 ammonizioni ed è stato bannato.');
                                setSheetState(() {
                                  s['stato'] = 'bannato';
                                  for (var item in segnalazioni) {
                                    if (ApiService().isSamePerson((item['segnalato'] ?? '').toString(), segnalato)) {
                                      item['giaAmmonito'] = false;
                                      if (item['stato'] == 'ammonito') {
                                        item['ammonizioneScontata'] = true;
                                      }
                                    }
                                  }
                                });
                              } else if (azione == 'banna') {
                                AppToast.showSuccess(context, 'Account Sospeso', '@$segnalato è stato bannato ed espulso dall\'app.');
                                setSheetState(() {
                                  s['stato'] = 'bannato';
                                  for (var item in segnalazioni) {
                                    if (ApiService().isSamePerson((item['segnalato'] ?? '').toString(), segnalato)) {
                                      item['giaAmmonito'] = false;
                                      if (item['stato'] == 'ammonito') {
                                        item['ammonizioneScontata'] = true;
                                      }
                                    }
                                  }
                                });
                              } else if (azione == 'sbanna') {
                                AppToast.showSuccess(context, 'Account Riabilitato', 'Il ban di @$segnalato è stato rimosso e le ammonizioni azzerate.');
                                setSheetState(() {
                                  s['stato'] = 'riabilitato';
                                  for (var item in segnalazioni) {
                                    if (ApiService().isSamePerson((item['segnalato'] ?? '').toString(), segnalato)) {
                                      item['giaAmmonito'] = false;
                                      if (item['stato'] == 'ammonito') {
                                        item['ammonizioneScontata'] = true;
                                      }
                                    }
                                  }
                                });
                              } else if (azione == 'archivia') {
                                AppToast.showSuccess(context, 'Pratica Archiviata', 'La segnalazione è stata archiviata definitivamente.');
                                setSheetState(() => s['stato'] = 'archiviata');
                              } else if (azione == 'elimina') {
                                AppToast.showInfo(context, 'Segnalazione Rimossa', 'Pratica rimossa dall\'elenco.');
                                setSheetState(() => segnalazioni.removeAt(index));
                              }
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF100B20),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: const Color(0xFF493B73)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        '@$segnalato',
                                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: const Color(0xFFFFB3BA), fontSize: 15),
                                      ),
                                      if (stato == 'in_attesa' && isGiaAmmonito) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFB547).withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(5),
                                            border: Border.all(color: const Color(0xFFFFB547).withValues(alpha: 0.5)),
                                          ),
                                          child: Text(
                                            '🟨 GIÀ AMMONITO (1/2)',
                                            style: GoogleFonts.poppins(fontSize: 9, fontWeight: FontWeight.bold, color: const Color(0xFFD9FF5A)),
                                          ),
                                        ),
                                      ],
                                      const Spacer(),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: statoColor.withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: statoColor.withValues(alpha: 0.4)),
                                        ),
                                        child: Text(
                                          stato.toUpperCase(),
                                          style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, color: statoColor),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      PopupMenuButton<String>(
                                        tooltip: 'Rimuovi pratica dall\'elenco',
                                        color: const Color(0xFF1B1433),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                          side: const BorderSide(color: Color(0xFF493B73)),
                                        ),
                                        icon: const Icon(Icons.more_vert_rounded, color: Color(0xFFD8D2EE), size: 20),
                                        onSelected: (val) => eseguiConConferma(val),
                                        itemBuilder: (_) => [
                                          PopupMenuItem(
                                            value: 'elimina',
                                            child: Row(
                                              children: [
                                                const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF8A96), size: 18),
                                                const SizedBox(width: 10),
                                                Text('Rimuovi segnalazione', style: GoogleFonts.inter(color: const Color(0xFFFF8A96), fontSize: 13)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Segnalato da: @$segnalatore • $motivo',
                                    style: GoogleFonts.inter(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                                  ),
                                  if (dettagli.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      '"$dettagli"',
                                      style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7), fontStyle: FontStyle.italic),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  if (stato == 'in_attesa')
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            icon: const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFF55C7FF)),
                                            label: Text('Ammonisci', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF55C7FF))),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: Color(0xFF55C7FF)),
                                              padding: const EdgeInsets.symmetric(vertical: 8),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            onPressed: () => eseguiConConferma('ammonisci'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            icon: const Icon(Icons.gavel_rounded, size: 14, color: Color(0xFFFF5C6C)),
                                            label: Text('Banna', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFFF5C6C))),
                                            style: OutlinedButton.styleFrom(
                                              side: const BorderSide(color: Color(0xFFFF5C6C)),
                                              padding: const EdgeInsets.symmetric(vertical: 8),
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            onPressed: () => eseguiConConferma('banna'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          icon: const Icon(Icons.archive_outlined, color: Color(0xFFAAA1C7), size: 15),
                                          label: Text('Archivia', style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFD8D2EE))),
                                          style: OutlinedButton.styleFrom(
                                            side: const BorderSide(color: Color(0xFF5D4E89)),
                                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          onPressed: () => eseguiConConferma('archivia'),
                                        ),
                                      ],
                                    )
                                  else if (stato == 'bannato')
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        icon: const Icon(Icons.lock_open_rounded, size: 15, color: Color(0xFF35E08A)),
                                        label: Text(
                                          'Rimuovi Ban / Riabilita @$segnalato',
                                          style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF35E08A)),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(color: Color(0xFF35E08A)),
                                          padding: const EdgeInsets.symmetric(vertical: 9),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () => eseguiConConferma('sbanna'),
                                      ),
                                    )
                                  else
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.04),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.lock_clock_rounded, size: 14, color: statoColor),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'Decisione definitiva (${stato.toUpperCase()}) • Usa ⋮ per rimuovere dall\'elenco',
                                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<bool?> _confermaAzioneModerazione({
    required BuildContext context,
    required String azione,
    required String segnalato,
  }) {
    String titolo = '';
    String sottotitolo = '';
    List<String> conseguenze = [];
    Color accentColor = const Color(0xFFFFB547);
    IconData iconData = Icons.shield_rounded;
    String confirmLabel = 'CONFERMA';

    if (azione == 'ammonisci') {
      titolo = 'Sei sicuro di voler ammonire @$segnalato?';
      sottotitolo = 'Questa decisione sarà definitiva e comporterà quanto segue:';
      conseguenze = [
        'Verrà inviata la 1ª notifica ufficiale di richiamo (sia Push che In-App) a @$segnalato.',
        'La pratica verrà chiusa definitivamente con lo stato "AMMONITO".',
        'L\'account di @$segnalato resterà attivo (1ª ammonizione su 2), ma alla prossima ammonizione scatterà automaticamente il BAN.',
      ];
      accentColor = const Color(0xFF55C7FF);
      iconData = Icons.warning_amber_rounded;
      confirmLabel = 'SÌ, AMMONISCI (1/2)';
    } else if (azione == 'banna_seconda_ammonizione') {
      titolo = '⚠️ 2ª Ammonizione: Scatta il Ban per @$segnalato!';
      sottotitolo = '@$segnalato è già stato ammonito in precedenza. Con la seconda ammonizione scatterà il blocco dell\'account:';
      conseguenze = [
        'Somma di ammonizioni (2/2): l\'account di @$segnalato NON resterà attivo ma verrà immediatamente SOSPESO (Bannato).',
        'Se @$segnalato ha l\'app aperta, verrà espulso in tempo reale con un avviso bloccante.',
        'Riceverà una notifica Push e In-App di sospensione dell\'account per seconda ammonizione.',
        'La decisione su questa pratica sarà definitiva.',
      ];
      accentColor = const Color(0xFFFF5C6C);
      iconData = Icons.gavel_rounded;
      confirmLabel = 'SÌ, AMMONISCI E BANNA';
    } else if (azione == 'banna') {
      titolo = 'Sei sicuro di voler bannare @$segnalato?';
      sottotitolo = 'Questa decisione sarà definitiva e comporterà quanto segue:';
      conseguenze = [
        'L\'account di @$segnalato verrà immediatamente sospeso dal sistema.',
        'Se @$segnalato ha l\'app aperta, verrà espulso in tempo reale con un avviso bloccante.',
        'Non potrà più accedere a FantaEventi finché non deciderai di riabilitarlo.',
        'Riceverà una notifica Push e In-App di sospensione dell\'account.',
      ];
      accentColor = const Color(0xFFFF5C6C);
      iconData = Icons.gavel_rounded;
      confirmLabel = 'SÌ, BANNA ACCOUNT';
    } else if (azione == 'sbanna') {
      titolo = 'Sei sicuro di voler riabilitare @$segnalato?';
      sottotitolo = 'Questa azione comporterà quanto segue:';
      conseguenze = [
        'La sospensione dell\'account di @$segnalato verrà revocata immediatamente e le ammonizioni precedenti verranno azzerate.',
        '@$segnalato potrà tornare ad effettuare il login e partecipare agli eventi.',
        'Riceverà una notifica Push e In-App di riabilitazione del profilo.',
      ];
      accentColor = const Color(0xFF35E08A);
      iconData = Icons.lock_open_rounded;
      confirmLabel = 'SÌ, RIABILITA';
    } else if (azione == 'archivia') {
      titolo = 'Sei sicuro di voler archiviare la pratica?';
      sottotitolo = 'Questa decisione sarà definitiva e comporterà quanto segue:';
      conseguenze = [
        'La segnalazione verrà chiusa definitivamente con lo stato "ARCHIVIATA".',
        'Non verrà applicata alcuna sanzione o ammonizione a @$segnalato.',
        'Una volta archiviata non sarà più possibile modificare la decisione (potrai solo rimuovere la pratica dall\'elenco tramite il menù ⋮).',
      ];
      accentColor = const Color(0xFF35E08A);
      iconData = Icons.archive_outlined;
      confirmLabel = 'SÌ, ARCHIVIA';
    } else if (azione == 'elimina') {
      titolo = 'Sei sicuro di voler rimuovere questa segnalazione?';
      sottotitolo = 'Questa azione comporterà quanto segue:';
      conseguenze = [
        'La pratica verrà rimossa dall\'elenco per mantenere ordinato il Centro Moderazione.',
        'Lo stato dell\'account e le eventuali ammonizioni attive di @$segnalato rimarranno invariate.',
      ];
      accentColor = const Color(0xFFFF8A96);
      iconData = Icons.delete_outline_rounded;
      confirmLabel = 'SÌ, RIMUOVI';
    }

    return showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: accentColor.withValues(alpha: 0.6), width: 1.5),
        ),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(iconData, color: accentColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                titolo,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sottotitolo,
              style: GoogleFonts.inter(
                color: const Color(0xFFAAA1C7),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            ...conseguenze.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: accentColor, fontWeight: FontWeight.bold, fontSize: 14)),
                    Expanded(
                      child: Text(
                        c,
                        style: GoogleFonts.inter(color: const Color(0xFFE9E5F8), fontSize: 12.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(
              'ANNULLA',
              style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: Text(
              confirmLabel,
              style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
