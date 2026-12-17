# 🏆 FantaEventi 2.0 — Serate tra Amici

**FantaEventi 2.0** è un'applicazione mobile multipiattaforma (**iOS & Android**) progettata per trasformare feste, cene, viaggi ed eventi tra amici in una sfida interattiva in tempo reale, combinando **gamification sociale**, **votazioni democratiche live**, **arbitrato multimediale (F.E.A.R.)** e **Intelligenza Artificiale generativa (Google Gemini Vision)**.

---

## ✨ Panoramica dell'Esperienza di Gioco

FantaEventi porta le dinamiche dei fantasy-game nella vita reale: ogni serata ha un regolamento vivo costruito dai partecipanti stessi, una classifica in tempo reale, un rullino fotografico segreto che si sblocca solo a fine festa e un ecosistema completo di progressione e personalizzazione estetica del profilo.

### 🎮 Funzionalità Principali

- **📅 Eventi Live & Geolocalizzazione**
  - Creazione eventi con copertina personalizzata, punto di ritrovo su mappa interattiva e inviti rapidi tramite **Codice Amico** univoco.
  - Gestione completa delle partecipazioni (*Confermati*, *In Sospeso*, *Rifiutati*, *Esci dall'Evento* con protezione anti-farming) e passaggi di stato automatici (*In Programma* ➔ *In Corso* ➔ *Concluso*).

- **🗳️ Democrazia in Tempo Reale & Quorum Dinamico**
  - Ogni partecipante può proporre nuovi **Bonus** o **Malus** goliardici.
  - Le proposte entrano immediatamente nelle **Votazioni Live** (`PRO` / `CONTRO`) con calcolo dinamico della maggioranza assoluta richiesta per l'approvazione.

- **⚖️ Tribunale del F.E.A.R. (*Fanta Eventi Assistant Referee*)**
  - Sistema arbitrale integrato per richiedere l'assegnazione di un Bonus o denunciare un Malus con **prova fotografica** e **testimoni oculari**.
  - Gestione automatica del conflitto di interessi (nomina di un Giudice neutrale se l'organizzatore è parte in causa), sincronizzazione live dei voti dei testimoni sulla schermata del Giudice e sanzione automatica per *Falsa Testimonianza* in caso di accuse infondate.

- **🎞️ Rullino Segreto & Album con Roast AI (Google Gemini Vision)**
  - Ispirato alle fotocamere usa-e-getta: durante l'evento tutti i partecipanti scattano o caricano foto che vengono **sigillate** e restano invisibili a chiunque fino al termine della serata.
  - A evento concluso, l'album si sblocca in un carosello cronologico orizzontale (con galleria fullscreen zoomabile e scorrevole) in cui ogni foto è commentata da una **battuta ironica personalizzata** generata dall'IA visiva su ciò che appare realmente nello scatto.
  - Esportazione e condivisione social (WhatsApp, Instagram, Galleria) sia della singola foto sia dell'**intero album** sotto forma di **Card grafiche ad alta definizione** con la battuta dell'IA stampata sotto.

- **🥇 Podio Social & Hall of Fame (6 Riconoscimenti)**
  - Alla conclusione dell'evento vengono incoronati il vincitore sul **Podio Ufficiale** (con card grafica condivisibile sui social) e i 6 titoli speciali permanenti in bacheca: *Il Campione*, *Re dei Malus*, *L'Avvocato*, *Il Fantasma*, *Lo Sbirro* e *Il Giustiziere*.

- **🪙 Economia Virtuale, FantaSpicci, Negozio & Armadietto**
  - Progressione a **Livelli XP** giocando eventi e votando regole.
  - Valuta virtuale **FantaSpicci (FS)** ottenibile tramite regalo giornaliero gratuito a mezzanotte (`+20 FS`), premi podio, conversione dei propri *Punti Fanta* (`20:1`), video premio facoltativi, pacchetti dello **Shop FantaSpicci** e abbonamento **Club VIP No-Ads**.
  - Oltre **45 oggetti estetici** sbloccabili a livelli nel **Negozio** (*Accessori*, *Cornici animate/luminose*, *Targhette*) equipaggiabili dal proprio **Armadietto** e visibili a tutti in Classifica Live, sul Podio e nella Lista Amici.

---

## 🏗️ Architettura del Sistema

Il progetto adotta un'architettura moderna client-server interamente sviluppata in **Dart**, garantendo coerenza dei modelli dati, alte prestazioni e manutenzione unificata tra app mobile e backend cloud.

```mermaid
flowchart LR
    subgraph Mobile["📱 App Mobile (Flutter • MVVM)"]
        UI["Views & Custom Canvas UI"]
        VM["ViewModels (State & Timers)"]
        SVC["Services (API, Push, IAP, AdMob)"]
        UI <--> VM <--> SVC
    end

    subgraph Cloud["☁️ Backend Cloud (Dart Shelf • Render 24/7)"]
        API["REST API & Auth Middleware"]
        SCHED["Lifecycle Scheduler Always-On"]
        CTRL["Domain Controllers"]
        API --> CTRL
        SCHED --> CTRL
    end

    subgraph External["🔌 Infrastruttura & Servizi Esterni"]
        DB[("MongoDB Atlas")]
        AI["Google Gemini Vision AI"]
        PUSH["Firebase FCM + Apple APNs"]
        MAIL["Brevo Email (OTP Reset)"]
        STORE["Apple IAP / Google Play / AdMob"]
    end

    SVC <-->|"HTTPS + JWT"| API
    SVC <--> STORE
    CTRL <--> DB
    CTRL <--> AI
    CTRL --> PUSH
    CTRL --> MAIL
```

---

## 🛠️ Stack Tecnologico

| Area | Tecnologie Principali |
| :--- | :--- |
| **App Mobile (iOS & Android)** | Flutter `3.41` • Dart `3.11` • Architettura **MVVM** • Rendering grafico nativo `dart:ui` Canvas |
| **Backend & API** | Dart `Shelf` & `shelf_router` • Hosting Cloud Always-On 24/7 su **Render** |
| **Database** | **MongoDB Atlas** (Cloud NoSQL crittografato, gestione ciclo di vita e pulizia automatica post-evento) |
| **Intelligenza Artificiale** | **Google Gemini Flash Vision API** (analisi multimodale delle immagini e generazione copy ironico contestuale) |
| **Notifiche Push & Audio** | **Firebase Cloud Messaging (HTTP v1)** + **Apple APNs (`.p8`)** con 5 canali sonori personalizzabili (`.caf` / Android Channels) |
| **Monetizzazione** | **Google AdMob** (con consenso GDPR UMP & Apple ATT) • **In-App Purchases** (Abbonamento VIP No-Ads + 5 pacchetti consumabili) |
| **CI/CD & Distribuzione** | **GitHub Actions** (build automatica APK Android + firma digitale e upload automatico su **Apple TestFlight**) |

---

## 🛡️ Punti di Forza Tecnici & Sicurezza

1. **Sicurezza Account & Sessione Singola ("1 Profilo = 1 Dispositivo")**
   - Hashing crittografico delle password tramite **PBKDF2-HMAC-SHA256** con salt casuale univoco.
   - Autenticazione **JWT firmata HMAC-SHA256** legata all'ID di sessione del dispositivo: un eventuale accesso su un nuovo telefono invalida istantaneamente la sessione sul dispositivo precedente.
2. **Resilienza di Rete & Integrità dei Dati**
   - Ogni azione modificativa richiede conferma autorevole del server prima di aggiornare lo stato locale, con feedback immediati e chiari in assenza di connettività.
   - Sincronizzazione live intelligente attiva solo durante lo svolgimento effettivo degli eventi per ottimizzare batteria e traffico dati.
3. **Tutela della Community & Conformità Store (GDPR & Apple Guideline 1.2)**
   - Strumenti completi di moderazione per contenuti generati dagli utenti (segnalazione giocatori e foto, blocco immediato amici, Centro Moderazione amministrativo) ed eliminazione totale e irreversibile dell'account direttamente dall'app (Art. 17 GDPR).
4. **Ottimizzazione Automatica dello Storage**
   - Pulizia automatica programmata degli eventi conclusi da oltre 5 giorni e dei relativi allegati multimediali, mantenendo invece intatti per sempre nel profilo dei giocatori trofei, livelli XP, punti, amicizie e oggetti dell'Armadietto.

---

## 📂 Struttura del Repository

- [`mobile/`](./mobile) — Applicazione Flutter multipiattaforma per iOS e Android (architettura MVVM, UI dark/gold personalizzata, store, album e notifiche).
- [`backend/`](./backend) — Server REST API in Dart Shelf, scheduler automatico eventi, integrazione Gemini Vision AI, sicurezza JWT e connessione MongoDB Atlas.
- [`.github/workflows/`](./.github/workflows) — Pipeline CI/CD automatizzata per compilazione Android e rilascio diretto su Apple TestFlight.

---

**Ideato e progettato da Cloud (Claudio Simonelli)** — *© 2026 FantaEventi. Tutti i diritti riservati.*
