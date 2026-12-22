import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/admob_service.dart';
import '../widgets/acid_night_icons.dart';
import '../widgets/fanta_store_widgets.dart';

/// Schermata ufficiale nativa "GDPR, Privacy Policy & Termini di Servizio" in stile Acid Night 3D,
/// accessibile dall'Area Riservata del Profilo Giocatore (funzionante anche offline e sincronizzata
/// con la pagina pubblica https://fantaeventi-backend-2-0.onrender.com/privacy).
class GdprPrivacyView extends StatefulWidget {
  const GdprPrivacyView({super.key});

  @override
  State<GdprPrivacyView> createState() => _GdprPrivacyViewState();
}

class _GdprPrivacyViewState extends State<GdprPrivacyView> {
  int _selectedSection = 0; // 0 = Privacy GDPR, 1 = Termini & Shop, 2 = Diritti & Contatti

  static const String _kWebPrivacyUrl = 'https://fantaeventi-backend-2-0.onrender.com/privacy';
  static const String _kSupportEmail = 'fantaeventi.assistenza@gmail.com';

  Future<void> _apriVersioneWeb() async {
    final uri = Uri.parse(_kWebPrivacyUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _scriviEmailAssistenza() async {
    final uri = Uri.parse('mailto:$_kSupportEmail?subject=Richiesta%20Privacy%20GDPR%20FantaEventi');
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100B20),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B1433),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          tooltip: 'Torna indietro',
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.65)),
              ),
              child: const Acid3dIcon(AcidNightAssets.feMonogramma, size: 22),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'GDPR, Privacy & Termini',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _apriVersioneWeb,
            tooltip: 'Apri versione Web ufficiale',
            icon: const Icon(Icons.open_in_new_rounded, color: Color(0xFFCEFF32), size: 20),
          ),
        ],
      ),
      body: Column(
        children: [
          // HERO BANNER ACID NIGHT + TAB SWITCHER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1B1433), Color(0xFF130D26)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              border: Border(
                bottom: BorderSide(color: Color(0xFF493B73), width: 1.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF35E08A).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.6)),
                      ),
                      child: Text(
                        'CONFORME REG. UE 2016/679 (GDPR)',
                        style: GoogleFonts.poppins(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: const Color(0xFF6AF0AA),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Agg. Dicembre 2026',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFAAA1C7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildTabPill(
                        index: 0,
                        icon: Icons.verified_user_rounded,
                        label: 'Privacy GDPR',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTabPill(
                        index: 1,
                        icon: Icons.gavel_rounded,
                        label: 'Termini & Shop',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildTabPill(
                        index: 2,
                        icon: Icons.support_agent_rounded,
                        label: 'Diritti & Info',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // CONTENUTO DELLA SEZIONE SELEZIONATA
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).padding.bottom + 28,
              ),
              children: [
                if (_selectedSection == 0) ..._buildGdprSection(),
                if (_selectedSection == 1) ..._buildTermsSection(),
                if (_selectedSection == 2) ..._buildRightsAndContactsSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabPill({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected = _selectedSection == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedSection = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF6E10F7), Color(0xFF3A087F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : const Color(0xFF100B20),
          borderRadius: BorderRadius.circular(12),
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
            Icon(
              icon,
              size: 14,
              color: selected ? const Color(0xFFCEFF32) : const Color(0xFFAAA1C7),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 11,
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

  List<Widget> _buildGdprSection() {
    return [
      _buildCalloutBox(
        accent: const Color(0xFFCEFF32),
        title: 'Informativa Trasparenza Dati (Reg. UE 2016/679)',
        body:
            'FantaEventi 2.0 raccoglie e protegge esclusivamente i dati necessari alle sfide tra amici, nel pieno rispetto del GDPR europeo e delle linee guida di Apple App Store e Google Play.',
      ),
      const SizedBox(height: 14),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.vipCorona, size: 24),
        accentColor: const Color(0xFFCEFF32),
        badge: 'ARTICOLO 1',
        title: 'Titolare del Trattamento',
        children: [
          _buildBullet('Titolare:', 'Claudio Simonelli (Ideatore & Sviluppatore di FantaEventi)'),
          _buildBullet('Giurisdizione:', 'Italia / Unione Europea'),
          _buildBullet('Contatto Privacy & DPO:', _kSupportEmail),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.votoUrna, size: 24),
        accentColor: const Color(0xFF8C5CFF),
        badge: 'ARTICOLO 2',
        title: 'Categorie di Dati Raccolti e Finalità',
        children: [
          _buildDataRow(
            title: 'Account, Email & Password Cifrata',
            detail:
                'Nome, cognome, nickname ed email per identificarti tra amici e inviare codici OTP di sicurezza (tramite Brevo). Le password sono protette con hashing crittografico irreversibile e sessione singola protetta JWT ("1 Profilo = 1 Dispositivo").',
            tag: 'Obbligatorio',
            tagColor: const Color(0xFFCEFF32),
          ),
          _buildDataRow(
            title: 'Avatar, Punteggi, Votazioni & F.E.A.R.',
            detail:
                'Foto profilo o mascotte 3D, oggetti estetici equipaggiati, punti Fanta, votazioni democratiche sulle regole e prove fotografiche inviate volontariamente al Tribunale F.E.A.R. (Fanta Eventi Assistant Referee — le prove F.E.A.R. vengono rimosse automaticamente a fine evento).',
            tag: 'Di Gioco',
            tagColor: const Color(0xFF55C7FF),
          ),
          _buildDataRow(
            title: 'Album Segreto dell\'Evento & Commenti IA',
            detail:
                'Durante gli eventi idonei, i soli partecipanti confermati possono scattare o caricare foto ricordo volontarie nel Rullino Segreto, visibili agli iscritti a fine serata con didascalie ironiche generate da Google Gemini Vision AI. Nessuna profilazione biometrica: tutte le foto dell\'album vengono eliminate automaticamente dal database dopo 5 giorni dalla conclusione dell\'evento.',
            tag: 'Facoltativo',
            tagColor: const Color(0xFFFF4FB3),
          ),
          _buildDataRow(
            title: 'Notifiche Push (FCM & Apple APNs) e Mappa GPS',
            detail:
                'Token anonimo del dispositivo per recapitare inviti, chiamate F.E.A.R., votazioni ed esiti evento. La posizione mappa serve unicamente a fissare manualmente il punto di ritrovo dell\'evento: zero tracciamento GPS in background.',
            tag: 'Su Consenso',
            tagColor: const Color(0xFF35E08A),
          ),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.ciakVideo, size: 24),
        accentColor: const Color(0xFFFFB547),
        badge: 'ARTICOLO 3',
        title: 'Pubblicità Google AdMob & Consenso GDPR (CMP)',
        children: [
          _buildParagraph(
            'Per sostenere i server cloud mantenendo l\'app gratuita, FantaEventi utilizza Google AdMob (banner, annunci interstiziali e spot video volontari con ricompensa in FantaSpicci). Gli abbonati VIP Club No-Ads non visualizzano banner né annunci automatici.',
          ),
          _buildParagraph(
            'Agli utenti nello Spazio Economico Europeo (SEE) viene presentato il modulo certificato Google UMP per accettare, personalizzare o rifiutare la profilazione pubblicitaria in qualsiasi momento.',
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => AdMobService.instance.showPrivacyOptionsForm(context),
              icon: const Icon(Icons.tune_rounded, size: 17, color: Color(0xFFCEFF32)),
              label: Text(
                'GESTISCI PREFERENZE ANNUNCI GDPR',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFCEFF32),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFF100B20),
                side: BorderSide(color: const Color(0xFFCEFF32).withValues(alpha: 0.65), width: 1.2),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.medagliaBadge, size: 24),
        accentColor: const Color(0xFF35E08A),
        badge: 'ARTICOLI 4 & 5',
        title: 'Sicurezza Cloud & Zero Vendita Dati a Terzi',
        children: [
          _buildBullet('Crittografia HTTPS/TLS:', 'Tutte le comunicazioni tra app e backend viaggiano esclusivamente su canale cifrato TLS.'),
          _buildBullet('Infrastruttura Cloud:', 'Database MongoDB Atlas cifrato a riposo, API Server Render protetto e Google Firebase Cloud Messaging.'),
          _buildBullet('Zero Cessione Dati:', 'I tuoi dati personali non vengono mai venduti, affittati o ceduti a broker pubblicitari o soggetti terzi.'),
        ],
      ),
    ];
  }

  List<Widget> _buildTermsSection() {
    return [
      _buildCalloutBox(
        accent: const Color(0xFF8C5CFF),
        title: 'Termini e Condizioni di Utilizzo',
        body:
            'L\'uso di FantaEventi implica l\'accettazione delle regole di correttezza della community e delle condizioni sugli elementi virtuali qui riportate.',
      ),
      const SizedBox(height: 14),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.trofeoVittoria, size: 24),
        accentColor: const Color(0xFF35E08A),
        badge: 'TERMINI • ART. 1',
        title: 'Finalità Ludica & Nessun Gioco d\'Azzardo',
        children: [
          _buildParagraph(
            'FantaEventi è un gioco sociale goliardico pensato per animare serate ed eventi tra amici. Punti Fanta, classifiche, livelli XP, trofei e FantaSpicci hanno valore puramente simbolico e virtuale: non esistono scommesse né vincite o conversioni in denaro reale.',
          ),
        ],
      ),

      _buildArticleCard(
        leading: const FantaCoinIcon(size: 24),
        accentColor: const Color(0xFFCEFF32),
        badge: 'TERMINI • ART. 2',
        title: 'FantaSpicci, FantaStore & Abbonamento VIP No-Ads',
        children: [
          _buildBullet(
            'Valuta Virtuale FantaSpicci:',
            'Ottenibile gratuitamente ogni giorno (regalo di mezzanotte, podi evento, conversione Punti Fanta, spot video volontari) o tramite pacchetti opzionali In-App (da 0,99 € a 49,99 €). Serve unicamente a sbloccare Accessori, Cornici e Targhette estetiche nel FantaStore; gli sblocchi nel Negozio sono definitivi e non convertibili in denaro.',
          ),
          _buildBullet(
            'VIP Club No-Ads (2,49 €/mese):',
            'Abbonamento mensile facoltativo che rimuove banner e annunci automatici, sblocca Cornice e Targhetta VIP nell\'Armadietto e accredita il bonus mensile di FantaSpicci.',
          ),
          _buildBullet(
            'Pagamenti Sicuri & Disdetta Store:',
            'Ogni transazione è gestita esclusivamente da Apple App Store o Google Play Store (FantaEventi non raccoglie mai numeri di carte o dati bancari). L\'abbonamento VIP si rinnova automaticamente ogni mese salvo disdetta almeno 24 ore prima della scadenza dalle impostazioni abbonamenti del tuo Apple ID o account Google Play.',
          ),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.giustiziere, size: 24),
        accentColor: const Color(0xFFFF5C6C),
        badge: 'TERMINI • ART. 3',
        title: 'Regole UGC, Blocco Utenti & Moderazione (Apple 1.2)',
        children: [
          _buildParagraph(
            'È severamente vietato pubblicare nickname, testi, regole o foto (profilo, copertina, F.E.A.R. o Album Segreto) offensivi, illegali, osceni, discriminatori o lesivi della dignità altrui.',
          ),
          _buildBullet(
            'Tutela Diretta:',
            'Puoi bloccare istantaneamente qualsiasi utente dalla sezione Amici o inviare una segnalazione dalla scheda Evento/Amici.',
          ),
          _buildBullet(
            'Moderazione Entro 24h:',
            'L\'Amministrazione esamina ogni segnalazione nel Centro Moderazione con facoltà di rimuovere contenuti, inviare ammonizioni ufficiali o sospendere definitivamente gli account che violano le regole.',
          ),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.fotocameraAlbum, size: 24),
        accentColor: const Color(0xFF55C7FF),
        badge: 'TERMINI • ART. 4',
        title: 'Limitazione di Responsabilità & Foro Competente',
        children: [
          _buildParagraph(
            'Il Titolare non risponde di interruzioni temporanee dovute alla rete internet o ai provider cloud, né di dispute amichevoli tra giocatori relative a votazioni, sentenze del modulo F.E.A.R. o battute goliardiche generate dall\'IA nell\'Album dell\'evento. I presenti Termini sono regolati dalla Legge Italiana e dalle normative UE a tutela dei consumatori.',
          ),
        ],
      ),
    ];
  }

  List<Widget> _buildRightsAndContactsSection() {
    return [
      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.amici, size: 24),
        accentColor: const Color(0xFF35E08A),
        badge: 'DIRITTI GDPR • ARTT. 15-22',
        title: 'I Tuoi Diritti & Eliminazione Istantanea Account',
        children: [
          _buildParagraph(
            'Ai sensi degli articoli 15-22 del GDPR hai sempre diritto di accesso, rettifica, portabilità, limitazione e cancellazione totale ("Diritto all\'Oblio") dei tuoi dati personali.',
          ),
          Container(
            margin: const EdgeInsets.only(top: 6, bottom: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFF5C6C).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF5C6C).withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cancellazione Autonoma in Tempo Reale dall\'App:',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFFF8A96),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Profilo ➔ Area Riservata ➔ Zona Pericolo ➔ Elimina Definitivamente Account.\nLa conferma rimuove subito e in modo irreversibile credenziali, profilo, punteggi, inventario e storico dal database.',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: const Color(0xFFE9E5F8),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),

      _buildArticleCard(
        leading: const Acid3dIcon(AcidNightAssets.eventoFesta, size: 24),
        accentColor: const Color(0xFFFFB547),
        badge: 'TUTELA MINORI',
        title: 'Requisito di Età (13+ Anni)',
        children: [
          _buildParagraph(
            'FantaEventi è destinata ad utenti di età pari o superiore a 13 anni (o all\'età minima prevista per il consenso digitale nel Paese di residenza). Eventuali profili riconducibili a minori di 13 anni privi di autorizzazione genitoriale vengono immediatamente rimossi.',
          ),
        ],
      ),

      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF231845), Color(0xFF150E2B)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.65), width: 1.3),
        ),
        child: Column(
          children: [
            const Acid3dIcon(AcidNightAssets.feMonogramma, size: 34),
            const SizedBox(height: 10),
            Text(
              'Contatto Ufficiale Privacy & Assistenza',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Riscontro garantito entro 24 ore lavorative.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(fontSize: 11.5, color: const Color(0xFFAAA1C7)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _scriviEmailAssistenza,
                icon: const Icon(Icons.mail_rounded, size: 17, color: Color(0xFF100B20)),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _kSupportEmail,
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12.5),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFCEFF32),
                  foregroundColor: const Color(0xFF100B20),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _apriVersioneWeb,
                icon: const Icon(Icons.language_rounded, size: 17, color: Color(0xFFD8D2EE)),
                label: Text(
                  'APRI DOCUMENTO WEB UFFICIALE',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    color: const Color(0xFFD8D2EE),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFF5D4E89)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        '© 2026 FantaEventi — Ideato e sviluppato da Claudio Simonelli.\nTutti i diritti riservati.',
        textAlign: TextAlign.center,
        style: GoogleFonts.inter(
          fontSize: 11,
          color: const Color(0xFF8177A8),
          height: 1.4,
        ),
      ),
    ];
  }

  Widget _buildCalloutBox({
    required Color accent,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: 0.48), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: const Color(0xFFE9E5F8),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArticleCard({
    required Widget leading,
    required Color accentColor,
    required String badge,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF493B73)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF080512).withValues(alpha: 0.4),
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
              Container(
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: 0.55)),
                ),
                child: leading,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      badge,
                      style: GoogleFonts.poppins(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: accentColor,
                      ),
                    ),
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Color(0xFF493B73), height: 1),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 12.3,
          color: const Color(0xFFD8D2EE),
          height: 1.45,
        ),
      ),
    );
  }

  Widget _buildBullet(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 5),
            child: Icon(Icons.circle, size: 6, color: Color(0xFFCEFF32)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.inter(
                  fontSize: 12.2,
                  color: const Color(0xFFD8D2EE),
                  height: 1.42,
                ),
                children: [
                  TextSpan(
                    text: '$label ',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataRow({
    required String title,
    required String detail,
    required String tag,
    required Color tagColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFF100B20),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF342859)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tagColor.withValues(alpha: 0.55)),
                ),
                child: Text(
                  tag,
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: tagColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            detail,
            style: GoogleFonts.inter(
              fontSize: 11.7,
              color: const Color(0xFFAAA1C7),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
