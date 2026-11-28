import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/services/bozza_workout.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _bozza(String id) => jsonEncode({'scheda': {'id': id, 'nome': 'Upper'}});

void main() {
  test('legge la bozza per id', () async {
    SharedPreferences.setMockInitialValues({'workout_bozza_id:sch_1': _bozza('sch_1')});
    final prefs = await SharedPreferences.getInstance();
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_1', nome: 'Upper'), _bozza('sch_1'));
  });

  test('vecchia bozza per nome: presa solo se è della stessa scheda, e spostata', () async {
    SharedPreferences.setMockInitialValues({'workout_bozza_Upper': _bozza('sch_1')});
    final prefs = await SharedPreferences.getInstance();
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_2', nome: 'Upper'), isNull);
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_1', nome: 'Upper'), _bozza('sch_1'));
    expect(prefs.getString('workout_bozza_Upper'), isNull);
    expect(prefs.getString('workout_bozza_id:sch_1'), _bozza('sch_1'));
  });

  test('due schede con lo stesso nome non si pestano', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await BozzaWorkout.salva(prefs, id: 'sch_1', json: _bozza('sch_1'));
    await BozzaWorkout.salva(prefs, id: 'sch_2', json: _bozza('sch_2'));
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_1', nome: 'Upper'), _bozza('sch_1'));
    await BozzaWorkout.elimina(prefs, id: 'sch_1', nome: 'Upper');
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_1', nome: 'Upper'), isNull);
    expect(await BozzaWorkout.leggi(prefs, id: 'sch_2', nome: 'Upper'), _bozza('sch_2'));
  });
}
