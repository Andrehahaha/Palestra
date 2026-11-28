import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/allenamento.dart';
import '../models/regola_progressione.dart';
import '../models/scheda.dart';
import 'archivio_atleta.dart';
import 'bozza_workout.dart';
import 'carichi.dart';
import 'programma_settimane.dart';

/// Risultato di [SettimaneScheda.avanti].
sealed class PassoAvanti {
  const PassoAvanti();
}

/// La settimana dopo è già sulla scheda (era salvata o è nel programma).
class SettimanaMostrata extends PassoAvanti {
  const SettimanaMostrata({this.dalProgramma = false});

  /// `true` se è appena stata presa dal programma (non da una salvata).
  final bool dalProgramma;
}

/// La settimana dopo va costruita con la schermata della progressione;
/// poi [SettimaneScheda.confermaProgressione].
class ServeProgressione extends PassoAvanti {
  const ServeProgressione(this.settimana, this.regole);
  final int settimana;
  final Map<int, RegolaProgressione> regole;
}

/// Le settimane di una scheda aperta: quale mostrare, settimane salvate,
/// bozza dell'allenamento in corso e valori della volta scorsa.
/// Lavora sulla [scheda] che riceve (la modifica sul posto).
class SettimaneScheda {
  SettimaneScheda(
    this.scheda, {
    ArchivioAtleta? archivio,
    List<Allenamento> storico = const [],
    Duration ritardo = const Duration(milliseconds: 500),
  })  : _archivio = archivio ?? ArchivioAtleta.instance,
        _storico = storico,
        _ritardo = ritardo;

  final Scheda scheda;
  final ArchivioAtleta _archivio;
  final List<Allenamento> _storico;
  final Duration _ritardo;

  /// Preferenze di vista, salvate nella bozza.
  bool compatta = false;
  bool soloIncomplete = false;

  final Map<int, Map<String, dynamic>> _snapshot = {};
  Timer? _timer;
  bool _terminato = false;
  List<Allenamento>? _storicoOrdinato;

  /// Settimane salvate, in ordine (compresa quella mostrata).
  List<int> get settimane {
    _fotografa();
    return _snapshot.keys.toList()..sort();
  }

  String get _chiaveLegacy => Carichi.normalizza(scheda.nome).replaceAll(' ', '_');

  /// Carica settimane salvate e bozza e mette sulla scheda la settimana da mostrare.
  Future<void> apri() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _archivio.carica();
      final store = _archivio.weekHistory;
      dynamic perScheda = store[scheda.id];
      final legacy = perScheda == null;
      perScheda ??= store[_chiaveLegacy];
      if (perScheda is Map) {
        _snapshot.clear();
        _aggiungiSnapshot(perScheda);
        if (legacy) {
          store[scheda.id] = _snapshotJson();
          store.remove(_chiaveLegacy);
          await _archivio.salvaWeekHistory();
        }
      }

      final bozzaJson = await BozzaWorkout.leggi(prefs, id: scheda.id, nome: scheda.nome);
      final decoded = bozzaJson == null ? null : jsonDecode(bozzaJson);
      if (decoded is Map<String, dynamic>) {
        final ui = decoded['ui'];
        if (ui is Map) {
          compatta = ui['compactMode'] == true;
          soloIncomplete = ui['showOnlyIncomplete'] == true;
        }
        final history = decoded['weekHistory'];
        if (history is Map) _aggiungiSnapshot(history);
        final schedaMap = decoded['scheda'];
        if (schedaMap is Map) {
          _copiaSuScheda(Scheda.fromJson(Map<String, dynamic>.from(schedaMap)));
        }
      }

      if (_snapshot.isNotEmpty) {
        final ultima = _snapshot.keys.reduce(max);
        if (decoded is! Map || ultima > scheda.settimanaCorrente) _ripristina(ultima);
      }
      _fotografa();
    } catch (e) {
      debugPrint('SettimaneScheda.apri: $e');
    }
  }

  /// Passa alla settimana dopo: salvata, dal programma, o da costruire.
  Future<PassoAvanti> avanti() async {
    _fotografa();
    final target = scheda.settimanaCorrente + 1;
    if (_ripristina(target)) {
      modificata();
      return const SettimanaMostrata();
    }

    final settimaneAtleta = {
      for (final e in _snapshot.entries) e.key: Scheda.fromJson(Map<String, dynamic>.from(e.value)).esercizi,
    };
    final passo = ProgrammaSettimane.decidi(
      scheda,
      target,
      haSnapshotAtleta: false,
      ultimaSettimanaNormale: ProgrammaSettimane.ultimaSettimanaNormale(
        scheda,
        settimaneAtleta,
        corrente: scheda.settimanaCorrente,
        attuale: scheda.esercizi,
      ),
    );
    if (kDebugMode) {
      debugPrint('[WEEK] passo=${passo.runtimeType} id=${scheda.id} target=$target');
    }
    if (passo is UsaProgramma) {
      // Le regole di progressione restano sugli esercizi con lo stesso nome.
      final regole = {for (final e in scheda.esercizi) e.nome: e.progressione};
      for (final e in passo.esercizi) {
        e.progressione ??= regole[e.nome];
      }
      scheda.esercizi = passo.esercizi;
      scheda.settimanaCorrente = target;
      _fotografa();
      modificata();
      return const SettimanaMostrata(dalProgramma: true);
    }
    return ServeProgressione(
      target,
      passo is ProgressioneGuidata ? passo.regole : const <int, RegolaProgressione>{},
    );
  }

  /// Dopo la schermata della progressione confermata per [settimana].
  void confermaProgressione(int settimana) {
    if (scheda.settimanaCorrente < settimana) scheda.settimanaCorrente = settimana;
    // Anche qui le tecniche della settimana vengono dal piano (es. LP dalla W2).
    scheda.esercizi = ProgrammaSettimane.conTecnicheDelPiano(scheda, settimana, scheda.esercizi);
    _fotografa();
    modificata();
  }

  /// Torna alla settimana prima, se salvata. `false` a W1 o senza dati.
  bool indietro() {
    if (scheda.settimanaCorrente <= 1) return false;
    _fotografa();
    if (!_ripristina(scheda.settimanaCorrente - 1)) return false;
    modificata();
    return true;
  }

  /// Elimina una settimana salvata (anche nel cloud). Se era quella
  /// mostrata si torna alla precedente salvata.
  Future<void> elimina(int settimana) async {
    _fotografa();
    if (!_snapshot.containsKey(settimana)) return;
    _snapshot.remove(settimana);
    if (_snapshot.isEmpty) {
      scheda.settimanaCorrente = 1;
      _fotografa();
    } else if (scheda.settimanaCorrente == settimana) {
      final ordinate = _snapshot.keys.toList()..sort();
      final prima = ordinate.where((k) => k < settimana).toList();
      _ripristina(prima.isNotEmpty ? prima.last : ordinate.first);
    }
    await salva();
    await _archivio.salvaWeekHistory(cloud: true);
  }

  /// La scheda è cambiata: salva tra poco.
  void modificata() {
    if (_terminato) return;
    _timer?.cancel();
    _timer = Timer(_ritardo, salva);
  }

  /// Salva subito settimane e bozza.
  Future<void> salva() async {
    if (_terminato) return;
    try {
      _fotografa();
      final prefs = await SharedPreferences.getInstance();
      _archivio.weekHistory[scheda.id] = _snapshotJson();
      await _archivio.salvaWeekHistory();
      // termina può essere arrivato mentre questo salvataggio era in corso.
      if (_terminato) return;
      await BozzaWorkout.salva(
        prefs,
        id: scheda.id,
        json: jsonEncode({
          'scheda': scheda.toJson(),
          'weekHistory': _snapshotJson(),
          'ui': {'compactMode': compatta, 'showOnlyIncomplete': soloIncomplete},
          'savedAt': DateTime.now().toIso8601String(),
        }),
      );
    } catch (e) {
      debugPrint('SettimaneScheda.salva: $e');
    }
  }

  /// Allenamento finito: la settimana resta nello storico, la bozza si
  /// cancella e da qui in poi nulla viene più salvato.
  Future<void> termina() async {
    _timer?.cancel();
    await salva();
    _terminato = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await BozzaWorkout.elimina(prefs, id: scheda.id, nome: scheda.nome);
    } catch (e) {
      debugPrint('SettimaneScheda.termina: $e');
    }
  }

  /// La schermata si chiude: salva quello che c'è.
  Future<void> chiudi() async {
    _timer?.cancel();
    await salva();
  }

  /// Peso, ripetizioni e RPE della stessa serie l'ultima volta che
  /// l'esercizio è stato fatto; `null` se non c'è.
  Map<String, String>? precedente(String esercizio, int serie) {
    final target = Carichi.traduci(esercizio).toLowerCase().trim();
    final ordinato = _storicoOrdinato ??= List<Allenamento>.from(_storico)..sort((a, b) => b.data.compareTo(a.data));
    for (final allenamento in ordinato) {
      for (final es in allenamento.scheda.esercizi) {
        if (Carichi.traduci(es.nome).toLowerCase().trim() != target || es.serieAttive.length <= serie) continue;
        final s = es.serieAttive[serie];
        if (s.peso.isNotEmpty || s.ripetizioniFatte.isNotEmpty) {
          return {'peso': s.peso, 'reps': s.ripetizioniFatte, 'rpe': s.rpe};
        }
      }
    }
    return null;
  }

  void _aggiungiSnapshot(Map raw) {
    for (final entry in raw.entries) {
      final k = int.tryParse(entry.key.toString());
      final v = entry.value;
      if (k != null && v is Map) _snapshot[k] = Map<String, dynamic>.from(v);
    }
  }

  Map<String, dynamic> _snapshotJson() => _snapshot.map((k, v) => MapEntry(k.toString(), v));

  void _fotografa() => _snapshot[scheda.settimanaCorrente] = Map<String, dynamic>.from(scheda.toJson());

  bool _ripristina(int settimana) {
    final raw = _snapshot[settimana];
    if (raw == null) return false;
    final s = Scheda.fromJson(Map<String, dynamic>.from(raw));
    // Uno snapshot con la settimana sbagliata prende quella della sua chiave.
    s.settimanaCorrente = settimana;
    _copiaSuScheda(s);
    return true;
  }

  void _copiaSuScheda(Scheda s) {
    scheda.nome = s.nome;
    scheda.livello = s.livello;
    scheda.categoria = s.categoria;
    scheda.continuativa = s.continuativa;
    scheda.settimanaCorrente = s.settimanaCorrente;
    scheda.esercizi = s.esercizi;
  }
}
