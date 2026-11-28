import 'package:shared_preferences/shared_preferences.dart';

/// I dati salvati sul telefono appartengono a un solo account.
abstract final class ProprietarioDati {
  static const String _kUid = 'dati_locali_uid';

  /// Segna [uid] come proprietario dei dati locali. Se erano di un altro
  /// account li scarta tutti e restituisce `true`. Al primo avvio (nessun
  /// proprietario segnato) i dati restano.
  static Future<bool> preparaPer(String uid, SharedPreferences prefs) async {
    final precedente = prefs.getString(_kUid);
    final scarta = precedente != null && precedente != uid;
    if (scarta) await prefs.clear();
    await prefs.setString(_kUid, uid);
    return scarta;
  }
}
