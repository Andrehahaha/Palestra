import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/models/scheda.dart';

void main() {
  final json = {'nome': 'Upper', 'livello': 'Intermedio', 'esercizi': <dynamic>[]};

  test('una scheda arrivata da fuori ha sempre un id nuovo', () {
    final a = Scheda.arrivata(json);
    final b = Scheda.arrivata({...json, 'id': 'id_del_coach'});
    expect(a.id, isNot(startsWith('legacy_')));
    expect(a.id, isNot(b.id));
    expect(b.id, isNot('id_del_coach'));
    expect(Scheda.arrivata(json).id, isNot(a.id));
  });

  test('una scheda salvata tiene il suo id', () {
    expect(Scheda.fromJson({...json, 'id': 'sch_1'}).id, 'sch_1');
  });
}
