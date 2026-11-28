import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Bozza dell'allenamento in corso, una per scheda (per id).
/// Le bozze vecchie erano salvate per nome: si leggono solo se sono della
/// stessa scheda, e passano alla chiave nuova.
abstract final class BozzaWorkout {
  static String _chiave(String id) => 'workout_bozza_id:$id';
  static String _chiaveVecchia(String nome) => 'workout_bozza_$nome';

  static Future<String?> leggi(SharedPreferences prefs, {required String id, required String nome}) async {
    final attuale = prefs.getString(_chiave(id));
    if (attuale != null) return attuale;

    final vecchia = prefs.getString(_chiaveVecchia(nome));
    if (vecchia == null || _idDi(vecchia) != id) return null;
    await prefs.setString(_chiave(id), vecchia);
    await prefs.remove(_chiaveVecchia(nome));
    return vecchia;
  }

  static Future<void> salva(SharedPreferences prefs, {required String id, required String json}) =>
      prefs.setString(_chiave(id), json);

  static Future<void> elimina(SharedPreferences prefs, {required String id, required String nome}) async {
    await prefs.remove(_chiave(id));
    if (_idDi(prefs.getString(_chiaveVecchia(nome))) == id) await prefs.remove(_chiaveVecchia(nome));
  }

  static String? _idDi(String? json) {
    if (json == null) return null;
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map) return null;
      final scheda = decoded['scheda'];
      return scheda is Map ? scheda['id']?.toString() : null;
    } catch (_) {
      return null;
    }
  }
}
