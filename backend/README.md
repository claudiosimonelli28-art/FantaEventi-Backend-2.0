# ☁️ FantaEventi 2.0 — Backend Cloud & AI Engine

Server REST API ad alte prestazioni sviluppato in **Dart** (`Shelf` + `shelf_router`), ospitato in modalità **Always-On 24/7** su **Render** e collegato al database cloud **MongoDB Atlas**.

---

## ⚙️ Ruolo e Responsabilità del Backend

Il backend funge da **unica fonte di verità (*Single Source of Truth*)** per tutta la logica competitiva, economica e di sicurezza di FantaEventi 2.0:

1. **Ciclo di Vita Automatico degli Eventi (Always-On Scheduler)**
   - Uno scheduler interno serializzato monitora continuamente gli eventi sull'orario italiano (`Europe/Rome`, con gestione automatica ora solare/legale).
   - Avvia gli eventi all'orario prestabilito, invia l'avviso automatico *"Rush Finale (-10 minuti)"*, chiude puntualmente gli eventi scaduti calcolando **Podio**, **Premi FantaSpicci** e i **6 Titoli Speciali**, ed elimina automaticamente dopo 5 giorni i dati temporanei degli eventi conclusi.

2. **Motore AI Multimodale per l'Album Segreto (Google Gemini Vision)**
   - Garantisce la segretezza crittografica/logica del rullino: finché un evento è in programma o in corso, il server espone esclusivamente i contatori numerici senza mai trasmettere alcun byte delle immagini.
   - Analizza ogni scatto tramite **Google Gemini Flash Vision** (con sistema di auto-discovery dinamico dei modelli attivi per garantire continuità anche ai futuri aggiornamenti generazionali di Google) generando battute ironiche contestuali cucite sui soggetti o sugli oggetti realmente presenti nella foto.

3. **Economia Virtuale & Validazione FantaStore**
   - Gestisce lato server i saldi **FantaSpicci**, il riscatto giornaliero gratuito di mezzanotte (`+20 FS`), la conversione dei *Punti Fanta* (`20:1`), i limiti anti-abuso sui premi podio e sugli spot giornalieri, gli acquisti irreversibili del catalogo di oltre 45 oggetti, i pacchetti In-App Purchase idempotenti e i vantaggi mensili del **Club VIP No-Ads**.

4. **Tribunale Arbitrale F.E.A.R. & Votazioni Democratiche**
   - Calcola in tempo reale il quorum dinamico delle proposte di gruppo, gestisce le prove fotografiche e i voti dei testimoni del F.E.A.R., applica le sanzioni automatiche per *Falsa Testimonianza* e protegge l'integrità delle sentenze arbitrali rispetto agli storni ordinari.

5. **Notifiche Push Multicanale & Email Transazionali**
   - Invio diretto di notifiche push tramite **Firebase Cloud Messaging (HTTP v1)** con payload APNs personalizzati per i suoni nativi iOS (`.caf`) e canali Android dedicati.
   - Invio codici OTP per il recupero sicuro della password tramite **Brevo Transactional Email API**.

---

## 🔐 Sicurezza & Affidabilità Infrastrutturale

- **Crittografia Password**: hashing **PBKDF2-HMAC-SHA256** con salt univoco e migrazione trasparente al login.
- **Sessione Dispositivo Univoca**: middleware globale JWT che verifica a ogni richiesta la corrispondenza con l'`activeSessionId` del profilo (*1 Profilo = 1 Dispositivo*) e lo stato di moderazione dell'account.
- **Protezione Anti-Abuso & Anti-Deadlock**: rate-limiting in memoria sugli endpoint sensibili (login, registrazione, recupero password), coda serializzata con timeout dedicati e auto-riconnessione trasparente delle socket verso MongoDB Atlas.
- **Trasparenza Legale Integrata**: erogazione diretta della pagina web ufficiale *Informativa sulla Privacy (GDPR) & Termini di Servizio* per Apple App Store e Google Play Console.

---

## 🧩 Moduli Principali (`lib/`)

- `controllers/` — Controller di dominio isolati (*Utente*, *Evento*, *BonusMalus*, *Votazione*, *Var/F.E.A.R.*, *Album AI*, *Notifica*, *Segnalazione*, *Privacy*).
- `db/` — Gestione resiliente della connessione a **MongoDB Atlas** con health-ping automatico.
- `models/` — Modelli di dominio, progressione livelli XP e serializzazione sicura BSON/JSON.
- `services/` — Client **FCM HTTP v1 / APNs** per notifiche push remote.
- `utils/` — Verifica token JWT, hashing PBKDF2, fuso orario italiano, catalogo prezzi progressivi FantaStore e normalizzazione nickname.
