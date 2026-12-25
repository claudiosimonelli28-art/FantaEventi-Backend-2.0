import 'package:shelf/shelf.dart';

class PrivacyController {
  static Response getPrivacyPolicy(Request request) {
    return Response.ok(
      _privacyHtmlContent,
      headers: {
        'content-type': 'text/html; charset=utf-8',
        'cache-control': 'public, max-age=300',
      },
    );
  }

  static const String _privacyHtmlContent = r'''<!DOCTYPE html>
<html lang="it">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>FantaEventi 2.0 — Informativa Privacy (GDPR) & Termini di Servizio</title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Poppins:wght@600;700;800;900&display=swap" rel="stylesheet">
    <style>
        :root {
            --bg-deep: #080512;
            --bg-main: #100B20;
            --bg-card: #1B1433;
            --bg-raised: #2A2050;
            --border: #493B73;
            --lime: #CEFF32;
            --lime-soft: #E5FF8A;
            --purple: #6E10F7;
            --purple-light: #B99AFF;
            --pink: #FF4FB3;
            --emerald: #35E08A;
            --cyan: #55C7FF;
            --amber: #FFB547;
            --red: #FF5C6C;
            --text-title: #FFFFFF;
            --text-body: #D8D2EE;
            --text-muted: #AAA1C7;
        }

        * {
            box-sizing: border-box;
            margin: 0;
            padding: 0;
        }

        html {
            scroll-behavior: smooth;
        }

        body {
            font-family: 'Inter', -apple-system, BlinkMacSystemFont, sans-serif;
            background:
                radial-gradient(circle at 12% 8%, rgba(110, 16, 247, 0.22) 0%, transparent 38%),
                radial-gradient(circle at 88% 12%, rgba(206, 255, 50, 0.10) 0%, transparent 34%),
                var(--bg-main);
            color: var(--text-body);
            line-height: 1.7;
            padding: 0;
        }

        header {
            background: linear-gradient(180deg, rgba(27, 20, 51, 0.96) 0%, rgba(16, 11, 32, 0.93) 100%);
            border-bottom: 1.5px solid var(--border);
            padding: 36px 20px 28px;
            text-align: center;
            position: sticky;
            top: 0;
            z-index: 100;
            backdrop-filter: blur(14px);
            box-shadow: 0 10px 30px rgba(8, 5, 18, 0.55);
        }

        .brand-container {
            display: inline-flex;
            align-items: center;
            gap: 14px;
            margin-bottom: 8px;
        }

        .fe-monogram {
            width: 50px;
            height: 50px;
            background: linear-gradient(135deg, #6E10F7 0%, #3A087F 100%);
            border: 2px solid var(--lime);
            border-radius: 15px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-family: 'Poppins', sans-serif;
            font-weight: 900;
            font-size: 21px;
            letter-spacing: -1px;
            color: var(--lime);
            text-shadow: 0 2px 0 #240642;
            box-shadow: 0 6px 20px rgba(110, 16, 247, 0.45), 0 0 14px rgba(206, 255, 50, 0.22);
        }

        h1 {
            font-family: 'Poppins', sans-serif;
            font-size: 32px;
            font-weight: 900;
            letter-spacing: -0.5px;
            color: var(--text-title);
        }

        h1 span {
            color: var(--lime);
        }

        .subtitle {
            font-size: 14px;
            color: var(--text-muted);
            margin-top: 4px;
        }

        .nav-tabs {
            display: flex;
            justify-content: center;
            gap: 10px;
            margin-top: 22px;
            flex-wrap: wrap;
        }

        .tab-btn {
            background: var(--bg-main);
            border: 1.2px solid var(--border);
            color: var(--text-body);
            padding: 10px 20px;
            border-radius: 999px;
            font-family: 'Poppins', sans-serif;
            font-size: 13px;
            font-weight: 700;
            cursor: pointer;
            transition: all 0.2s ease;
            text-decoration: none;
            display: inline-flex;
            align-items: center;
            gap: 8px;
        }

        .tab-btn:hover {
            color: var(--text-title);
            border-color: var(--lime);
            background: var(--bg-raised);
        }

        .tab-btn.active {
            background: linear-gradient(135deg, var(--purple) 0%, #470AA8 100%);
            color: var(--text-title);
            border-color: var(--lime);
            box-shadow: 0 4px 16px rgba(110, 16, 247, 0.45);
        }

        .container {
            max-width: 920px;
            margin: 38px auto;
            padding: 0 20px 80px;
        }

        .doc-section {
            background: linear-gradient(165deg, #21183F 0%, #17112B 100%);
            border: 1.2px solid var(--border);
            border-radius: 22px;
            padding: 36px 32px;
            margin-bottom: 34px;
            box-shadow: 0 14px 36px rgba(8, 5, 18, 0.5);
        }

        .section-header {
            display: flex;
            align-items: center;
            gap: 16px;
            margin-bottom: 24px;
            padding-bottom: 18px;
            border-bottom: 1px solid var(--border);
        }

        .section-icon {
            width: 50px;
            height: 50px;
            flex-shrink: 0;
            background: var(--bg-main);
            border: 1.5px solid rgba(206, 255, 50, 0.55);
            border-radius: 14px;
            display: flex;
            align-items: center;
            justify-content: center;
            font-family: 'Poppins', sans-serif;
            font-weight: 900;
            font-size: 16px;
            color: var(--lime);
            box-shadow: 0 4px 12px rgba(8, 5, 18, 0.45);
        }

        h2 {
            font-family: 'Poppins', sans-serif;
            font-size: 22px;
            color: var(--text-title);
            font-weight: 800;
        }

        h3 {
            font-family: 'Poppins', sans-serif;
            font-size: 16px;
            color: var(--lime);
            margin: 24px 0 10px;
            font-weight: 700;
        }

        p {
            margin-bottom: 14px;
            color: var(--text-body);
        }

        ul, ol {
            margin: 10px 0 18px 24px;
            color: var(--text-body);
        }

        li {
            margin-bottom: 9px;
        }

        strong {
            color: var(--text-title);
        }

        a {
            color: var(--lime);
            text-decoration: none;
            font-weight: 700;
        }

        a:hover {
            text-decoration: underline;
        }

        code {
            background: var(--bg-main);
            color: var(--lime-soft);
            padding: 2px 7px;
            border-radius: 6px;
            border: 1px solid var(--border);
            font-size: 0.92em;
        }

        .badge {
            display: inline-block;
            padding: 4px 10px;
            border-radius: 7px;
            font-family: 'Poppins', sans-serif;
            font-size: 11px;
            font-weight: 800;
            text-transform: uppercase;
            letter-spacing: 0.6px;
            margin-bottom: 6px;
        }

        .badge-lime {
            background: rgba(206, 255, 50, 0.14);
            color: var(--lime);
            border: 1px solid rgba(206, 255, 50, 0.5);
        }

        .badge-purple {
            background: rgba(110, 16, 247, 0.25);
            color: var(--purple-light);
            border: 1px solid rgba(185, 154, 255, 0.5);
        }

        .badge-emerald {
            background: rgba(53, 224, 138, 0.15);
            color: var(--emerald);
            border: 1px solid rgba(53, 224, 138, 0.5);
        }

        .callout {
            background: rgba(110, 16, 247, 0.14);
            border: 1px solid rgba(185, 154, 255, 0.35);
            border-left: 4px solid var(--lime);
            border-radius: 12px;
            padding: 16px 20px;
            margin: 20px 0;
        }

        .callout-emerald {
            background: rgba(53, 224, 138, 0.10);
            border-color: rgba(53, 224, 138, 0.35);
            border-left-color: var(--emerald);
        }

        .table-wrap {
            overflow-x: auto;
            margin: 16px 0 24px;
            border-radius: 14px;
            border: 1px solid var(--border);
        }

        .data-table {
            width: 100%;
            border-collapse: collapse;
            font-size: 14px;
            background: var(--bg-main);
        }

        .data-table th, .data-table td {
            padding: 13px 16px;
            text-align: left;
            border-bottom: 1px solid rgba(73, 59, 115, 0.65);
            vertical-align: top;
        }

        .data-table th {
            background: var(--bg-raised);
            color: var(--lime);
            font-family: 'Poppins', sans-serif;
            font-size: 12.5px;
            text-transform: uppercase;
            letter-spacing: 0.4px;
            font-weight: 800;
        }

        .data-table tr:last-child td {
            border-bottom: none;
        }

        .data-table tr:hover td {
            background: rgba(42, 32, 80, 0.35);
        }

        footer {
            border-top: 1px solid var(--border);
            padding: 40px 20px;
            text-align: center;
            background: var(--bg-deep);
            color: var(--text-muted);
            font-size: 13.5px;
        }

        @media (max-width: 640px) {
            header {
                padding: 24px 14px 20px;
            }
            h1 {
                font-size: 24px;
            }
            .doc-section {
                padding: 24px 18px;
            }
            .data-table th, .data-table td {
                padding: 10px;
                font-size: 13px;
            }
        }
    </style>
</head>
<body>

    <header>
        <div class="brand-container">
            <div class="fe-monogram">FE</div>
            <h1>Fanta<span>Eventi</span></h1>
        </div>
        <p class="subtitle">Documento Ufficiale di Trasparenza Legale, GDPR &amp; Tutela della Community</p>
        <div class="nav-tabs">
            <a href="#privacy" class="tab-btn active">Informativa Privacy (GDPR)</a>
            <a href="#termini" class="tab-btn">Termini, FantaStore &amp; VIP</a>
            <a href="#contatti" class="tab-btn">Diritti &amp; Contatti</a>
        </div>
    </header>

    <div class="container">

        <!-- ================= PARTE I: PRIVACY POLICY ================= -->
        <article id="privacy" class="doc-section">
            <div class="section-header">
                <div class="section-icon">GDPR</div>
                <div>
                    <span class="badge badge-lime">Conformità Reg. UE 2016/679 (GDPR)</span>
                    <h2>PARTE I — Informativa sulla Privacy (Privacy Policy)</h2>
                </div>
            </div>

            <p><strong>Ultimo aggiornamento:</strong> Dicembre 2026<br>
            <strong>Applicazione:</strong> FantaEventi 2.0 (disponibile per Android &amp; iOS)</p>

            <div class="callout">
                <p style="margin-bottom: 0;">La presente Informativa sulla Privacy descrive in modo chiaro, trasparente e dettagliato le modalità di raccolta, utilizzo, conservazione e protezione dei dati personali degli utenti dell'applicazione mobile <strong>FantaEventi</strong>, nel pieno rispetto del Regolamento Generale sulla Protezione dei Dati dell'Unione Europea (<strong>GDPR — Regolamento UE 2016/679</strong>) e delle linee guida ufficiali di <strong>Google Play Console</strong> ed <strong>Apple App Store</strong>.</p>
            </div>

            <h3>Articolo 1 — Titolare del Trattamento dei Dati</h3>
            <p>Il Titolare del Trattamento dei dati personali è:</p>
            <ul>
                <li><strong>Titolare:</strong> Claudio Simonelli (Ideatore e Sviluppatore Indipendente di FantaEventi)</li>
                <li><strong>Sede e Giurisdizione:</strong> Italia / Unione Europea</li>
                <li><strong>Email Ufficiale Assistenza e Privacy:</strong> <a href="mailto:fantaeventi.assistenza@gmail.com">fantaeventi.assistenza@gmail.com</a></li>
            </ul>

            <h3>Articolo 2 — Categorie di Dati Personali Raccolti e Finalità</h3>
            <p>FantaEventi raccoglie e tratta esclusivamente i dati strettamente necessari all'erogazione delle dinamiche di gioco tra amici e delle funzionalità dell'applicazione:</p>

            <div class="table-wrap">
                <table class="data-table">
                    <thead>
                        <tr>
                            <th>Tipologia Dato</th>
                            <th>Finalità d'Uso</th>
                            <th>Natura del Conferimento</th>
                        </tr>
                    </thead>
                    <tbody>
                        <tr>
                            <td><strong>Nome, Cognome &amp; Nickname</strong></td>
                            <td>Identificazione dell'utente tra i propri amici, visualizzazione nelle classifiche live, nelle votazioni, nelle sentenze del modulo <strong>F.E.A.R.</strong> e nello storico attività degli eventi.</td>
                            <td>Obbligatorio per la registrazione</td>
                        </tr>
                        <tr>
                            <td><strong>Indirizzo Email &amp; Codici OTP</strong></td>
                            <td>Autenticazione dell'account, invio di codici temporanei di verifica (OTP tramite provider transazionale europeo <strong>Brevo</strong>) e recupero sicuro della password.</td>
                            <td>Obbligatorio per la registrazione</td>
                        </tr>
                        <tr>
                            <td><strong>Password &amp; Sessione Singola JWT</strong></td>
                            <td>Autenticazione protetta: la password è cifrata con hashing crittografico irreversibile (mai memorizzata in chiaro). La politica di sicurezza <em>"1 Profilo = 1 Dispositivo"</em> scollega automaticamente eventuali sessioni precedenti.</td>
                            <td>Obbligatorio per la sicurezza</td>
                        </tr>
                        <tr>
                            <td><strong>Avatar, Oggetti FantaStore &amp; Dati di Gioco</strong></td>
                            <td>Foto profilo (o mascotte 3D preimpostate), oggetti estetici sbloccati nel FantaStore (Accessori, Cornici, Targhette), saldo virtuale FantaSpicci, Punti Fanta, votazioni e chiamate al Tribunale <strong>F.E.A.R.</strong> (<em>Fanta Eventi Assistant Referee</em>).</td>
                            <td>Generati dall'uso del gioco</td>
                        </tr>
                        <tr>
                            <td><strong>Fotocamera, Galleria &amp; Album Segreto con IA</strong></td>
                            <td>Scatto o selezione volontaria di foto per avatar, copertina evento, prova F.E.A.R. (eliminata a fine evento) o <strong>Album Segreto dell'Evento</strong>. Al termine dell'evento, le foto dell'Album sono visibili ai soli partecipanti confermati accompagnate da didascalie ironiche generate tramite <strong>Google Gemini Vision AI</strong> (senza alcuna profilazione biometrica) e vengono <strong>eliminate automaticamente dal server dopo 5 giorni</strong> dalla conclusione dell'evento.</td>
                            <td>Facoltativo (solo su azione esplicita)</td>
                        </tr>
                        <tr>
                            <td><strong>Token Notifiche Push (FCM &amp; APNs)</strong></td>
                            <td>Codice tecnico anonimo gestito tramite Google Firebase Cloud Messaging ed Apple Push Notification service per recapitare inviti, proposte regole, chiamate F.E.A.R. e aggiornamenti evento.</td>
                            <td>Facoltativo (previo consenso)</td>
                        </tr>
                        <tr>
                            <td><strong>Posizione Mappa Evento</strong></td>
                            <td>Selezione manuale del punto di ritrovo dell'evento sulla mappa per agevolare gli invitati. <em>Nessun tracciamento GPS continuo o in background.</em></td>
                            <td>Facoltativo</td>
                        </tr>
                    </tbody>
                </table>
            </div>

            <h3>Articolo 3 — Pubblicità (Google AdMob) e Gestione del Consenso GDPR (CMP)</h3>
            <p>Per garantire la sostenibilità dell'infrastruttura cloud mantenendo l'accesso gratuito, <strong>FantaEventi</strong> integra spazi pubblicitari erogati dal partner certificato <strong>Google AdMob (Google LLC)</strong> (banner, annunci interstiziali e spot video volontari con ricompensa in FantaSpicci, disattivati per gli abbonati VIP Club No-Ads):</p>
            <ul>
                <li>Google AdMob può trattare identificatori pubblicitari del dispositivo (Advertising ID su Android / IDFA su iOS) e dati diagnostici conformemente alla propria informativa.</li>
                <li><strong>Consenso Utente (Google UMP / GDPR):</strong> Agli utenti residenti nello Spazio Economico Europeo (SEE) viene presentato il modulo certificato di consenso. È possibile modificare o revocare le proprie scelte in qualsiasi momento dall'app tramite <code>Profilo ➔ Area Riservata ➔ Preferenze Privacy Annunci (GDPR)</code>.</li>
            </ul>

            <h3>Articolo 4 — Basi Giuridiche del Trattamento (Art. 6 GDPR)</h3>
            <ol>
                <li><strong>Esecuzione del servizio richiesto (Art. 6.1.b):</strong> gestione dell'account, calcolo classifiche, gestione eventi, sincronizzazione inventario virtuale FantaStore e verifica ricevute acquisti In-App.</li>
                <li><strong>Consenso esplicito (Art. 6.1.a):</strong> invio di notifiche push, preferenze annunci personalizzati e accesso volontario a fotocamera, galleria o posizione mappa.</li>
                <li><strong>Legittimo interesse e sicurezza (Art. 6.1.f):</strong> prevenzione di abusi, frodi, accessi non autorizzati e moderazione della community.</li>
            </ol>

            <h3>Articolo 5 — Sicurezza Cloud, Conservazione e Divieto di Cessione a Terzi</h3>
            <ul>
                <li><strong>Crittografia HTTPS / TLS:</strong> ogni comunicazione tra l'app mobile e il backend viaggia esclusivamente su protocollo crittografato TLS.</li>
                <li><strong>Infrastruttura Cloud Sicura:</strong> database <strong>MongoDB Atlas</strong> con crittografia a riposo, server API <strong>Render</strong> isolato, <strong>Google Firebase / Apple APNs</strong> per le notifiche push ed elaborazione effimera <strong>Google Gemini API</strong> per le didascalie ironiche dell'Album evento.</li>
                <li><strong>Conservazione Limitata degli Eventi:</strong> gli eventi conclusi (incluse le foto dell'Album Segreto, le proposte e le notifiche collegate) vengono rimossi automaticamente dal database trascorsi <strong>5 giorni</strong> dalla data di conclusione.</li>
                <li><strong>Zero Vendita di Dati Personali:</strong> i dati degli utenti <strong>non vengono mai venduti, affittati o ceduti</strong> a broker di dati o terze parti commerciali.</li>
            </ul>

            <h3>Articolo 6 — Diritti dell'Utente e Cancellazione Totale Istantanea (Art. 17 GDPR)</h3>
            <p>Ogni utente può esercitare in qualunque momento i diritti previsti dagli articoli 15–22 del GDPR (accesso, rettifica, portabilità, limitazione e cancellazione):</p>

            <div class="callout callout-emerald">
                <p style="margin-bottom: 0;"><strong>Cancellazione Istantanea Direttamente dall'App:</strong><br>
                Puoi eliminare per sempre e in completa autonomia il tuo account in qualsiasi momento seguendo il percorso:<br>
                <code>Profilo</code> ➔ <code>Area Riservata</code> ➔ <code>Zona Pericolo</code> ➔ <code>Elimina Definitivamente Account</code>.<br>
                La conferma rimuove in tempo reale e in modo irreversibile dal database profilo, credenziali, punteggi, inventario virtuale e storico attività. In alternativa puoi scrivere a <a href="mailto:fantaeventi.assistenza@gmail.com">fantaeventi.assistenza@gmail.com</a>.</p>
            </div>

            <h3>Articolo 7 — Tutela dei Minori (13+)</h3>
            <p>FantaEventi è destinata ad un pubblico di età pari o superiore a <strong>13 anni</strong> (o all'età minima prevista per il consenso digitale nel proprio Paese di residenza). Eventuali account riconducibili a minori di 13 anni privi di consenso genitoriale vengono immediatamente disattivati e cancellati.</p>
        </article>

        <!-- ================= PARTE II: TERMINI DI SERVIZIO ================= -->
        <article id="termini" class="doc-section">
            <div class="section-header">
                <div class="section-icon">TOS</div>
                <div>
                    <span class="badge badge-purple">Regolamento Community, FantaStore &amp; Linee Guida Store</span>
                    <h2>PARTE II — Termini e Condizioni di Utilizzo</h2>
                </div>
            </div>

            <div class="callout">
                <p style="margin-bottom: 0;">L'utilizzo dell'applicazione mobile <strong>FantaEventi</strong> implica l'accettazione integrale dei presenti Termini e Condizioni. Qualora l'utente non concordi con quanto previsto, è invitato a non utilizzare il servizio e ad eliminare il proprio account.</p>
            </div>

            <h3>Articolo 1 — Finalità Esclusivamente Ricreativa (Nessun Gioco d'Azzardo)</h3>
            <ul>
                <li><strong>Valore Puramente Simbolico:</strong> Punti Fanta, classifiche, livelli XP, trofei, FantaSpicci e personalizzazioni profilo hanno natura esclusivamente ludica e virtuale.</li>
                <li><strong>Zero Scommesse o Premi in Denaro:</strong> FantaEventi non gestisce né consente scommesse in denaro reale, quote di partecipazione a pagamento o conversione di valute/punti virtuali in denaro o beni reali.</li>
            </ul>

            <h3>Articolo 2 — Valuta Virtuale "FantaSpicci", FantaStore, Acquisti In-App e Abbonamento VIP Club No-Ads</h3>
            <ul>
                <li><strong>FantaSpicci &amp; FantaStore:</strong> i <em>FantaSpicci</em> sono la valuta virtuale interna ottenibile gratuitamente (regalo giornaliero di mezzanotte, podi evento, conversione Punti Fanta, spot video volontari) oppure tramite pacchetti opzionali una-tantum In-App (da 0,99 € a 49,99 €). Consentono di sbloccare oggetti estetici per il profilo (Accessori, Cornici e Targhette) conservati nel proprio Armadietto. Ogni sblocco confermato nel Negozio è definitivo e i FantaSpicci non sono rimborsabili né convertibili in valuta reale, salvo quanto previsto dalle norme inderogabili a tutela del consumatore.</li>
                <li><strong>Abbonamento Mensile VIP Club No-Ads (2,49 €/mese):</strong> sottoscrizione facoltativa auto-rinnovabile che disattiva banner e annunci pubblicitari automatici, sblocca Cornice e Targhetta VIP esclusive nell'Armadietto e accredita il bonus mensile di FantaSpicci.</li>
                <li><strong>Fatturazione e Disdetta tramite Store Ufficiali:</strong> tutti i pagamenti sono processati in totale sicurezza da <strong>Apple App Store</strong> o <strong>Google Play Store</strong> (FantaEventi non raccoglie né memorizza mai numeri di carte di credito o coordinate bancarie). L'abbonamento VIP si rinnova automaticamente di mese in mese al prezzo di <strong>2,49 €/mese</strong> salvo disdetta effettuata almeno <strong>24 ore prima</strong> della fine del periodo in corso dalle impostazioni Abbonamenti del proprio Apple ID o account Google Play.</li>
            </ul>

            <h3>Articolo 3 — Regole di Condotta UGC, Blocco Utenti e Moderazione (Apple Guideline 1.2)</h3>
            <p>Gli utenti sono responsabili dei contenuti (nickname, titoli eventi, regole proposte, immagini profilo/copertina, prove F.E.A.R. e foto caricate nell'Album Segreto) condivisi sull'app. È severamente vietato pubblicare contenuti osceni, illegali, diffamatori, violenti, pornografici, discriminatori o lesivi dei diritti di terzi.</p>

            <div class="table-wrap">
                <table class="data-table">
                    <thead>
                        <tr>
                            <th>Strumento di Tutela</th>
                            <th>Funzionamento Immediato</th>
                            <th>Intervento di Moderazione</th>
                        </tr>
                    </thead>
                    <tbody>
                        <tr>
                            <td><strong style="color: var(--red);">Blocca Utente</strong></td>
                            <td>Dalla sezione <strong>Amici</strong> del Profilo è possibile bloccare istantaneamente un utente, interrompendo amicizia e interazioni dirette fino a eventuale sblocco.</td>
                            <td>Effetto immediato in tempo reale sul database.</td>
                        </tr>
                        <tr>
                            <td><strong style="color: var(--amber);">Segnala Utente / Contenuto</strong></td>
                            <td>Dalla scheda Evento o Amici è possibile inviare una segnalazione motivata direttamente al <strong>Centro Moderazione</strong>.</td>
                            <td>Presa in carico entro 24 ore con facoltà di rimozione contenuti, ammonizione ufficiale o sospensione definitiva (ban) dell'account.</td>
                        </tr>
                    </tbody>
                </table>
            </div>

            <h3>Articolo 4 — Limitazione di Responsabilità &amp; Legge Applicabile</h3>
            <ul>
                <li>L'applicazione è fornita <em>"così com'è"</em>; il Titolare non risponde di interruzioni temporanee dovute alla connettività mobile o ai fornitori cloud esterni.</li>
                <li>Il Titolare non è responsabile per eventuali discussioni amichevoli tra partecipanti legate all'esito delle votazioni, alle decisioni dei giudici nel modulo <strong>F.E.A.R.</strong> o al tono goliardico e ironico delle didascalie generate dall'IA nell'Album dell'evento.</li>
                <li>I presenti Termini sono regolati dalla <strong>Legge Italiana</strong> e dalle normative dell'<strong>Unione Europea</strong> a tutela dei consumatori.</li>
            </ul>
        </article>

        <!-- ================= PARTE III: CONTATTI ================= -->
        <article id="contatti" class="doc-section">
            <div class="section-header">
                <div class="section-icon">INFO</div>
                <div>
                    <span class="badge badge-emerald">Assistenza Ufficiale Entro 24 Ore</span>
                    <h2>PARTE III — Contatti Ufficiali &amp; Richieste GDPR</h2>
                </div>
            </div>

            <p>Per esercitare i tuoi diritti GDPR, segnalare abusi o richiedere assistenza tecnica su account, eventi e acquisti In-App, contatta il supporto ufficiale:</p>

            <div class="callout callout-emerald" style="text-align: center; padding: 24px;">
                <p style="font-size: 15px; margin-bottom: 6px;"><strong>Email Ufficiale Assistenza &amp; Privacy FantaEventi:</strong></p>
                <a href="mailto:fantaeventi.assistenza@gmail.com" style="font-family: 'Poppins', sans-serif; font-size: 20px; font-weight: 800; color: var(--lime);">fantaeventi.assistenza@gmail.com</a>
                <p style="font-size: 13px; color: var(--text-muted); margin-top: 8px; margin-bottom: 0;">Tempo medio di riscontro: entro 24 ore lavorative.</p>
            </div>
        </article>

    </div>

    <footer>
        <p>© 2026 <strong>FantaEventi</strong> — Ideato e sviluppato da <strong>Claudio Simonelli</strong>. Tutti i diritti riservati.</p>
        <p style="margin-top: 6px; font-size: 12.5px;">Documento ufficiale conforme per Google Play Console &amp; Apple App Store.</p>
    </footer>

</body>
</html>''';
}
