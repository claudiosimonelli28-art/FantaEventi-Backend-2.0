import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'acid_night_icons.dart';

enum ContextInfoType {
  creazioneEvento,
  dettaglioEvento,
  propostaBonusMalus,
  profilo,
  varSubmission,
  votazioniLive,
}

class InfoSectionData {
  final String assetPath;
  final String title;
  final String description;
  final List<String>? bulletPoints;

  const InfoSectionData({
    required this.assetPath,
    required this.title,
    required this.description,
    this.bulletPoints,
  });
}

class ContextInfoModal extends StatelessWidget {
  final ContextInfoType tipo;

  const ContextInfoModal({super.key, required this.tipo});

  static Future<void> mostra(BuildContext context, {required ContextInfoType tipo}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black87,
      builder: (ctx) => ContextInfoModal(tipo: tipo),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = _getConfig(tipo);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF100B20),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: Color(0xFF493B73), width: 1.5),
          left: BorderSide(color: Color(0xFF493B73), width: 1),
          right: BorderSide(color: Color(0xFF493B73), width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // DRAG HANDLE
          Center(
            child: Container(
              width: 44,
              height: 4.5,
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF5D4E89),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),

          // INTESTAZIONE MODALE CON ICONA 3D ACID NIGHT CENTRATA
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  padding: const EdgeInsets.all(6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1433),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: config.gradientColors.first.withValues(alpha: 0.75),
                      width: 1.6,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: config.gradientColors.first.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Acid3dIcon(config.badgeAsset, size: 33),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: config.gradientColors.first.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: config.gradientColors.first.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          config.categoryTag.toUpperCase(),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: config.gradientColors.first,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        config.title,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7), size: 24),
                  tooltip: 'Chiudi',
                ),
              ],
            ),
          ),

          const Divider(color: Color(0xFF1B1433), height: 1),

          // LISTA SEZIONI INFORMATIVE
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    config.subtitle,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: const Color(0xFFD8D2EE),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...config.sections.map((section) => _buildSectionCard(section)),
                ],
              ),
            ),
          ),

          // TASTO DI CHIUSURA IN BASSO
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: const BoxDecoration(
              color: Color(0xFF100B20),
              border: Border(top: BorderSide(color: Color(0xFF1B1433))),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFCEFF32),
                    foregroundColor: const Color(0xFF100B20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: Text(
                    'HO CAPITO, GRAZIE!',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: const Color(0xFF100B20),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<InlineSpan> _buildTextWithFsLogo(String text, TextStyle style) {
    final RegExp fsWord = RegExp(r'FantaSpicci(?:o)?', caseSensitive: false);
    final matches = fsWord.allMatches(text).toList();
    if (matches.isEmpty) {
      return [TextSpan(text: text, style: style)];
    }
    final List<InlineSpan> spans = [];
    int cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start), style: style));
      }
      final word = text.substring(m.start, m.end);
      spans.add(
        TextSpan(
          text: '$word ',
          style: style.copyWith(
            color: const Color(0xFFCEFF32),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Image.asset(
              AcidNightAssets.logoMonete,
              width: 14,
              height: 14,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: style));
    }
    return spans;
  }

  Widget _buildSectionCard(InfoSectionData section) {
    final descStyle = GoogleFonts.inter(
      fontSize: 12.5,
      color: const Color(0xFFD8D2EE),
      height: 1.45,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF493B73).withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                padding: const EdgeInsets.all(4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF6E10F7).withValues(alpha: 0.5),
                  ),
                ),
                child: Acid3dIcon(section.assetPath, size: 23),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  section.title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFCEFF32),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: _buildTextWithFsLogo(section.description, descStyle)),
          ),
          if (section.bulletPoints != null && section.bulletPoints!.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...section.bulletPoints!.map(
              (bp) => Padding(
                padding: const EdgeInsets.only(bottom: 5, left: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: Color(0xFFCEFF32), fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: _buildTextWithFsLogo(
                            bp,
                            GoogleFonts.inter(
                              fontSize: 12,
                              color: const Color(0xFFD8D2EE),
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  _ModalConfig _getConfig(ContextInfoType type) {
    switch (type) {
      case ContextInfoType.creazioneEvento:
        return const _ModalConfig(
          title: 'Creazione Evento',
          categoryTag: 'Guida Schermata',
          badgeAsset: AcidNightAssets.eventoFesta,
          gradientColors: [Color(0xFFCEFF32), Color(0xFF6E10F7)],
          subtitle:
              'Questa schermata ti permette di allestire un nuovo evento FantaEventi. Qui sotto trovi tutti i parametri e come influiscono sulla serata:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.fotocameraAlbum,
              title: 'Tema & Copertina dell\'Evento',
              description:
                  'Definisce l\'identità visiva della festa. Puoi impostare la copertina in due modalità:',
              bulletPoints: [
                'Temi Preimpostati: Seleziona rapidamente tra Concerto, Cena, Party, Club / DJ o Viaggio.',
                'Foto Personalizzata: Puoi scattare una foto al momento con la fotocamera del tuo smartphone oppure scegliere un\'immagine direttamente dalla tua galleria!',
              ],
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.storicoAttivita,
              title: 'Titolo, Descrizione & Luogo su Mappa',
              description:
                  'Il Titolo identifica l\'evento nel feed di tutti i partecipanti. La Descrizione e la Destinazione su Mappa permettono a tutti gli invitati di aprire il punto di ritrovo con Google Maps o Waze.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.eventoFesta,
              title: 'Data, Ora di Inizio e Fine',
              description:
                  'I timestamp temporali regolano la vita dell\'evento attraverso 3 stati automatici:',
              bulletPoints: [
                'In Programma: L\'evento è in attesa dell\'orario stabilito; le iscrizioni sono aperte e puoi invitare altri amici.',
                'In Corso: Scoccata l\'ora di inizio, partono le Votazioni Live e l\'assegnazione delle regole.',
                'Concluso: Al termine dell\'evento i punteggi si congelano, si sblocca l\'Album AI e viene proclamato il Podio Ufficiale.',
              ],
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.avvocato,
              title: 'Penalità Falsa Testimonianza F.E.A.R.',
              description:
                  'È la sanzione disciplinare anti-imbroglio dell\'evento. Se un partecipante apre una contestazione F.E.A.R. inventata o infondata e il Giudice designato la respinge, il richiedente subirà questa sottrazione di punti.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.amici,
              title: 'Selezione & Invito Partecipanti',
              description:
                  'Tu che crei l\'evento sei registrato automaticamente come Organizzatore. Gli amici selezionati dalla lista riceveranno una notifica di invito e risulteranno "In Sospeso" finché non premeranno Accetta.',
            ),
          ],
        );

      case ContextInfoType.dettaglioEvento:
        return const _ModalConfig(
          title: 'Dettagli Evento',
          categoryTag: 'Guida Schermata',
          badgeAsset: AcidNightAssets.trofeoVittoria,
          gradientColors: [Color(0xFFCEFF32), Color(0xFF55C7FF)],
          subtitle:
              'Il centro di controllo della serata. Qui monitori punteggi, classifica, stato dei partecipanti e le regole attive:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.trofeoVittoria,
              title: 'Classifica Live & Punteggi in Tempo Reale',
              description:
                  'Elenca tutti i partecipanti ordinati dal primo all\'ultimo. Mentre l\'evento è In Corso la classifica si sincronizza automaticamente; ogni volta che una regola o un F.E.A.R. viene convalidato, i punteggi si ricalcolano all\'istante.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.amici,
              title: 'Scheda Giocatore, Inviti, Moderazione & Esci dall\'Evento',
              description:
                  'Toccando un giocatore in classifica apri il suo riepilogo punti e puoi aggiungerlo agli amici o segnalarlo al Centro Moderazione:',
              bulletPoints: [
                'Storno Disciplinare (Solo Organizzatore): Se un bonus/malus normale è stato assegnato per errore, l\'organizzatore può stornarlo dalla scheda del giocatore.',
                'Esci dall\'Evento & Regola Anti-Furbetto: Chi non può più partecipare può premere "Esci dall\'Evento". Se ad evento In Corso escono tutti e resta solo l\'organizzatore, l\'evento si interrompe senza assegnare trofei o FantaSpicci.',
              ],
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.votoUrna,
              title: 'Quorum Votazioni Live Dinamico',
              description:
                  'Mostra la soglia di voti favorevoli necessaria per convalidare qualsiasi proposta: maggioranza assoluta (Partecipanti / 2) + 1, ricalcolata in tempo reale!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.fotocameraAlbum,
              title: 'Rullino Segreto, Album con Roast AI & Condivisione Card',
              description:
                  'Negli eventi di almeno 20 minuti, tutti i partecipanti confermati possono scattare foto illimitate che restano sigillate fino alla fine. Ad evento Concluso si sblocca il carosello con le battute pungenti dell\'AI e l\'esportazione delle Card complete!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.campione,
              title: 'Podio Finale, 6 Titoli Speciali & Card Social',
              description:
                  'A fine evento vengono incoronati il Podio e i 6 Titoli Speciali (Campione, Re dei Malus, Avvocato, Fantasma, Lo Sbirro, Il Giustiziere) con Card grafica pronta per Instagram e WhatsApp!',
            ),
          ],
        );

      case ContextInfoType.propostaBonusMalus:
        return const _ModalConfig(
          title: 'Proposta Regola',
          categoryTag: 'Guida Schermata',
          badgeAsset: AcidNightAssets.bonusPlus,
          gradientColors: [Color(0xFFFF4FB3), Color(0xFF6E10F7)],
          subtitle:
              'In questa schermata puoi ideare una nuova regola goliardica per la serata e sottoporla al giudizio del gruppo:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.bonusPlus,
              title: 'Bonus (+) vs Malus (-)',
              description:
                  'I Bonus premiano azioni epiche, brindisi o sfide con punti positivi. I Malus penalizzano figuracce, ritardi o gaffe con punti negativi.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.amici,
              title: 'Validità della Regola per Tutti',
              description:
                  'Tutti i Bonus e i Malus approvati dal Quorum entrano nel regolamento dell\'evento e sono validi per tutti i partecipanti confermati.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.votoUrna,
              title: 'Voto PRO Automatico & Quorum Live',
              description:
                  'Poiché proponi tu la regola, il tuo voto favorevole (PRO) viene registrato automaticamente e gli altri partecipanti ricevono subito la notifica per votare nelle Votazioni Live.',
            ),
          ],
        );

      case ContextInfoType.profilo:
        return const _ModalConfig(
          title: 'Profilo Giocatore',
          categoryTag: 'Guida Schermata',
          badgeAsset: AcidNightAssets.medagliaBadge,
          gradientColors: [Color(0xFF35E08A), Color(0xFF55C7FF)],
          subtitle:
              'La tua identità su FantaEventi. Da qui gestisci foto, personaggi, amicizie, trofei, FantaSpicci e cronologia di gioco:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.fotocameraAlbum,
              title: 'Foto Profilo & 10 Personaggi Ufficiali',
              description:
                  'Toccando l\'icona della fotocamera sul tuo avatar puoi scattare un selfie, caricare una foto dalla galleria oppure scegliere uno dei 10 Personaggi 3D ufficiali FantaEventi!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.amici,
              title: 'Codice Amico Personale Univoco',
              description:
                  'Copia il tuo codice personale con un tocco o incolla quello dei tuoi amici per aggiungerli alla tua cerchia e sfidarli nei prossimi eventi.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.medagliaBadge,
              title: 'Livello XP, Sala Trofei & Bacheca dei 6 Titoli',
              description:
                  'Accumuli XP giocando gli eventi per salire di livello e sbloccare gli oggetti più epici nel Negozio, collezionando trofei permanenti nella Sala Trofei e nella Bacheca Titoli.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.logoMonete,
              title: 'Shop FantaSpicci, Conversione Punti Fanta, Negozio & Armadietto',
              description:
                  'Dal pulsante lime con il Carrello nella Home apri Shop FantaSpicci (+20 FS gratis ogni mezzanotte, spot video e pacchetti), Negozio e Armadietto. Nel Profilo puoi toccare "Punti Fanta" per convertirli in FantaSpicci (20 Punti Fanta = 1 FantaSpiccio), oltre ai premi podio (+25/+15/+10 FantaSpicci) e ai +250 FantaSpicci mensili del VIP No-Ads!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.storicoAttivita,
              title: 'Storico Voti & Attività',
              description:
                  'Tiene traccia di tutte le tue azioni, votazioni, vittorie e movimenti di FantaSpicci, filtrabili per Ultime 24 ore, Ultimi 3 giorni o Ultimi 7 giorni.',
            ),
          ],
        );

      case ContextInfoType.varSubmission:
        return const _ModalConfig(
          title: 'Richiesta F.E.A.R.',
          categoryTag: 'Fanta Eventi Assistant Referee',
          badgeAsset: AcidNightAssets.fearTribunale,
          gradientColors: [Color(0xFFFFB547), Color(0xFFFF5C6C)],
          subtitle:
              'Il F.E.A.R. (Fanta Eventi Assistant Referee) è il tribunale goliardico di FantaEventi per convalidare accadimenti contestati durante la festa:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.giustiziere,
              title: 'Il Ruolo del Giudice Designato',
              description:
                  'Il Giudice imparziale esamina la richiesta F.E.A.R., visiona la prova fotografica, riceve i voti dei testimoni ed emette il verdetto definitivo (CONVALIDA o RESPINGI).',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.amici,
              title: 'Testimoni Oculari in Diretta Live',
              description:
                  'Puoi convocare uno o più partecipanti presenti al fatto: i loro voti si aggiornano automaticamente in tempo reale sulla schermata del Giudice!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.fotocameraAlbum,
              title: 'Prova Fotografica Schiacciante',
              description:
                  'Scatta o allega la foto dell\'azione per fornire una prova visiva inconfutabile al Giudice.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.malusMinus,
              title: 'Attenzione alla Falsa Testimonianza',
              description:
                  'Se il Giudice respinge una denuncia inventata o infondata, al denunciante viene applicata automaticamente la penalità punti per Falsa Testimonianza!',
            ),
          ],
        );

      case ContextInfoType.votazioniLive:
        return const _ModalConfig(
          title: 'Votazioni Live',
          categoryTag: 'Guida Schermata',
          badgeAsset: AcidNightAssets.votoUrna,
          gradientColors: [Color(0xFF8C5CFF), Color(0xFF55C7FF)],
          subtitle:
              'La democrazia diretta della festa. Qui ogni partecipante ha diritto di voto sulle regole proposte:',
          sections: [
            InfoSectionData(
              assetPath: AcidNightAssets.votoUrna,
              title: 'Espressione del Voto (PRO o CONTRO)',
              description:
                  'Ogni partecipante confermato all\'evento può votare a favore ("PRO") o contro ("CONTRO") ciascuna regola proposta.',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.bonusPlus,
              title: 'Barra di Avanzamento Quorum',
              description:
                  'Quando i voti PRO raggiungono la maggioranza assoluta richiesta, la proposta si approva all\'istante ed entra nel regolamento attivo!',
            ),
            InfoSectionData(
              assetPath: AcidNightAssets.malusMinus,
              title: 'Bocciatura della Regola',
              description:
                  'Se i voti CONTRO rendono matematicamente impossibile il raggiungimento del quorum, la proposta viene respinta.',
            ),
          ],
        );
    }
  }
}

class _ModalConfig {
  final String title;
  final String categoryTag;
  final String badgeAsset;
  final String subtitle;
  final List<Color> gradientColors;
  final List<InfoSectionData> sections;

  const _ModalConfig({
    required this.title,
    required this.categoryTag,
    required this.badgeAsset,
    required this.subtitle,
    required this.gradientColors,
    required this.sections,
  });
}
