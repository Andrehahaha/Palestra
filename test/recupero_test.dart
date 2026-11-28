import 'package:flutter_test/flutter_test.dart';
import 'package:palestra/services/recupero.dart';

void main() {
  test('secondi', () {
    expect(Recupero.secondi("90''"), 90);
    expect(Recupero.secondi('90"'), 90);
    expect(Recupero.secondi('90'), 90);
    expect(Recupero.secondi('90s'), 90);
    expect(Recupero.secondi("2'"), 120);
    expect(Recupero.secondi('2 min'), 120);
    expect(Recupero.secondi("1'30''"), 90);
    expect(Recupero.secondi("3-4'"), 180);
    expect(Recupero.secondi("2-3'"), 120);
    expect(Recupero.secondi("3-5'"), 180);
    expect(Recupero.secondi('60-90'), 60);
    expect(Recupero.secondi(''), 90);
    expect(Recupero.secondi('a piacere'), 90);
  });

  test('etichetta', () {
    expect(Recupero.etichetta('90'), '90s');
    expect(Recupero.etichetta("3-4'"), "3-4'");
  });
}
