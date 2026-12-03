# Tiger

[English](README.md) | **Italiano**

App Flutter per programmare e registrare gli allenamenti in palestra, pensata per il rapporto tra atleta e coach. Funziona anche offline e si sincronizza con Firebase quando c'è connessione. Usa inoltre Gemini, tramite un piccolo proxy, per importare le schede da foto e PDF.

> È un prototipo. L'ho iniziato soprattutto per capire fin dove si poteva spingere l'integrazione di un LLM in un'app Flutter con sincronizzazione locale/cloud, quindi alcune parti sono ancora da rifinire.

## Funzionalità

**Atleta**
- Schede organizzate in cartelle (drag & drop)
- Registrazione delle serie con kg, ripetizioni e RPE, RIR o % del massimale
- Storico allenamenti con note e una schermata "settimana successiva" che ricalcola i carichi
- PR mode per squat, panca e stacco, con serie di riscaldamento e tentativi
- Profilo con calendario, grafici, misure corporee ed esercizi personalizzati
- Backup completo in JSON e import da file

**Coach**
- Dashboard e libreria di schede modello
- Collegamento degli atleti tramite email
- Invio delle schede all'atleta via Firestore, con accesso ai suoi log e feedback

**AI**
- Import di una scheda da foto o da PDF, compresa la struttura settimane/sedute
- Analisi testuale di una cartella di allenamenti
- Normalizzazione dei nomi degli esercizi, con un dizionario EN-IT come fallback

**Dolore e recupero**
- Si sceglie la zona dolorante e si ricevono indicazioni generali. È solo informativo, non è un consiglio medico.

## Tecnologie

- Flutter / Dart (SDK 3.11+)
- Firebase Auth, Cloud Firestore
- SharedPreferences per i dati locali
- fl_chart, pdf, file_picker, image_picker, share_plus
- Proxy AI: Cloudflare Worker o Firebase Functions (Node.js) che chiamano Gemini

## Struttura del progetto

```
lib/
  models/          Scheda, Esercizio, Serie, Allenamento, ...
  screens/         auth, home, training, coach, profile, wellness
  services/        client AI, calcolo carichi, sync dei progressi
ai-proxy-worker/   proxy AI come Cloudflare Worker
functions/         lo stesso proxy come Firebase Functions
test/
```

## Come funziona la parte AI

La chiave di Gemini non è mai dentro l'app. L'app manda il suo ID token di Firebase al proxy, il proxy lo verifica e poi chiama Gemini con una chiave salvata come secret lato server.

```mermaid
sequenceDiagram
  participant App
  participant Proxy
  participant Gemini
  App->>Proxy: POST /analyzeWorkoutPhoto (Bearer ID token Firebase)
  Proxy->>Proxy: verifica token
  Proxy->>Gemini: richiesta con GEMINI_API_KEY
  Gemini-->>Proxy: risposta
  Proxy-->>App: JSON
```

Le due versioni del proxy hanno gli stessi endpoint: `analyzeWorkoutPhoto`, `analyzeWorkoutPdf` e `reviewWorkoutFolder`.

**Cloudflare Worker** (quello usato di default dall'app). Prima imposta `FIREBASE_PROJECT_ID` in `wrangler.toml`.

```bash
cd ai-proxy-worker
npm install
npx wrangler login
npx wrangler secret put GEMINI_API_KEY
npx wrangler deploy
```

**Firebase Functions** (serve il piano Blaze, deploy su `europe-west1`):

```bash
cd functions
npm install
firebase functions:secrets:set GEMINI_API_KEY
firebase deploy --only functions
```

## Avvio

Servono Flutter SDK, un progetto Firebase con Authentication e Firestore attivi, e Android Studio e/o Xcode.

```bash
flutter pub get
flutter run --dart-define=AI_PROXY_BASE_URL=https://<tuo-proxy>
```

L'app è configurata sul mio progetto Firebase. Per usare il tuo rigenera `lib/firebase_options.dart` con `flutterfire configure` oppure passa le tue chiavi con `--dart-define`.

Variabili di build:

| Variabile | Descrizione |
| --- | --- |
| `AI_PROXY_BASE_URL` | URL base del proxy AI |
| `AI_PROXY_FALLBACK_BASE_URL` | Secondo proxy opzionale, usato se il primo non risponde |
| `FIREBASE_KEY_ANDROID`, `FIREBASE_KEY_IOS`, `FIREBASE_KEY_WEB` | Chiavi API di Firebase |

Build release Android:

```bash
flutter build appbundle \
  --dart-define=AI_PROXY_BASE_URL=https://<tuo-proxy> \
  --dart-define=FIREBASE_KEY_ANDROID=<chiave>
```

Per la firma copia `android/key.properties.example` in `android/key.properties` e compila `storeFile`, `storePassword`, `keyAlias` e `keyPassword`.

Le regole di Firestore e Storage sono in `firestore.rules` e `storage.rules`:

```bash
firebase deploy --only firestore:rules,storage
```

## Dati

Schede, storico, record personali e stato dell'app vengono salvati prima in locale. Quando l'utente è loggato si sincronizzano su Firestore, principalmente in `users/{uid}`, `schede_assegnate` e `coaches/{coachId}/athletes/{athleteId}/...` (progressi giornalieri e statistiche attuali).

## Test

```bash
flutter test
```

I test coprono l'import AI delle schede Big 3 e dei programmi da PDF, la progressione alla settimana successiva, i valori di default delle schede salvate con versioni precedenti e l'ordinamento dello storico.

## Limiti noti

- L'import da foto dipende molto dalla leggibilità dell'immagine.
- Il modulo dolore dà informazioni generali e non sostituisce il parere di un medico.

## Licenza

MIT, vedi [LICENSE](LICENSE).
