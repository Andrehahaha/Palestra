import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/models/esercizio.dart';
import 'package:palestra/models/scheda.dart';
import 'package:palestra/models/serie.dart';
import 'package:palestra/screens/training_mode_screen.dart';

Esercizio _es(String nome, int serie) => Esercizio(
      nome: nome,
      avvicinamento: 0,
      workingSet: serie,
      ripetizioni: '8',
      recupero: '90',
      serieAttive: List.generate(serie, (_) => Serie(tipo: 'Working Set')),
    );

void main() {
  late Scheda scheda;
  late int modifiche;

  Future<void> apri(WidgetTester tester, {Map<String, String>? precedente}) async {
    scheda = Scheda(nome: 'Upper', livello: 'Base', id: 'sch_t', esercizi: [_es('Panca piana', 1), _es('Rematore', 1)]);
    modifiche = 0;
    await tester.pumpWidget(MaterialApp(
      home: TrainingModeScreen(
        scheda: scheda,
        precedente: (_, _) => precedente,
        onModifica: () => modifiche++,
      ),
    ));
  }

  testWidgets('precompila con la volta scorsa', (tester) async {
    await apri(tester, precedente: {'peso': '80', 'reps': '8'});
    expect(find.text('Panca piana'), findsOneWidget);
    expect(find.text('Esercizio 1 di 2'), findsOneWidget);
    expect(find.text('Dopo: Rematore'), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('training_peso'))) as TextField).controller!.text, '80');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('serie fatta: segna la serie, recupero nel bottone, esercizio dopo', (tester) async {
    await apri(tester);
    await tester.enterText(find.byKey(const ValueKey('training_peso')), '82.5');
    await tester.enterText(find.byKey(const ValueKey('training_reps')), '7');
    await tester.tap(find.text('Serie fatta'));
    await tester.pump();

    final serie = scheda.esercizi[0].serieAttive[0];
    expect(serie.isCompletata, isTrue);
    expect(serie.peso, '82.5');
    expect(serie.ripetizioniFatte, '7');
    expect(modifiche, 1);
    expect(find.text('Rematore'), findsOneWidget);
    expect(find.text('Recupero 1:30'), findsOneWidget);

    // Tocco durante il recupero: salta.
    await tester.tap(find.text('Recupero 1:30'));
    await tester.pump();
    expect(find.text('Serie fatta'), findsOneWidget);

    await tester.tap(find.text('Serie fatta'));
    await tester.pump();
    expect(find.text('Allenamento finito'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('correggere una serie fatta durante il recupero: niente recupero nuovo', (tester) async {
    scheda = Scheda(nome: 'Upper', livello: 'Base', id: 'sch_t', esercizi: [_es('Panca piana', 2)]);
    await tester.pumpWidget(MaterialApp(
      home: TrainingModeScreen(scheda: scheda, precedente: (_, _) => null, onModifica: () {}),
    ));
    await tester.enterText(find.byKey(const ValueKey('training_peso')), '80');
    await tester.tap(find.text('Serie fatta'));
    await tester.pump();
    expect(find.text('Recupero 1:30'), findsOneWidget);

    await tester.tap(find.textContaining('80 kg'));
    await tester.pump();
    expect((tester.widget(find.byKey(const ValueKey('training_peso'))) as TextField).controller!.text, '80');
    await tester.enterText(find.byKey(const ValueKey('training_peso')), '85');
    await tester.tap(find.text('Serie fatta'));
    await tester.pump();
    expect(scheda.esercizi[0].serieAttive[0].peso, '85');
    expect(scheda.esercizi[0].serieAttive[1].isCompletata, isFalse);
    expect(find.textContaining('Recupero'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
