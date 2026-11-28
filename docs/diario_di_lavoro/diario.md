# Diario di lavoro — Tiger

Note brevi su cosa ho cambiato e perché.

## 25–26 novembre 2026 — Riordino del codice

Partito dai file che cambiavo più spesso. Ogni modifica andava ripetuta in
più posti, quindi prima di aggiungere funzioni ho riordinato.

- **Carichi %1RM.** La logica Big 3 / PR / percentuali era copiata in sei
  schermate, con valori diversi. Ora sta in `lib/services/carichi.dart`.
- **Stato dell'atleta.** Più schermate scrivevano pezzi di `app_state` su
  Firestore per conto loro, e solo una aggiornava il timestamp locale: al
  riavvio il cloud poteva sovrascrivere le modifiche offline. Ora carica e
  salva tutto `ArchivioAtleta`. Tolto anche l'invio al cloud dei "PR" ricavati
  dalla serie più pesante, che venivano usati come massimale.
- **Allenamenti completati.** Ogni sessione scriveva due documenti e perdeva
  le note. Ora un documento solo, con id fisso, che contiene anche il formato
  letto dalla dashboard del coach.
- **Dolore e stretching.** Logica spostata fuori dalle schermate per poterla
  testare.
- **Proxy AI.** I due backend avevano prompt diversi. Ora condividono
  `functions/ai_shared.js`.
- **workouts_screen.** Riunito in un file; export PDF in `pdf_schede.dart`.
  Corretto il duplicato di scheda che condivideva le settimane con
  l'originale.
- **Chiavi Firebase.** Erano nella storia del repo: ruotate e ora passate con
  `--dart-define-from-file`.

## 26 novembre 2026 — Import da file

**Problema.** Le schede arrivano in PDF, foto o Word e sono programmazioni:
lo stesso giorno cambia nelle settimane (es. panca 3 serie in settimana 1, 6
in settimana 4, 3 con stripping in settimana 10), spesso con una regola di
progressione scritta. L'import leggeva solo una foto e solo la prima
settimana.

**Ragionamento.**
- Un solo "Importa da file". Foto e PDF vanno al proxy così come sono; il
  testo del Word lo estraggo nell'app, perché Gemini non legge i `.docx` e
  non volevo duplicare la conversione nei due backend.
- L'AI legge, l'app calcola: l'AI restituisce le settimane scritte e la
  regola (+kg, +%, RIR, intervallo, testo originale). I numeri li fa la
  logica di progressione che c'era già.
- Il piano sta dentro la scheda (`programma`), così arriva all'atleta quando
  il coach la invia, senza altro lavoro.
- Passando alla settimana dopo: settimana già salvata dall'atleta, poi
  settimana del piano, poi progressione precompilata se c'è una regola,
  altrimenti uguale alla precedente. Schede fatte a mano invariate.
- L'import dalla galleria usa ancora la vecchia richiesta, così funziona
  anche prima di ridistribuire il proxy.

**Fatto.**
1. `programma` sulla scheda e `progressione` sull'esercizio.
2. `ProgrammaSettimane`: decide cosa succede alla settimana dopo.
3. Dettaglio scheda collegato; progressione precompilata con il testo del
   coach.
4. Lettura del testo dai `.docx` (tabelle come righe separate da tab).
5. Proxy: accetta PDF, immagini e testo; prompt per settimane e regole.
6. `AiService.analizzaFile` con limite di 15 MB e controllo del formato.
7. Pulsante "Importa da file" per atleta e coach; il coach invia tutti i
   giorni; la modifica di una scheda non perde più id e piano.

**Correzione: cicli e schede alternate.** La durata del ciclo non è fissa
(2, 3, 4 settimane...) e spesso le schede A e B si alternano. Ora un giorno
alternato è W1 = A, W2 = B con la lunghezza del ciclo, e l'app lo ripete.
Le settimane vanno numerate 1, 2, 3; all'import controllo comunque: dalle
etichette tengo il numero, se manca la W1 la prima settimana diventa la W1,
e il ciclo lo tengo solo se ha senso.

**Prova con una scheda vera (ipertrofia, 15 settimane).** Problemi trovati
e sistemati:
- il proxy chiamava prima l'API v1 di Gemini, che non supporta la risposta
  in JSON: ora parte da v1beta;
- con il ragionamento di Gemini attivo la lettura superava i 2 minuti: per
  l'import è spento, e l'app aspetta fino a 120 secondi;
- la scheda aveva RIR che cambia per settimana, scarichi e la ripartenza dal
  ciclo 2. Aggiunti un calendario per settimana (RIR +n o scarico), la
  durata e la settimana da cui ripartire. L'AI li legge, l'app costruisce la
  settimana. Le schede A/B rientrano qui (durata 2, ripartenza dalla 1).
- Dopo ogni import l'app stampa nel terminale un riepilogo di cosa ha letto.

**Da tenere d'occhio.**
- Va ridistribuito il proxy (Worker e Functions) per usare PDF e Word.
- Una regola del coach non si può ancora togliere dall'app.

## 27–28 novembre 2026 — Confronto con la scheda vera

**Problema.** Confrontando l'import con il PDF, serie e RIR erano giusti ma
c'erano altri errori:
- alcuni nomi erano abbinati male (una pressa per le gambe diventava una
  chest press);
- le schede di programmi diversi finivano tutte nella stessa cartella;
- le tecniche mancavano o erano sull'esercizio sbagliato;
- la W1 non applicava il suo "RIR tabella +2".

**Ragionamento.**
- *Nomi.* Con 800 nomi nel prompt l'AI sceglieva male e la lettura era
  lenta. Ho diviso il lavoro: prima si legge il documento, poi per ogni
  nome incerto l'app propone i 10 più simili e un secondo passaggio
  sceglie, oppure risponde "nessuno". Dopo l'import l'utente vede i nomi
  cambiati e quelli senza foto, li corregge, e la correzione viene
  ricordata.
- *Cartelle.* Una cartella per programma, con il titolo del documento; se
  esiste già diventa "Titolo (2)". Una cartella piena si può eliminare dopo
  una conferma.
- *Tecniche.* La tabella della progressione dice quali tecniche usare in
  ogni settimana: nessuna in W1, solo LP in W2-4, tutte dal ciclo 2. Le
  tecniche restano scritte negli esercizi; il calendario dice quali valgono
  quella settimana e l'app le filtra.
- *Verifica.* Ho scritto un test che fa scorrere il Lunedì della scheda
  dalla W1 alla W16. È lì che è venuto fuori il RIR della W1.

**Fatto.** Abbinamento dei nomi in due passaggi, revisione e memoria
delle correzioni, cartelle senza doppioni, tecnica LP, tecniche per
settimana, RIR della W1, "per braccio" nelle note, recuperi nel log.
La foto passa dallo stesso percorso di PDF e Word.

**Da tenere d'occhio.**
- Il Worker va ridistribuito, altrimenti il secondo passaggio sui nomi e il
  nuovo prompt non sono attivi.
- Le chiavi vecchie sono ancora nella cronologia di git: sono state
  ruotate, ma conviene limitare le nuove nella console Google Cloud.

## 28 novembre 2026 — La W2 che arrivava da un vecchio import

Dopo il deploy, la W1 importata era giusta ma la W2 mostrava già il ciclo 2.
Il log diceva "ripristino snapshot target=2": la settimana non veniva dal
programma, ma da uno storico salvato.

Le schede importate non avevano un id, e l'app ne ricavava uno da nome ed
esercizi. Reimportando lo stesso PDF l'id era identico a quello dell'import
precedente, già eliminato, e con lui tornavano le sue settimane e la bozza,
che è salvata per nome.

**Fatto.** Ogni import riceve un id nuovo. Una bozza con un id diverso dalla
scheda aperta viene ignorata.

## 28 novembre 2026 — La libreria del coach e gli account

La libreria del coach e le schede dell'atleta usavano la stessa chiave sul
telefono. Cambiando account, le schede di uno potevano finire nella libreria
cloud dell'altro. Nel cloud la libreria era salvata per nome: due schede con
lo stesso nome si sovrascrivevano, una rinominata lasciava la vecchia.

**Fatto.**
- La libreria ha un modulo suo, `LibreriaCoach`, con una chiave sua. Le tre
  schermate del coach passano da lì.
- Nel cloud ogni scheda è salvata sotto il suo id. I documenti vecchi, per
  nome, vengono spostati alla prima sincronizzazione.
- Il telefono ricorda di quale account sono i dati. Se entra un altro
  account, i dati locali vengono scartati e si riparte dal cloud.
- Prima di uscire l'app prova a salvare nel cloud, per al massimo 5 secondi.

Ho scelto di scartare tutto, non solo le schede: è la regola più semplice e
nessun dato di un account resta visibile all'altro.

## 28 novembre 2026 — Le settimane della scheda in un modulo

La logica delle settimane (quale mostrare, settimane salvate, bozza, valori
della volta scorsa) stava dentro la schermata della scheda, senza test. È lì
che erano nati gli ultimi bug.

**Fatto.** Un modulo, `SettimaneScheda`, con i suoi test: apertura, avanti,
indietro, eliminazione di una settimana, salvataggio ritardato, fine
allenamento. La schermata tiene solo i bottoni, i dialoghi e i messaggi.

**Corretto.** Dopo "Termina allenamento" la chiusura della schermata
riscriveva la bozza appena cancellata: all'apertura successiva l'allenamento
finito tornava come se fosse in corso. Ora, finito l'allenamento, il modulo
non salva più la bozza.

## 28 novembre 2026 — Training mode

In palestra la scheda mostra troppe cose insieme. Il training mode fa vedere
un esercizio alla volta: la serie da fare in grande, le altre in piccolo, la
nota, il bottone "Serie fatta" e il nome dell'esercizio dopo. Si apre dal
bottone ▶ nell'intestazione della scheda.

**Come funziona.**
- Peso e ripetizioni partono da quelli dell'ultima volta; vuoti se non ci sono.
- Dopo "Serie fatta" il bottone mostra il recupero; toccarlo lo salta.
- Finito un esercizio si passa da soli al successivo.
- Toccando una serie già fatta la si riapre per correggerla.
- Lavora sulla stessa scheda della lista: bozza, storico e "termina" vedono
  le stesse serie.

**Scelta.** A fine recupero suono e vibrazione suonano tre volte e si
fermano, invece di continuare finché non si chiude: il bottone deve tornare
subito "Serie fatta".
