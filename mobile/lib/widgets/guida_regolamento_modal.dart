import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import 'fanta_store_widgets.dart';

class GuidaRegolamentoModal extends StatefulWidget {
  final bool isFirstAccess;
  const GuidaRegolamentoModal({super.key, this.isFirstAccess = false});

  static Future<bool?> mostra(BuildContext context, {bool isFirstAccess = false}) async {
    return await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      isDismissible: !isFirstAccess,
      enableDrag: !isFirstAccess,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (ctx) => PopScope(
        canPop: !isFirstAccess,
        child: GuidaRegolamentoModal(isFirstAccess: isFirstAccess),
      ),
    );
  }

  @override
  State<GuidaRegolamentoModal> createState() => _GuidaRegolamentoModalState();
}

class _GuidaRegolamentoModalState extends State<GuidaRegolamentoModal> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  final ApiService _apiService = ApiService();

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _chiudiGuida({bool startTutorial = false}) {
    if (!startTutorial) {
      _apiService.segnaGuidaRegoleCompletata(awardXp: false);
    }
    if (mounted) {
      Navigator.of(context).pop(startTutorial);
    }
  }

  void _prossimaPagina() {
    if (_currentPage < 5) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _chiudiGuida(startTutorial: widget.isFirstAccess);
    }
  }

  void _paginaPrecedente() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      height: screenHeight * 0.88,
      decoration: const BoxDecoration(
        color: Color(0xFF1B1433),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 24,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            width: 44,
            height: 4,
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF5D4E89),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header con indicatore slide e tasto Salta
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Indicatore pallini
                Row(
                  children: List.generate(6, (index) {
                    final isCurrent = index == _currentPage;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.only(right: 6),
                      width: isCurrent ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? const Color(0xFFCEFF32)
                            : const Color(0xFF5D4E89),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),

                // Tasto Chiudi (visibile solo quando si riapre la guida volontariamente, mai al primo accesso)
                if (!widget.isFirstAccess)
                  TextButton(
                    onPressed: () => _chiudiGuida(startTutorial: false),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                    child: Text(
                      'Chiudi',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFAAA1C7),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const Divider(color: Color(0xFF493B73), height: 1),

          // Contenuto PageView
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page;
                });
              },
              children: [
                _buildSlide1(),
                _buildSlide2(),
                _buildSlide3(),
                _buildSlide4(),
                _buildSlide5(),
                _buildSlide6(),
              ],
            ),
          ),

          const Divider(color: Color(0xFF493B73), height: 1),

          // Barra di navigazione inferiore
          Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 14,
              bottom: MediaQuery.of(context).padding.bottom + 14,
            ),
            child: _currentPage == 5
                ? SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => _chiudiGuida(startTutorial: widget.isFirstAccess),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFCEFF32),
                        foregroundColor: const Color(0xFF100B20),
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.isFirstAccess
                                ? '🎮 INIZIA TUTORIAL GUIDATO (+100 XP)'
                                : 'HO CAPITO, ANDIAMO A GIOCARE!',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(widget.isFirstAccess ? '✨' : '🚀', style: const TextStyle(fontSize: 18)),
                        ],
                      ),
                    ),
                  )
                : Row(
                    children: [
                      if (_currentPage > 0) ...[
                        OutlinedButton(
                          onPressed: _paginaPrecedente,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFAAA1C7),
                            side: const BorderSide(color: Color(0xFF5D4E89)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _prossimaPagina,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF6E10F7),
                              foregroundColor: Colors.white,
                              elevation: 2,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'AVANTI',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(Icons.arrow_forward_rounded, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SLIDE 1: BENVENUTO SU FANTAEVENTI
  // ==========================================
  Widget _buildSlide1() {
    return _buildSlideContainer(
      icon: '🎉',
      badge: 'BENVENUTO',
      title: 'Cos\'è FantaEventi?',
      subtitle: 'Come trasformare qualsiasi serata in un gioco tra amici',
      items: [
        _buildInfoItem(
          icon: '🎮',
          title: 'Un gioco a punti tra amici dal vivo',
          description:
              'FantaEventi trasforma qualsiasi momento reale (feste di compleanno, cene, lauree, serate o vacanze) in una sfida a punti entusiasmante. Tutti i partecipanti sono giocatori attivi e protagonisti!',
        ),
        _buildInfoItem(
          icon: '📅',
          title: 'Crea l\'Evento o Unisciti alla Festa',
          description:
              'L\'organizzatore crea l\'evento in pochi secondi, seleziona il luogo (anche scegliendolo direttamente sulla mappa interattiva!) e invita gli amici.',
        ),
        _buildInfoItem(
          icon: '🏆',
          title: 'Sfida dal vivo e Classifica Live',
          description:
              'Durante la festa compi bonus, evita i malus e segui la Classifica Live aggiornata in tempo reale per scoprire chi trionferà a fine serata!',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 2: MECCANICA BONUS, MALUS & VOTI
  // ==========================================
  Widget _buildSlide2() {
    return _buildSlideContainer(
      icon: '⚡',
      badge: 'LE REGOLE DEL GIOCO',
      title: 'Bonus, Malus & Punti',
      subtitle: 'Cosa sono e come vengono convalidati democraticamente',
      items: [
        _buildInfoItem(
          icon: '🌟',
          title: 'Cosa sono i Bonus (+)',
          description:
              'Sono le azioni divertenti, eroiche o goliardiche della serata (es. cantare al karaoke, portare il dolce, fare un brindisi) che ti fanno guadagnare punti preziosi.',
        ),
        _buildInfoItem(
          icon: '🚨',
          title: 'Cosa sono i Malus (-)',
          description:
              'Sono le gaffe, le distrazioni o le penalità concordate (es. rovesciare un bicchiere, arrivare con 30 minuti di ritardo) che sottraggono punti dal punteggio.',
        ),
        _buildInfoItem(
          icon: '🗳️',
          title: 'La Proposta & Il Quorum Democratico',
          description:
              'Chiunque partecipa all\'evento può proporre una nuova regola di Bonus o Malus. La community vota democraticamente a favore (PRO) o contro (CONTRO): se supera il Quorum, la regola diventa ufficiale!',
        ),
        _buildInfoItem(
          icon: '👑',
          title: 'Chi assegna i punti ai giocatori?',
          description:
              'È l\'Organizzatore dell\'evento che, durante lo svolgimento della serata, assegna effettivamente il bonus o il malus a chi ha compiuto l\'azione!',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 3: IL TRIBUNALE DEL F.E.A.R.
  // ==========================================
  Widget _buildSlide3() {
    return _buildSlideContainer(
      icon: '📺',
      badge: 'FANTA EVENTI ASSISTANT REFEREE',
      title: 'Il Tribunale del F.E.A.R.',
      subtitle: 'Fanta Eventi Assistant Referee: giustizia arbitrale senza scampo',
      items: [
        _buildInfoItem(
          icon: '⚖️',
          title: 'Che cos\'è il F.E.A.R.?',
          description:
              'F.E.A.R. sta per "Fanta Eventi Assistant Referee"! È il tribunale ufficiale di FantaEventi per risolvere ogni contestazione durante la serata: se qualcuno nega un malus o rivendica un bonus contestato, si chiama il F.E.A.R.!',
        ),
        _buildInfoItem(
          icon: '⏳',
          title: 'Attivo solo ad Evento "In Corso"',
          description:
              'Il pulsante [ 📺 F.E.A.R. ] si sblocca e può essere utilizzato dai partecipanti esclusivamente quando l\'evento è ufficialmente iniziato e in svolgimento.',
        ),
        _buildInfoItem(
          icon: '👨‍⚖️',
          title: 'Giudice Arbitro e Testimoni in Diretta Live',
          description:
              'Chi apre la chiamata al F.E.A.R. sceglie chi segnalare, descrive l\'accaduto e può indicare amici testimoni presenti: i voti dei testimoni si aggiornano in tempo reale sul telefono del Giudice mentre esamina il caso!',
        ),
        _buildInfoItem(
          icon: '🚨',
          title: 'Attenzione alla Falsa Testimonianza!',
          description:
              'Non fare il furbetto! Se accusi ingiustamente un amico con una denuncia inventata e il Giudice la respinge, subirai una sanzione d\'ufficio per Falsa Testimonianza con perdita secca di punti!',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 4: IL CONSIGLIO PRO: LA FOTO-PROVA
  // ==========================================
  Widget _buildSlide4() {
    return _buildSlideContainer(
      icon: '📸',
      badge: 'CONSIGLIO D\'ORO',
      title: 'La Prova Fotografica',
      subtitle: 'Scatta al momento giusto per vincere ogni contestazione!',
      items: [
        _buildInfoItem(
          icon: '🎯',
          title: 'Scatta quando vedi un Bonus o un Malus',
          description:
              'Quando tu o un tuo amico compiete un Bonus, oppure quando vedi qualcuno fare una figuraccia memorabile o compiere un Malus dell\'evento, tira subito fuori lo smartphone e scatta una foto!',
        ),
        _buildInfoItem(
          icon: '🛡️',
          title: 'Perché la foto è così importante?',
          description:
              'Scattare la foto è opzionale, ma utilissimo: se qualcuno dovesse negare l\'episodio o contestare il punteggio, la foto sarà la prova schiacciante e inconfutabile che potrai allegare al Tribunale del F.E.A.R. per togliere ogni dubbio al Giudice!',
        ),
        _buildInfoItem(
          icon: '🕵️',
          title: 'Bonus personale o Segnalazione Spia',
          description:
              'Puoi allegare la foto sia per richiedere l\'accredito di un tuo Bonus compiuto, sia per denunciare al F.E.A.R. un Malus commesso da un altro giocatore.',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 5: CLASSIFICA & TITOLI D'ONORE
  // ==========================================
  Widget _buildSlide5() {
    return _buildSlideContainer(
      icon: '🎖️',
      badge: 'GLORIA & BACHECA',
      title: 'Classifica & Titoli d\'Onore',
      subtitle: 'Come si vince e i trofei permanenti della tua bacheca',
      items: [
        _buildInfoItem(
          icon: '🏆',
          title: 'Il Podio e la Gloria Eterna',
          description:
              'A fine evento, chi ha totalizzato più punti vince la coppa e riceve il prestigioso Badge Vincitore permanente nella propria bacheca pubblica! (Se tutti i partecipanti escono e resta solo l\'organizzatore, l\'evento si interrompe senza trofei).',
        ),
        _buildInfoItem(
          icon: '🎭',
          title: 'I Titoli Speciali di Fine Evento',
          description:
              'Al termine dell\'evento l\'algoritmo incorona i protagonisti della serata:\n'
              '• 🤡 Re dei Malus: Chi ha collezionato più penalità.\n'
              '• ⚖️ L\'Avvocato: Chi ha partecipato a più votazioni e proposte.\n'
              '• 👻 Il Fantasma: Chi ha fatto il minimo indispensabile.\n'
              '• 🕵️ Lo Sbirro: Chi ha inviato più denunce malus al F.E.A.R. (convalidate o no).\n'
              '• ⚡ Il Giustiziere: Chi ha aperto più chiamate F.E.A.R. convalidate e approvate.',
        ),
        _buildInfoItem(
          icon: '🎞️',
          title: 'Rullino Segreto, Album Roast AI & Salvataggio',
          description:
              'Negli eventi di almeno 20 minuti, tutti i partecipanti confermati possono scattare o caricare foto illimitate nel Rullino Segreto mentre l\'evento è in programma o in corso: una volta confermata, nessuna foto può essere rivista fino alla fine! Appena l\'evento è Concluso, si sblocca l\'Album scorrevole in orizzontale con le battute pungenti dell\'AI e il tasto per salvare tutto l\'album!',
        ),
        _buildInfoItem(
          icon: '🆔',
          title: 'Codice Amico nel Profilo',
          description:
              'Nel tuo profilo trovi il tuo Codice Amico esclusivo da condividere ai tuoi compagni di avventure per creare la tua cerchia e sfidarli nei prossimi eventi!',
        ),
        _buildInfoItem(
          icon: '📱',
          title: 'Un Profilo, Un Dispositivo',
          description:
              'Per proteggere il tuo account, i tuoi punti e le tue notifiche personali, ogni profilo può restare collegato su un solo smartphone alla volta. Se accedi da un nuovo dispositivo, la sessione sul telefono precedente verrà scollegata automaticamente.',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 6: FANTASPICCI, NEGOZIO & ARMADIETTO
  // ==========================================
  Widget _buildSlide6() {
    return _buildSlideContainer(
      icon: '🪙',
      customIcon: const FantaCoinIcon(size: 30),
      badge: 'STILE & PERSONALIZZAZIONE',
      title: 'FantaSpicci & FantaStore',
      subtitle: 'Come personalizzare il tuo profilo e sfoggiarlo in classifica',
      items: [
        _buildInfoItem(
          icon: '🪙',
          customIcon: const FantaCoinIcon(size: 24),
          title: 'Come si ottengono i FantaSpicci?',
          description:
              '• 🎁 Regalo Giornaliero: Riscatta gratis +20 FantaSpicci ogni giorno allo scattare della mezzanotte nello Shop FantaSpicci!\n'
              '• 🔄 Conversione Punti Fanta: Nel tuo Profilo tocca la card "Punti Fanta" per convertirli in FantaSpicci (20 Punti Fanta = 1 FS).\n'
              '• 🏆 Podio Eventi: +25 FS al 1°, +15 FS al 2° e +10 FS al 3° posto (eventi reali di almeno 1 ora, min. 2 partecipanti e 1 regola assegnata, max 2 podi/giorno).\n'
              '• 🎬 Spot Volontari (+10 FS, fino a 5/giorno), Pacchetti Shop FantaSpicci (da 200 a 20.000 FS) e VIP No-Ads (2,49 €/mese con +250 FS/mese)!',
        ),
        _buildInfoItem(
          icon: '🏪',
          customIcon: const FantaNegozioIcon(size: 25),
          title: 'Negozio & Sblocco a Livelli',
          description:
              'Tocca il pulsante lime con il Carrello in basso a sinistra nella Home e apri il "Negozio": trovi oltre 45 oggetti tra Accessori sopra la foto (corone, fiocchi, aureola, corna...), Cornici luminose e Targhette sotto il nome. Gli oggetti più rari si sbloccano salendo di Livello XP!',
        ),
        _buildInfoItem(
          icon: '🎒',
          customIcon: const FantaArmadiettoIcon(size: 25),
          title: 'Il Mio Armadietto (Visibile a Tutti!)',
          description:
              'Ogni acquisto confermato è definitivo e va subito nel tuo "Armadietto" (sempre dal pulsante Carrello nella Home): puoi indossare insieme 1 Accessorio + 1 Cornice + 1 sola Targhetta sotto il nickname, cambiarli o toglierli quando vuoi. Tutti vedranno il tuo look in Classifica Live, sul Podio e nella Lista Amici!',
        ),
      ],
    );
  }

  // Helper per costruire il contenitore della slide
  Widget _buildSlideContainer({
    required String icon,
    required String badge,
    required String title,
    required String subtitle,
    required List<Widget> items,
    Widget? customIcon,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badge e Icona in testata
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF100B20),
                  border: Border.all(
                    color: const Color(0xFFCEFF32).withValues(alpha: 0.5),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFCEFF32).withValues(alpha: 0.2),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Center(
                  child: customIcon ?? Text(icon, style: const TextStyle(fontSize: 26)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6E10F7).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF6E10F7).withValues(alpha: 0.6)),
                      ),
                      child: Text(
                        badge,
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFB99AFF),
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: const Color(0xFFAAA1C7),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),

          // Elementi informativi
          ...items,
        ],
      ),
    );
  }

  Widget _buildInfoItem({
    required String icon,
    required String title,
    required String description,
    Widget? customIcon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF100B20),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF493B73)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          customIcon ?? Text(icon, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFCEFF32),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    height: 1.45,
                    color: const Color(0xFFE9E5F8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
