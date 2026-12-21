import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../viewmodels/var_view_model.dart';
import '../widgets/acid_night_icons.dart';
import '../widgets/app_toast.dart';

class VarWitnessModal extends StatefulWidget {
  final String varId;
  final VoidCallback onVoted;

  const VarWitnessModal({
    super.key,
    required this.varId,
    required this.onVoted,
  });

  @override
  State<VarWitnessModal> createState() => _VarWitnessModalState();
}

class _VarWitnessModalState extends State<VarWitnessModal> {
  late final VarDetailViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = VarDetailViewModel(widget.varId);
    _viewModel.caricaRichiesta();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _apriFotoFullScreen(Uint8List imageBytes) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.95),
      barrierDismissible: true,
      builder: (ctx) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.pop(ctx),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: GestureDetector(
                  onTap: () {}, // Evita chiusura se si tocca la foto
                  child: InteractiveViewer(
                    panEnabled: true,
                    boundaryMargin: const EdgeInsets.all(20),
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: Image.memory(
                      imageBytes,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 40,
                right: 20,
                child: SafeArea(
                  child: IconButton(
                    icon: const CircleAvatar(
                      backgroundColor: Colors.black54,
                      child: Icon(Icons.close, color: Colors.white, size: 22),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _esprimiVoto(bool conferma) async {
    try {
      final success = await _viewModel.votaTestimonianza(conferma);
      if (mounted) {
        if (success) {
          Navigator.pop(context);
          AppToast.showInfo(
            context,
            'Testimonianza Registrata ⚖️',
            conferma
                ? 'Hai confermato l\'accaduto al F.E.A.R.'
                : 'Hai smentito l\'accaduto al F.E.A.R.',
          );
          widget.onVoted();
        } else {
          AppToast.showError(
            context,
            'Errore Testimonianza',
            'Impossibile registrare il voto: il caso potrebbe essere già stato chiuso dall\'arbitro.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Errore Testimonianza',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final isLoading = _viewModel.isLoading;
        final richiesta = _viewModel.richiesta;
        final cachedPhotoBytes = _viewModel.cachedPhotoBytes;
        final isVoting = _viewModel.isProcessing;

        if (isLoading) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1433),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: Color(0xFFCEFF32)),
        ),
      );
    }

    if (richiesta == null) {
      return Container(
        padding: const EdgeInsets.all(30),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1433),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Color(0xFFFF5C6C)),
            const SizedBox(height: 12),
            Text(
              'Richiesta F.E.A.R. non disponibile.',
              style: GoogleFonts.inter(color: Colors.white),
            ),
          ],
        ),
      );
    }

    final req = richiesta;
    final myNick = _viewModel.currentUserNick.trim().toLowerCase();
    final bool hasAlreadyVoted = req.votiTestimoni.containsKey(myNick);
    final bool? myVote = req.votiTestimoni[myNick];
    final bool isAlreadyDecided = !req.isPending;

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF1B1433),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // HEADER MODALE
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF100B20),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF55C7FF), width: 1.4),
                  ),
                  child: const Acid3dIcon(AcidNightAssets.avvocato, size: 29),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Testimonianza al F.E.A.R.',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Sei stato indicato come testimone oculare',
                        style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // SCHEDA EVENTO E BONUS/MALUS
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF493B73)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Evento: ${req.eventoTitolo}',
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                      ),
                      const Spacer(),
                      Text(
                        '${req.isBonus ? "+" : ""}${req.punti} PT',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: req.isBonus ? const Color(0xFF35E08A) : const Color(0xFFFF5C6C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    req.bonusMalusTitolo,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    req.isBonus
                        ? '👤 Richiedente: ${req.richiedente}'
                        : '🚨 Denuncia di ${req.richiedente} contro ${req.bersaglio}',
                    style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFCEFF32), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // COSA DICHIARA IL RICHIEDENTE
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF493B73)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dichiarazione:',
                    style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFAAA1C7)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    req.descrizione,
                    style: GoogleFonts.inter(fontSize: 13, color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // FOTO ALLEGATA
            if (cachedPhotoBytes != null) ...[
              Text(
                '📸 Prova Fotografica (Tocca per ingrandire):',
                style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => _apriFotoFullScreen(cachedPhotoBytes),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  height: 160,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF8B6CFF), width: 1.5),
                    image: DecorationImage(
                      image: MemoryImage(cachedPhotoBytes),
                      fit: BoxFit.cover,
                    ),
                  ),
                  alignment: Alignment.bottomRight,
                  padding: const EdgeInsets.all(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('Tocca per ingrandire', style: TextStyle(color: Colors.white, fontSize: 11)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // STATO CASO: DECISO O GIÀ VOTATO
            if (isAlreadyDecided) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF493B73).withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF8177A8)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFFAAA1C7), size: 28),
                    const SizedBox(height: 8),
                    Text(
                      'Decisione già presa dal Giudice (${req.isApprovata ? "Convalidata ✅" : "Respinta ❌"}).\nIl tuo voto non è più necessario.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(fontSize: 12, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ] else if (hasAlreadyVoted) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: myVote == true
                      ? const Color(0xFF35E08A).withValues(alpha: 0.2)
                      : const Color(0xFFFF5C6C).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: myVote == true ? const Color(0xFF35E08A) : const Color(0xFFFF5C6C),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      myVote == true ? Icons.check_circle_rounded : Icons.cancel_rounded,
                      color: myVote == true ? const Color(0xFF35E08A) : const Color(0xFFFF5C6C),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      myVote == true ? 'HAI CONFERMATO L\'ACCADUTO' : 'HAI NEGATO L\'ACCADUTO',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: myVote == true ? const Color(0xFF35E08A) : const Color(0xFFFF5C6C),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // DOMANDA DI TESTIMONIANZA
              Text(
                '❓ Confermi che quanto descritto è realmente accaduto?',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFCEFF32),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isVoting ? null : () => _esprimiVoto(true),
                      icon: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                      label: Text(
                        'CONFERMO ✅',
                        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF35E08A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isVoting ? null : () => _esprimiVoto(false),
                      icon: const Icon(Icons.cancel_rounded, color: Colors.white, size: 18),
                      label: Text(
                        'NEGO ❌',
                        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5C6C),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
      },
    );
  }
}
