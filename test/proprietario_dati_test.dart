import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/services/proprietario_dati.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test("primo avvio: tiene i dati e segna l'uid", () async {
    SharedPreferences.setMockInitialValues({'schede_salvate': '[]'});
    final p = await SharedPreferences.getInstance();
    expect(await ProprietarioDati.preparaPer('A', p), isFalse);
    expect(p.getString('schede_salvate'), '[]');
    expect(p.getString('dati_locali_uid'), 'A');
  });

  test('stesso account: niente cambia', () async {
    SharedPreferences.setMockInitialValues({'dati_locali_uid': 'A', 'schede_salvate': '[1]'});
    final p = await SharedPreferences.getInstance();
    expect(await ProprietarioDati.preparaPer('A', p), isFalse);
    expect(p.getString('schede_salvate'), '[1]');
    expect(p.getString('dati_locali_uid'), 'A');
  });

  test('altro account: scarta tutto e segna il nuovo uid', () async {
    SharedPreferences.setMockInitialValues({
      'dati_locali_uid': 'A',
      'schede_salvate': '[1]',
      'libreria_coach_v1': '[2]',
      'workout_bozza_id:sch_1': '{}',
      'esercizi_custom_db_v2': '[]',
    });
    final p = await SharedPreferences.getInstance();
    expect(await ProprietarioDati.preparaPer('B', p), isTrue);
    expect(p.getKeys(), {'dati_locali_uid'});
    expect(p.getString('dati_locali_uid'), 'B');
  });
}
