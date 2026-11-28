/// Lettura del recupero scritto nella scheda.
abstract final class Recupero {
  static const _predefinito = 90;

  /// Secondi di recupero: `90''`, `90` e `90s` sono secondi; `2'` e `2 min`
  /// minuti; `1'30''` minuti e secondi. Un intervallo (`3-4'`) vale il
  /// valore più basso. Vuoto o illeggibile: 90.
  static int secondi(String recupero) {
    final t = recupero.trim().toLowerCase().replaceAll('’', "'").replaceAll('"', "''");
    final misto = RegExp(r"^(\d+)\s*'\s*(\d+)\s*''$").firstMatch(t);
    if (misto != null) return int.parse(misto.group(1)!) * 60 + int.parse(misto.group(2)!);

    final m = RegExp(r"^(\d+)(?:\s*-\s*\d+)?\s*(''|'|min[a-z]*|s|sec[a-z]*)?$").firstMatch(t);
    if (m == null) return _predefinito;
    final valore = int.parse(m.group(1)!);
    final unita = m.group(2);
    final minuti = unita == "'" || (unita?.startsWith('min') ?? false);
    final s = minuti ? valore * 60 : valore;
    return s > 0 ? s : _predefinito;
  }

  /// Come mostrarlo: un numero solo diventa "90s", il resto resta come scritto.
  static String etichetta(String recupero) {
    final t = recupero.trim();
    return RegExp(r'^\d+$').hasMatch(t) ? '${t}s' : t;
  }
}
