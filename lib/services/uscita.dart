import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'archivio_atleta.dart';

/// Uscita dall'account: prima un tentativo di salvare nel cloud.
abstract final class Uscita {
  static Future<void> esci() async {
    final archivio = ArchivioAtleta.instance;
    if (archivio.caricato) {
      try {
        await archivio.salva().timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('Uscita: salvataggio cloud non riuscito ($e)');
      }
    }
    await FirebaseAuth.instance.signOut();
  }
}
