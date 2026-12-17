# 📱 FantaEventi 2.0 — App Mobile (iOS & Android)

Client mobile multipiattaforma realizzato in **Flutter**, progettato con un'interfaccia moderna **Dark & Gold** ad alto contrasto pensata per essere usata comodamente con una sola mano durante feste, cene e serate tra amici.

---

## 🧭 Architettura Software (MVVM)

L'applicazione segue rigorosamente il pattern **Model – View – ViewModel (MVVM)** per separare la logica di presentazione, lo stato reattivo e le comunicazioni di rete:

- **`lib/models/`** — Modelli dati immutabili e tipizzati (*Utente*, *Evento*, *BonusMalus*, *Votazione*, *RichiestaVar*, *FotoAlbumEvento*, *FantaStoreCatalog*).
- **`lib/viewmodels/`** — Gestione reattiva dello stato delle schermate (`ChangeNotifier`), sincronizzazione intelligente dei timer live (attivi solo a evento in corso o durante la revisione F.E.A.R. del Giudice) e validazione preventiva delle azioni.
- **`lib/views/`** — Schermate principali e modali interattivi (*Home & Speed-Dial*, *Dettaglio Evento*, *Creazione Evento con Mappa*, *Profilo Giocatore*, *Tribunale F.E.A.R.*, *FantaStore & Armadietto*, *Shop FantaSpicci*, *Centro Notifiche*).
- **`lib/widgets/`** — Componenti grafici riutilizzabili, avatar decorati con cornici e accessori vettoriali, carosello Album con generatore di Card social ad alta risoluzione (`dart:ui` Canvas), tutorial interattivo guidato con spotlight e toast contestuali sopra la tastiera.
- **`lib/services/`** — Livello infrastrutturale singleton per chiamate REST autenticate, notifiche push native (FCM + APNs), acquisti In-App (Apple App Store & Google Play) e annunci Google AdMob con gestione consensi GDPR/ATT.

---

## 🌟 Esperienza Utente & Moduli Chiave

### 1. Home & Doppio Speed-Dial Rapido
- **Pulsante `+` (Destra)**: accesso istantaneo alla creazione di un nuovo Evento o alla proposta di un Bonus/Malus.
- **Pulsante Carrello Oro (Sinistra)**: menu animato rapido verso **🪙 Shop FantaSpicci**, **🏪 Negozio** e **🎒 Armadietto**.
- **Tutorial Interattivo Integrato**: percorso guidato passo-passo al primo ingresso con evento dimostrativo e premio di benvenuto.

### 2. Centro di Controllo Evento & F.E.A.R.
- Classifica live dinamica con avatar personalizzati dei giocatori (cornici, accessori e targhette visibili in tempo reale).
- **Tribunale del F.E.A.R.**: invio contestazioni con scatto fotografico, scelta testimoni e aggiornamento in diretta dei voti dei testimoni sul modale del Giudice senza mai dover ricaricare la pagina.
- Gestione granulare dello storno assegnazioni da parte dell'organizzatore, capace di distinguere automaticamente tra assegnazioni ordinarie stornabili e sentenze ufficiali F.E.A.R. protette.

### 3. Rullino Segreto, Galleria Fullscreen & Social Card Engine
- **Modalità Capsula del Tempo**: caricamento illimitato di foto da fotocamera o galleria con blocco totale della visualizzazione finché l'evento non è concluso.
- **Galleria Sbloccata & Fullscreen**: carosello cronologico orizzontale e vista a schermo intero con zoom fino a `4.5x` (pinch-to-zoom e doppio tocco) e scorrimento orizzontale continuo tra tutte le foto sia da rimpicciolite sia da ingrandite.
- **Motore Grafico Social (`dart:ui` Canvas)**: generazione istantanea sul dispositivo di Card PNG ad alta risoluzione (`900 px`) che riproducono fedelmente l'intestazione dell'evento, l'avatar dell'autore, la foto integrale e il banner con la battuta ironica dell'IA, pronte per condividere o salvare una singola foto o l'intero album con un tocco.

### 4. Personalizzazione Profilo, FantaStore & Audio Custom
- **Armadietto & Anteprima Live**: combinazione libera di 1 Accessorio sopra l'avatar, 1 Cornice luminosa e 1 Targhetta sotto il nickname tra oltre 45 oggetti sbloccabili per livello.
- **Convertitore Punti Fanta ➔ FantaSpicci**: card interattiva nel profilo per convertire i punti accumulati negli eventi in valuta virtuale (`20 PT = 1 FS`), affiancata dal regalo giornaliero gratuito di `+20 FS` a mezzanotte.
- **Suoni Notifiche Personalizzabili**: selettore audio dedicato per scegliere suonerie distinte per *Bonus*, *Malus*, *F.E.A.R.*, *Nuove Regole* e *Inviti*, supportato nativamente sia su Android sia su iPhone (`.caf`).

---

## 🚀 Build & Distribuzione Automatizzata

La distribuzione mobile è interamente automatizzata tramite **GitHub Actions** (`.github/workflows/build_ios.yml`):
- **Android**: compilazione automatica del pacchetto release `.apk` scaricabile dagli artefatti di build.
- **iOS**: compilazione su runner macOS, firma digitale con certificati Apple Distribution e caricamento diretto su **Apple TestFlight** tramite App Store Connect API.
