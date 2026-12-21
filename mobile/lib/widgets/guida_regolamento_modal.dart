import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import 'acid_night_icons.dart';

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

          // Header con indicatore slide e tasto Chiudi
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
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

          // Contenuto PageView (6 Slide 100% Acid Night 3D)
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
                          Acid3dIcon(
                            widget.isFirstAccess
                                ? AcidNightAssets.medagliaBadge
                                : AcidNightAssets.trofeoVittoria,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              widget.isFirstAccess
                                  ? 'INIZIA TUTORIAL GUIDATO (+100 XP)'
                                  : 'HO CAPITO, ANDIAMO A GIOCARE!',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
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
      headerAsset: AcidNightAssets.feMonogramma,
      badge: 'BENVENUTO',
      title: 'Cos\'è FantaEventi?',
      subtitle: 'Come trasformare qualsiasi serata in un gioco tra amici',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.amici,
          title: 'Un gioco a punti tra amici dal vivo',
          description:
              'FantaEventi trasforma qualsiasi momento reale (feste di compleanno, cene, lauree, serate o vacanze) in una sfida a punti entusiasmante. Tutti i partecipanti sono giocatori attivi e protagonisti!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.eventoFesta,
          title: 'Crea l\'Evento o Unisciti alla Festa',
          description:
              'L\'organizzatore crea l\'evento in pochi secondi, seleziona il luogo (anche scegliendolo direttamente sulla mappa interattiva!) e invita gli amici.',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.trofeoVittoria,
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
      headerAsset: AcidNightAssets.bonusPlus,
      badge: 'LE REGOLE DEL GIOCO',
      title: 'Bonus, Malus & Punti',
      subtitle: 'Cosa sono e come vengono convalidati democraticamente',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.bonusPlus,
          title: 'Cosa sono i Bonus (+)',
          description:
              'Sono le azioni divertenti, eroiche o goliardiche della serata (es. cantare al karaoke, portare il dolce, fare un brindisi) che ti fanno guadagnare punti preziosi.',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.malusMinus,
          title: 'Cosa sono i Malus (-)',
          description:
              'Sono le gaffe, le distrazioni o le penalità concordate (es. rovesciare un bicchiere, arrivare con 30 minuti di ritardo) che sottraggono punti dal punteggio.',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.votoUrna,
          title: 'La Proposta & Il Quorum Democratico',
          description:
              'Chiunque partecipa all\'evento può proporre una nuova regola di Bonus o Malus. La community vota democraticamente a favore (PRO) o contro (CONTRO): se supera il Quorum, la regola diventa ufficiale!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.vipCorona,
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
      headerAsset: AcidNightAssets.fearTribunale,
      badge: 'FANTA EVENTI ASSISTANT REFEREE',
      title: 'Il Tribunale del F.E.A.R.',
      subtitle: 'Fanta Eventi Assistant Referee: giustizia arbitrale senza scampo',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.avvocato,
          title: 'Che cos\'è il F.E.A.R.?',
          description:
              'F.E.A.R. sta per "Fanta Eventi Assistant Referee"! È il tribunale ufficiale di FantaEventi per risolvere ogni contestazione durante la serata: se qualcuno nega un malus o rivendica un bonus contestato, si chiama il F.E.A.R.!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.eventoFesta,
          title: 'Attivo solo ad Evento "In Corso"',
          description:
              'Il pulsante [ F.E.A.R. ] si sblocca e può essere utilizzato dai partecipanti esclusivamente quando l\'evento è ufficialmente iniziato e in svolgimento.',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.giustiziere,
          title: 'Giudice Arbitro e Testimoni in Diretta Live',
          description:
              'Chi apre la chiamata al F.E.A.R. sceglie chi segnalare, descrive l\'accaduto e può indicare amici testimoni presenti: i voti dei testimoni si aggiornano in tempo reale sul telefono del Giudice mentre esamina il caso!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.malusMinus,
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
      headerAsset: AcidNightAssets.fotocameraAlbum,
      badge: 'CONSIGLIO D\'ORO',
      title: 'La Prova Fotografica',
      subtitle: 'Scatta al momento giusto per vincere ogni contestazione!',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.fotocameraAlbum,
          title: 'Scatta quando vedi un Bonus o un Malus',
          description:
              'Quando tu o un tuo amico compiete un Bonus, oppure quando vedi qualcuno fare una figuraccia memorabile o compiere un Malus dell\'evento, tira subito fuori lo smartphone e scatta una foto!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.giustiziere,
          title: 'Perché la foto è così importante?',
          description:
              'Scattare la foto è opzionale, ma utilissimo: se qualcuno dovesse negare l\'episodio o contestare il punteggio, la foto sarà la prova schiacciante e inconfutabile che potrai allegare al Tribunale del F.E.A.R. per togliere ogni dubbio al Giudice!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.sbirro,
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
      headerAsset: AcidNightAssets.trofeoVittoria,
      badge: 'GLORIA & BACHECA',
      title: 'Classifica & Titoli d\'Onore',
      subtitle: 'Come si vince e i trofei permanenti della tua bacheca',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.trofeoVittoria,
          title: 'Il Podio e la Gloria Eterna',
          description:
              'A fine evento, chi ha totalizzato più punti vince la coppa e riceve il prestigioso Trofeo Vincitore permanente nella propria Sala Trofei! (Se tutti i partecipanti escono e resta solo l\'organizzatore, l\'evento si interrompe senza trofei).',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.campione,
          title: 'I 6 Titoli Speciali di Fine Evento',
          description:
              'Al termine di ogni evento l\'algoritmo incorona i protagonisti della serata con 6 riconoscimenti ufficiali:',
          extraChild: Column(
            children: [
              const SizedBox(height: 10),
              _buildMiniTrophyRow(
                AcidNightAssets.campione,
                'Il Campione',
                '1° classificato ufficiale della serata.',
                const Color(0xFFCEFF32),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.reMalus,
                'Il Re dei Malus',
                'Chi ha collezionato più penalità.',
                const Color(0xFFFF5C6C),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.avvocato,
                'L\'Avvocato',
                'Il più attivo tra votazioni e proposte.',
                const Color(0xFF55C7FF),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.fantasma,
                'Il Fantasma',
                'Chi ha fatto il minimo indispensabile.',
                const Color(0xFFAAA1C7),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.sbirro,
                'Lo Sbirro',
                'Chi ha inviato più denunce malus al F.E.A.R. (convalidate o no).',
                const Color(0xFFFF8A3D),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.giustiziere,
                'Il Giustiziere',
                'Chi ha ottenuto più chiamate F.E.A.R. convalidate e approvate.',
                const Color(0xFF35E08A),
              ),
            ],
          ),
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.fotocameraAlbum,
          title: 'Rullino Segreto, Album Roast AI & Salvataggio',
          description:
              'Negli eventi di almeno 20 minuti, tutti i partecipanti confermati possono scattare o caricare foto illimitate nel Rullino Segreto mentre l\'evento è in programma o in corso: nessuna foto può essere rivista fino alla fine! Appena l\'evento è Concluso, si sblocca l\'Album scorrevole con le battute pungenti dell\'AI e il tasto per salvare tutto l\'album!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.amici,
          title: 'Codice Amico & Un Profilo per Dispositivo',
          description:
              'Nel tuo profilo trovi il tuo Codice Amico esclusivo da condividere agli amici per sfidarli negli eventi. Per proteggere punti, valuta e notifiche, ogni profilo resta collegato su un solo smartphone attivo alla volta.',
        ),
      ],
    );
  }

  // ==========================================
  // SLIDE 6: FANTASPICCI, NEGOZIO & ARMADIETTO
  // ==========================================
  Widget _buildSlide6() {
    return _buildSlideContainer(
      headerAsset: AcidNightAssets.logoMonete,
      badge: 'STILE & PERSONALIZZAZIONE',
      title: 'FantaSpicci & FantaStore',
      subtitle: 'Come personalizzare il tuo profilo e sfoggiarlo in classifica',
      items: [
        _buildInfoItem(
          assetPath: AcidNightAssets.logoMonete,
          title: 'Come si ottengono i FantaSpicci?',
          description:
              'Accumula FantaSpicci gratis giocando o sbloccali dallo Shop:',
          extraChild: Column(
            children: [
              const SizedBox(height: 10),
              _buildMiniTrophyRow(
                AcidNightAssets.regaloDaily,
                'Regalo Giornaliero (+20 FS)',
                'Riscattabile gratuitamente ogni giorno allo scattare della mezzanotte.',
                const Color(0xFFCEFF32),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.logoMonete,
                'Conversione Punti Fanta (20 PT = 1 FS)',
                'Tocca la card "Punti Fanta" nel tuo Profilo per convertirli in FantaSpicci.',
                const Color(0xFFCEFF32),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.trofeoVittoria,
                'Premi Podio Eventi (+25 / +15 / +10 FS)',
                'Per 1°, 2° e 3° posto negli eventi reali (min. 1 ora, 2 partecipanti e 1 regola, max 2 podi/giorno).',
                const Color(0xFF35E08A),
              ),
              _buildMiniTrophyRow(
                AcidNightAssets.ciakVideo,
                'Spot Video (+10 FS) & Shop Pacchetti',
                'Fino a 5 video premio al giorno, 5 tagli nello Shop (200–20.000 FS) e +250 FS/mese col VIP No-Ads!',
                const Color(0xFFB99AFF),
              ),
            ],
          ),
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.negozio,
          title: 'Negozio & Sblocco a Livelli',
          description:
              'Tocca il pulsante lime con il Carrello in basso a sinistra nella Home e apri il "Negozio": trovi oltre 45 oggetti tra Accessori sopra la foto (corone, fiocchi, aureola, corna...), Cornici luminose e Targhette sotto il nome, più i 10 Personaggi ufficiali nel Profilo!',
        ),
        _buildInfoItem(
          assetPath: AcidNightAssets.armadietto,
          title: 'Il Mio Armadietto (Visibile a Tutti!)',
          description:
              'Ogni acquisto confermato va subito nel tuo "Armadietto": puoi indossare insieme 1 Accessorio + 1 Cornice + 1 Targhetta sotto il nickname, cambiarli o toglierli quando vuoi. Tutti vedranno il tuo look in Classifica Live, sul Podio e nella Lista Amici!',
        ),
      ],
    );
  }

  Widget _buildMiniTrophyRow(
    String assetPath,
    String label,
    String desc,
    Color accent,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            padding: const EdgeInsets.all(3),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1B1433),
              shape: BoxShape.circle,
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Acid3dIcon(assetPath, size: 21),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  TextSpan(
                    text: desc,
                    style: GoogleFonts.inter(
                      fontSize: 11.3,
                      height: 1.35,
                      color: const Color(0xFFD8D2EE),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlideContainer({
    required String headerAsset,
    required String badge,
    required String title,
    required String subtitle,
    required List<Widget> items,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF100B20),
                  border: Border.all(
                    color: const Color(0xFFCEFF32).withValues(alpha: 0.6),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFCEFF32).withValues(alpha: 0.2),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: Acid3dIcon(headerAsset, size: 36),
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
          ...items,
        ],
      ),
    );
  }

  Widget _buildInfoItem({
    required String assetPath,
    required String title,
    required String description,
    Widget? extraChild,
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
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1B1433),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF6E10F7).withValues(alpha: 0.45),
              ),
            ),
            child: Acid3dIcon(assetPath, size: 25),
          ),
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
                ?extraChild,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
