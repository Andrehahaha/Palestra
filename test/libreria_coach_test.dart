import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/models/scheda.dart';
import 'package:palestra/services/libreria_coach.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cloud in memoria: id documento -> dati.
class _CloudFinto implements LibreriaCoachCloud {
  _CloudFinto([Map<String, Map<String, dynamic>>? iniziali]) : docs = iniziali ?? {};

  final Map<String, Map<String, dynamic>> docs;
  bool offline = false;
  bool appeso = false;
  int eliminaFallite = 0;

  @override
  Future<List<DocumentoLibreria>> leggiTutte() async {
    if (offline) throw Exception('offline');
    return [
      for (final e in docs.entries)
        (id: e.key, dati: jsonDecode(jsonEncode(e.value)) as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> scrivi(String id, Map<String, dynamic> dati) async {
    if (appeso) return Completer<void>().future;
    if (offline) throw Exception('offline');
    docs[id] = jsonDecode(jsonEncode(dati)) as Map<String, dynamic>;
  }

  @override
  Future<void> elimina(String id) async {
    if (appeso) return Completer<void>().future;
    if (offline) throw Exception('offline');
    if (eliminaFallite > 0) {
      eliminaFallite--;
      throw Exception('rete caduta');
    }
    docs.remove(id);
  }
}

Scheda _scheda(String nome, {String? id}) =>
    Scheda(nome: nome, livello: 'Base', id: id ?? Scheda.nuovoId(), esercizi: []);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test("salva scrive in locale e nel cloud sotto l'id", () async {
    final cloud = _CloudFinto();
    final lib = LibreriaCoach(cloud: cloud);
    final s = _scheda('Upper', id: 'sch_1');
    await lib.salva(s);
    expect(cloud.docs.keys, ['sch_1']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('libreria_coach_v1'), contains('Upper'));

    await lib.salva(Scheda(nome: 'Upper 2', livello: 'Base', id: 'sch_1', esercizi: []));
    expect(cloud.docs.keys, ['sch_1']);
    expect(cloud.docs['sch_1']!['nome'], 'Upper 2');
    expect(lib.schede.single.nome, 'Upper 2');
  });

  test('due schede con lo stesso nome restano due documenti', () async {
    final cloud = _CloudFinto();
    final lib = LibreriaCoach(cloud: cloud);
    await lib.salva(_scheda('Upper'));
    await lib.salva(_scheda('Upper'));
    expect(cloud.docs, hasLength(2));
    expect(lib.schede, hasLength(2));
  });

  test('elimina toglie da locale e cloud', () async {
    final cloud = _CloudFinto();
    final lib = LibreriaCoach(cloud: cloud);
    final s = _scheda('Upper');
    await lib.salva(s);
    await lib.elimina(s);
    expect(cloud.docs, isEmpty);
    expect(lib.schede, isEmpty);
    final riletta = LibreriaCoach(cloud: cloud);
    await riletta.carica();
    expect(riletta.schede, isEmpty);
  });

  test('cloud offline: salva ed elimina restano in locale senza eccezioni', () async {
    final cloud = _CloudFinto()..offline = true;
    final lib = LibreriaCoach(cloud: cloud);
    final a = _scheda('A');
    final b = _scheda('B');
    await lib.salva(a);
    await lib.salva(b);
    await lib.elimina(a);
    final riletta = LibreriaCoach(cloud: cloud);
    await riletta.carica();
    expect(riletta.schede.map((s) => s.nome), ['B']);
  });

  test('sincronizza migra i documenti per nome', () async {
    final cloud = _CloudFinto({
      'Upper': {'nome': 'Upper', 'livello': 'Base', 'esercizi': []},
    });
    final lib = LibreriaCoach(cloud: cloud);
    await lib.sincronizza();
    expect(cloud.docs, hasLength(1));
    expect(cloud.docs.keys.single, lib.schede.single.id);
    expect(cloud.docs.containsKey('Upper'), isFalse);

    await lib.sincronizza();
    expect(cloud.docs, hasLength(1));
    expect(lib.schede, hasLength(1));
  });

  test('sincronizza invia le schede locali e scarica le altre', () async {
    final cloud = _CloudFinto({'sch_c': _scheda('Cloud', id: 'sch_c').toJson()});
    final lib = LibreriaCoach(cloud: cloud..offline = true);
    await lib.salva(_scheda('Locale', id: 'sch_l'));
    cloud.offline = false;
    await lib.sincronizza();
    expect(cloud.docs.keys.toSet(), {'sch_c', 'sch_l'});
    expect(lib.schede.map((s) => s.nome).toSet(), {'Cloud', 'Locale'});
  });

  test('sincronizza offline lancia', () async {
    final lib = LibreriaCoach(cloud: _CloudFinto()..offline = true);
    expect(lib.sincronizza(), throwsException);
  });

  test('carica ignora schede_salvate', () async {
    SharedPreferences.setMockInitialValues({'schede_salvate': '[{"nome":"Mia"}]'});
    final lib = LibreriaCoach(cloud: _CloudFinto());
    await lib.carica();
    expect(lib.schede, isEmpty);
  });

  test('reimposta svuota la memoria', () async {
    final lib = LibreriaCoach(cloud: _CloudFinto());
    await lib.salva(_scheda('A'));
    lib.reimposta();
    expect(lib.schede, isEmpty);
  });

  test('cloud che non risponde (cache offline): salva ed elimina finiscono subito', () async {
    final lib = LibreriaCoach(cloud: _CloudFinto()..appeso = true);
    final s = _scheda('A');
    await lib.salva(s).timeout(const Duration(seconds: 1));
    expect(lib.schede, hasLength(1));
    await lib.elimina(s).timeout(const Duration(seconds: 1));
    expect(lib.schede, isEmpty);
  });

  test('sincronizza tiene una sola scheda per id (vecchio rinomina per nome)', () async {
    final cloud = _CloudFinto({
      'Upper': {'id': 'X', 'nome': 'Upper', 'livello': 'Base', 'esercizi': []},
      'Upper B': {'id': 'X', 'nome': 'Upper B', 'livello': 'Base', 'esercizi': []},
    });
    final lib = LibreriaCoach(cloud: cloud);
    await lib.sincronizza();
    expect(lib.schede, hasLength(1));
    expect(cloud.docs.keys, ['X']);
  });

  test('migrazione interrotta: la sincronizzazione dopo non crea copie', () async {
    final cloud = _CloudFinto({
      'Upper': {'nome': 'Upper', 'livello': 'Base', 'esercizi': []},
    })..eliminaFallite = 1;
    final lib = LibreriaCoach(cloud: cloud);
    await expectLater(lib.sincronizza(), throwsException);
    await lib.sincronizza();
    expect(cloud.docs, hasLength(1));
    expect(lib.schede, hasLength(1));
  });
}
