import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/models/esercizio.dart';
import 'package:palestra/models/scheda.dart';
import 'package:palestra/models/serie.dart';
import 'package:palestra/services/training_mode.dart';

Esercizio _es(String nome, int serie, {int avvicinamento = 0, String recupero = '90', String peso = ''}) => Esercizio(
      nome: nome,
      avvicinamento: avvicinamento,
      workingSet: serie,
      ripetizioni: '8',
      recupero: recupero,
      serieAttive: [
        for (var i = 0; i < avvicinamento; i++) Serie(tipo: 'Avvicinamento'),
        for (var i = 0; i < serie; i++) Serie(tipo: 'Working Set', peso: peso),
      ],
    );

Scheda _scheda(List<Esercizio> es) => Scheda(nome: 'Upper', livello: 'Base', id: 'sch_t', esercizi: es);

void main() {
  group('prossima', () {
    test('la prima serie non fatta', () {
      final s = _scheda([_es('Panca', 2), _es('Rematore', 2)]);
      s.esercizi[0].serieAttive[0].isCompletata = true;
      expect(TrainingMode.prossima(s), (esercizio: 0, serie: 1));
    });

    test("da un esercizio in poi, poi quelle rimaste prima", () {
      final s = _scheda([_es('Panca', 1), _es('Rematore', 1), _es('Curl', 1)]);
      s.esercizi[1].serieAttive[0].isCompletata = true;
      expect(TrainingMode.prossima(s, da: 1), (esercizio: 2, serie: 0));
      s.esercizi[2].serieAttive[0].isCompletata = true;
      expect(TrainingMode.prossima(s, da: 2), (esercizio: 0, serie: 0));
    });

    test('tutto fatto o esercizi senza serie: null', () {
      final s = _scheda([_es('Panca', 1), _es('Vuoto', 0)]);
      s.esercizi[0].serieAttive[0].isCompletata = true;
      expect(TrainingMode.prossima(s), isNull);
    });
  });

  group('segnaFatta', () {
    test('salva i valori, segna la serie e passa alla dopo', () {
      final s = _scheda([_es('Panca', 2), _es('Rematore', 1)]);
      final dopo = TrainingMode.segnaFatta(s, (esercizio: 0, serie: 0), peso: '80', reps: '8');
      final serie = s.esercizi[0].serieAttive[0];
      expect(serie.isCompletata, isTrue);
      expect(serie.peso, '80');
      expect(serie.ripetizioniFatte, '8');
      expect(dopo, (esercizio: 0, serie: 1));
    });

    test("dopo l'ultima serie passa all'esercizio successivo", () {
      final s = _scheda([_es('Panca', 1), _es('Rematore', 1)]);
      expect(TrainingMode.segnaFatta(s, (esercizio: 0, serie: 0), peso: '80', reps: '8'), (esercizio: 1, serie: 0));
    });

    test("ultima serie dell'ultimo esercizio: fine (null)", () {
      final s = _scheda([_es('Panca', 1)]);
      expect(TrainingMode.segnaFatta(s, (esercizio: 0, serie: 0), peso: '80', reps: '8'), isNull);
    });

    test('correggere una serie già fatta riporta alla prima mancante', () {
      final s = _scheda([_es('Panca', 3)]);
      s.esercizi[0].serieAttive[0].isCompletata = true;
      s.esercizi[0].serieAttive[1].isCompletata = true;
      expect(TrainingMode.segnaFatta(s, (esercizio: 0, serie: 0), peso: '85', reps: '6'), (esercizio: 0, serie: 2));
      expect(s.esercizi[0].serieAttive[0].peso, '85');
    });
  });

  group('valoriIniziali', () {
    test('peso già nella serie ha la precedenza', () {
      final v = TrainingMode.valoriIniziali(Serie(tipo: 'Working Set', peso: '90'), {'peso': '80', 'reps': '8'});
      expect(v, (peso: '90', reps: '8'));
    });

    test('altrimenti la volta scorsa', () {
      final v = TrainingMode.valoriIniziali(Serie(tipo: 'Working Set'), {'peso': '80', 'reps': '8'});
      expect(v, (peso: '80', reps: '8'));
    });

    test('senza volta scorsa: vuoti', () {
      expect(TrainingMode.valoriIniziali(Serie(tipo: 'Working Set'), null), (peso: '', reps: ''));
    });
  });

  group('recupero', () {
    test('dal campo recupero dell\'esercizio', () {
      final e = _es('Panca', 1, recupero: "2'");
      expect(TrainingMode.recupero(e, e.serieAttive.first), 120);
    });

    test('avvicinamento: niente recupero', () {
      final e = _es('Panca', 1, avvicinamento: 1);
      expect(TrainingMode.recupero(e, e.serieAttive.first), 0);
    });
  });
}
