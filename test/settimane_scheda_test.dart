import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/models/allenamento.dart';
import 'package:palestra/models/esercizio.dart';
import 'package:palestra/models/scheda.dart';
import 'package:palestra/models/serie.dart';
import 'package:palestra/services/archivio_atleta.dart';
import 'package:palestra/services/carichi.dart';
import 'package:palestra/services/settimane_scheda.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _CloudMuto implements ArchivioCloud {
  int scritture = 0;
  @override
  Future<StatoCloud?> leggi() async => null;
  @override
  Future<void> scriviAppState(Map<String, dynamic> appState) async => scritture++;
  @override
  Future<void> scriviPersonalRecords(Map<String, double> pr) async {}
}

Esercizio _es(String nome, int serie, {String peso = '', String reps = '', bool fatte = false}) => Esercizio(
      nome: nome,
      avvicinamento: 0,
      workingSet: serie,
      ripetizioni: '8',
      recupero: '90',
      serieAttive: List.generate(
          serie, (_) => Serie(tipo: 'Working Set', peso: peso, ripetizioniFatte: reps, isCompletata: fatte)),
    );

Scheda _scheda({int settimana = 1, Map<int, List<Esercizio>>? programma}) => Scheda(
      nome: 'Upper Lunedi',
      livello: 'Base',
      id: 'sch_t',
      esercizi: [_es('Panca piana', 3)],
      settimanaCorrente: settimana,
      programma: programma,
    );

Map<String, dynamic> _snap(int settimana, int serie, {String peso = ''}) =>
    (_scheda(settimana: settimana)..esercizi = [_es('Panca piana', serie, peso: peso)]).toJson();

Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

void main() {
  late ArchivioAtleta archivio;
  late _CloudMuto cloud;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    cloud = _CloudMuto();
    archivio = ArchivioAtleta(cloud: cloud);
  });

  SettimaneScheda modulo(Scheda s, {List<Allenamento> storico = const []}) =>
      SettimaneScheda(s, archivio: archivio, storico: storico, ritardo: Duration.zero);

  group('apri', () {
    test('senza dati: la scheda resta e la settimana corrente è salvata', () async {
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      expect(s.settimanaCorrente, 1);
      expect(m.settimane, [1]);
    });

    test('con bozza: ripristina scheda e preferenze di vista', () async {
      final bozza = _scheda(settimana: 2)..esercizi = [_es('Panca piana', 4, peso: '80')];
      SharedPreferences.setMockInitialValues({
        'workout_bozza_id:sch_t': jsonEncode({
          'scheda': bozza.toJson(),
          'weekHistory': {'1': _snap(1, 3)},
          'ui': {'compactMode': true, 'showOnlyIncomplete': true},
        }),
      });
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      expect(s.settimanaCorrente, 2);
      expect(s.esercizi.single.serieAttive.first.peso, '80');
      expect(m.compatta, isTrue);
      expect(m.soloIncomplete, isTrue);
      expect(m.settimane, [1, 2]);
    });

    test('bozza più vecchia dello storico settimane: vince la più recente', () async {
      SharedPreferences.setMockInitialValues({
        'week_history_store_v1': jsonEncode({
          'sch_t': {'1': _snap(1, 3), '3': _snap(3, 5)},
        }),
        'workout_bozza_id:sch_t': jsonEncode({'scheda': _snap(2, 4)}),
      });
      final s = _scheda();
      await modulo(s).apri();
      expect(s.settimanaCorrente, 3);
      expect(s.esercizi.single.workingSet, 5);
    });

    test("chiave vecchia per nome: migrata all'id", () async {
      final legacy = Carichi.normalizza('Upper Lunedi').replaceAll(' ', '_');
      SharedPreferences.setMockInitialValues({
        'week_history_store_v1': jsonEncode({
          legacy: {'2': _snap(2, 4)},
        }),
      });
      final s = _scheda();
      await modulo(s).apri();
      expect(s.settimanaCorrente, 2);
      expect(archivio.weekHistory.containsKey(legacy), isFalse);
      expect((archivio.weekHistory['sch_t'] as Map).keys, contains('2'));
    });
  });

  group('avanti e indietro', () {
    test('settimana già salvata: la ripristina', () async {
      SharedPreferences.setMockInitialValues({
        'week_history_store_v1': jsonEncode({
          'sch_t': {'1': _snap(1, 3), '2': _snap(2, 4, peso: '70')},
        }),
      });
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      expect(m.indietro(), isTrue);
      expect(s.settimanaCorrente, 1);
      expect(await m.avanti(), isA<SettimanaMostrata>());
      expect(s.settimanaCorrente, 2);
      expect(s.esercizi.single.serieAttive.first.peso, '70');
    });

    test('settimana nel programma: la applica', () async {
      final s = _scheda(programma: {
        1: [_es('Panca piana', 3)],
        2: [_es('Panca piana', 4)],
      });
      final m = modulo(s);
      await m.apri();
      expect(await m.avanti(), isA<SettimanaMostrata>());
      expect(s.settimanaCorrente, 2);
      expect(s.esercizi.single.workingSet, 4);
      expect(m.settimane, [1, 2]);
    });

    test('senza programma: serve la progressione e la scheda non cambia', () async {
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      final passo = await m.avanti();
      expect(passo, isA<ServeProgressione>());
      expect((passo as ServeProgressione).settimana, 2);
      expect(s.settimanaCorrente, 1);
    });

    test('confermaProgressione porta alla settimana e la salva', () async {
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      await m.avanti();
      m.confermaProgressione(2);
      expect(s.settimanaCorrente, 2);
      expect(m.settimane, [1, 2]);
    });

    test('indietro a W1 o senza settimana salvata: false', () async {
      final s = _scheda();
      final m = modulo(s);
      await m.apri();
      expect(m.indietro(), isFalse);
      s.settimanaCorrente = 3;
      expect(m.indietro(), isFalse);
      expect(s.settimanaCorrente, 3);
    });
  });

  test('elimina la settimana corrente: torna alla precedente salvata', () async {
    SharedPreferences.setMockInitialValues({
      'week_history_store_v1': jsonEncode({
        'sch_t': {'1': _snap(1, 3), '2': _snap(2, 4)},
      }),
    });
    final s = _scheda();
    final m = modulo(s);
    await m.apri();
    expect(s.settimanaCorrente, 2);
    await m.elimina(2);
    expect(s.settimanaCorrente, 1);
    expect(m.settimane, [1]);
    expect((archivio.weekHistory['sch_t'] as Map).keys, ['1']);
    expect(cloud.scritture, greaterThan(0));
  });

  test('modificata salva la bozza dopo il ritardo', () async {
    final s = _scheda();
    final m = modulo(s);
    await m.apri();
    s.esercizi.single.serieAttive.first.peso = '100';
    m.modificata();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final bozza = (await _prefs()).getString('workout_bozza_id:sch_t');
    expect(bozza, contains('100'));
  });

  test('dopo termina nulla riscrive la bozza', () async {
    final s = _scheda();
    final m = modulo(s);
    await m.apri();
    await m.salva();
    expect((await _prefs()).getString('workout_bozza_id:sch_t'), isNotNull);
    await m.termina();
    m.modificata();
    await m.chiudi();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect((await _prefs()).getString('workout_bozza_id:sch_t'), isNull);
    expect((archivio.weekHistory['sch_t'] as Map).keys, ['1']);
  });

  test('salvataggio già partito quando arriva termina: la bozza resta cancellata', () async {
    final s = _scheda();
    final m = modulo(s);
    await m.apri();
    final inCorso = m.salva();
    await m.termina();
    await inCorso;
    expect((await _prefs()).getString('workout_bozza_id:sch_t'), isNull);
  });

  test('precedente: valori della sessione più recente', () async {
    Allenamento sessione(DateTime d, String peso) => Allenamento(
          data: d,
          scheda: _scheda()..esercizi = [_es('Panca piana', 3, peso: peso, reps: '8', fatte: true)],
        );
    final m = modulo(_scheda(), storico: [
      sessione(DateTime(2026, 1, 1), '60'),
      sessione(DateTime(2026, 1, 8), '70'),
    ]);
    expect(m.precedente('Panca piana', 0), {'peso': '70', 'reps': '8', 'rpe': ''});
    expect(m.precedente('Panca piana', 5), isNull);
    expect(m.precedente('Squat', 0), isNull);
  });
}
