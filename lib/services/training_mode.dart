import '../models/esercizio.dart';
import '../models/scheda.dart';
import '../models/serie.dart';
import 'recupero.dart';

/// Una serie della scheda: indice dell'esercizio e della serie.
typedef Posizione = ({int esercizio, int serie});

/// Regole del training mode (un esercizio alla volta), senza interfaccia.
abstract final class TrainingMode {
  /// La prima serie non fatta dall'esercizio [da] in poi; se non ce ne sono,
  /// la prima rimasta negli esercizi prima. `null` se è tutto fatto.
  static Posizione? prossima(Scheda scheda, {int da = 0}) {
    final n = scheda.esercizi.length;
    for (var k = 0; k < n; k++) {
      final i = (da + k) % n;
      final serie = scheda.esercizi[i].serieAttive;
      for (var j = 0; j < serie.length; j++) {
        if (!serie[j].isCompletata) return (esercizio: i, serie: j);
      }
    }
    return null;
  }

  /// Segna fatta la serie in [p] con [peso] e [reps] e dà la prossima:
  /// la prima mancante dello stesso esercizio, poi gli esercizi dopo.
  static Posizione? segnaFatta(Scheda scheda, Posizione p, {required String peso, required String reps}) {
    final serie = scheda.esercizi[p.esercizio].serieAttive[p.serie];
    serie
      ..peso = peso
      ..ripetizioniFatte = reps
      ..isCompletata = true;
    return prossima(scheda, da: p.esercizio);
  }

  /// Peso e ripetizioni da mostrare: quelli della serie, se ci sono, se no
  /// quelli della volta scorsa ([precedente]), se no vuoti.
  static ({String peso, String reps}) valoriIniziali(Serie serie, Map<String, String>? precedente) => (
        peso: serie.peso.isNotEmpty ? serie.peso : (precedente?['peso'] ?? ''),
        reps: serie.ripetizioniFatte.isNotEmpty ? serie.ripetizioniFatte : (precedente?['reps'] ?? ''),
      );

  /// Secondi di recupero dopo [serie]; 0 per l'avvicinamento.
  static int recupero(Esercizio esercizio, Serie serie) =>
      serie.tipo == 'Avvicinamento' ? 0 : Recupero.secondi(esercizio.recupero);
}
