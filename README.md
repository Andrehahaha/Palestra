# Tiger

**English** | [Italiano](README.it.md)

Flutter app for planning and logging gym workouts, built around the athlete/coach relationship. It works offline and syncs with Firebase when a connection is available. It also uses Gemini, through a small proxy, to import training plans from photos and PDFs.

> This is a prototype. I started it mainly to see how far I could push an LLM integration inside a Flutter app with local/cloud sync, so some parts are still rough.

## Features

**Athlete**
- Training plans organised in folders (drag & drop)
- Set logging with kg, reps and RPE, RIR or % of 1RM
- Workout history with notes, plus a "next week" screen that recalculates the loads
- PR mode for squat, bench and deadlift, with warm-up sets and attempts
- Profile with calendar, charts, body measurements and custom exercises
- Full JSON backup and import

**Coach**
- Dashboard and a library of template plans
- Athletes linked by email
- Plans sent to the athlete through Firestore, with access to their logs and feedback

**AI**
- Import a plan from a photo or a PDF, including the week/session structure
- Written review of a folder of workouts
- Exercise name normalisation, with an EN to IT dictionary as fallback

**Pain and recovery**
- Choose the area that hurts and get general guidelines. This is informational only and not medical advice.

## Tech stack

- Flutter / Dart (SDK 3.11+)
- Firebase Auth, Cloud Firestore
- SharedPreferences for local data
- fl_chart, pdf, file_picker, image_picker, share_plus
- AI proxy: Cloudflare Worker or Firebase Functions (Node.js), calling Gemini

## Project structure

```
lib/
  models/          Scheda, Esercizio, Serie, Allenamento, ...
  screens/         auth, home, training, coach, profile, wellness
  services/        AI client, load calculations, progress sync
ai-proxy-worker/   AI proxy as a Cloudflare Worker
functions/         same proxy as Firebase Functions
test/
```

## How the AI part works

The Gemini key is never shipped in the app. The app sends its Firebase ID token to the proxy, the proxy verifies it and then calls Gemini with a key stored as a server-side secret.

```mermaid
sequenceDiagram
  participant App
  participant Proxy
  participant Gemini
  App->>Proxy: POST /analyzeWorkoutPhoto (Bearer Firebase ID token)
  Proxy->>Proxy: verify token
  Proxy->>Gemini: request with GEMINI_API_KEY
  Gemini-->>Proxy: response
  Proxy-->>App: JSON
```

Both proxy versions expose the same endpoints: `analyzeWorkoutPhoto`, `analyzeWorkoutPdf` and `reviewWorkoutFolder`.

**Cloudflare Worker** (the one the app uses by default). Set `FIREBASE_PROJECT_ID` in `wrangler.toml` first.

```bash
cd ai-proxy-worker
npm install
npx wrangler login
npx wrangler secret put GEMINI_API_KEY
npx wrangler deploy
```

**Firebase Functions** (requires the Blaze plan, deployed to `europe-west1`):

```bash
cd functions
npm install
firebase functions:secrets:set GEMINI_API_KEY
firebase deploy --only functions
```

## Getting started

You need the Flutter SDK, a Firebase project with Authentication and Firestore enabled, and Android Studio and/or Xcode.

```bash
flutter pub get
flutter run --dart-define=AI_PROXY_BASE_URL=https://<your-proxy>
```

The app is configured for my Firebase project. To use your own, regenerate `lib/firebase_options.dart` with `flutterfire configure` or pass your keys with `--dart-define`.

Build-time variables:

| Variable | Description |
| --- | --- |
| `AI_PROXY_BASE_URL` | Base URL of the AI proxy |
| `AI_PROXY_FALLBACK_BASE_URL` | Optional second proxy, used if the first one fails |
| `FIREBASE_KEY_ANDROID`, `FIREBASE_KEY_IOS`, `FIREBASE_KEY_WEB` | Firebase API keys |

Android release build:

```bash
flutter build appbundle \
  --dart-define=AI_PROXY_BASE_URL=https://<your-proxy> \
  --dart-define=FIREBASE_KEY_ANDROID=<key>
```

For signing, copy `android/key.properties.example` to `android/key.properties` and fill in `storeFile`, `storePassword`, `keyAlias` and `keyPassword`.

Firestore and Storage rules are in `firestore.rules` and `storage.rules`:

```bash
firebase deploy --only firestore:rules,storage
```

## Data

Plans, history, personal records and app state are stored locally first. When the user is logged in they are synced to Firestore, mainly under `users/{uid}`, `schede_assegnate` and `coaches/{coachId}/athletes/{athleteId}/...` (daily progress and current stats).

## Tests

```bash
flutter test
```

The tests cover AI import of Big 3 plans and PDF programs, next-week progression, defaults for older saved plans and history ordering.

## Known limitations

- Photo import depends a lot on how readable the picture is.
- The pain module gives general information and does not replace a medical opinion.

## License

MIT, see [LICENSE](LICENSE).
