# Glossario

Termini del dominio usati nel codice di Tiger.

- **Scheda**: un giorno di allenamento (es. "Upper - Lunedì"), con i suoi esercizi.
- **Programma**: le settimane scritte dal coach per una scheda importata (W1, W6, ...).
- **Calendario**: per ogni settimana del programma, RIR in più, scarico e tecniche ammesse.
- **Settimana salvata (snapshot)**: la scheda come l'atleta l'ha fatta in una settimana.
- **Bozza**: l'allenamento in corso, salvato mentre lo si fa; una per scheda (per id).
- **Settimane della scheda** (`SettimaneScheda`): il modulo che decide quale settimana
  mostrare, salva settimane e bozza e dà i valori della volta scorsa.
- **Libreria del coach** (`LibreriaCoach`): le schede master del coach, da inviare agli atleti.
- **Archivio dell'atleta** (`ArchivioAtleta`): schede, storico, settimane, PR e preferenze
  dell'atleta, in locale e nel cloud.
- **Database esercizi** (`DatabaseEsercizi`): esercizi dell'app più quelli personali.
- **PR**: massimale di un esercizio (`personal_records`); gli **esercizi tracciati** sono
  quelli mostrati in home.
- **Training mode**: allenamento un esercizio alla volta.
