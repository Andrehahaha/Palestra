import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../models/esercizio.dart';
import '../models/scheda.dart';
import '../models/serie.dart';
import '../services/recupero.dart';
import '../services/training_mode.dart';

/// Allenamento un esercizio alla volta, sulla stessa [scheda] della lista.
/// Ogni modifica chiama [onModifica] (la schermata della scheda salva la bozza).
class TrainingModeScreen extends StatefulWidget {
  const TrainingModeScreen({
    super.key,
    required this.scheda,
    required this.precedente,
    required this.onModifica,
  });

  final Scheda scheda;

  /// Valori della volta scorsa per esercizio e indice della serie.
  final Map<String, String>? Function(String esercizio, int serie) precedente;
  final VoidCallback onModifica;

  @override
  State<TrainingModeScreen> createState() => _TrainingModeScreenState();
}

class _TrainingModeScreenState extends State<TrainingModeScreen> {
  final _peso = TextEditingController();
  final _reps = TextEditingController();
  Posizione? _pos;
  DateTime? _fineRecupero;
  int _restanti = 0;
  Timer? _ticker;

  Scheda get _scheda => widget.scheda;

  @override
  void initState() {
    super.initState();
    _apri(TrainingMode.prossima(_scheda));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _peso.dispose();
    _reps.dispose();
    super.dispose();
  }

  void _apri(Posizione? p) {
    _pos = p;
    if (p == null) return;
    final es = _scheda.esercizi[p.esercizio];
    final serie = es.serieAttive[p.serie];
    // Una serie già fatta si corregge partendo dai suoi valori.
    final v = TrainingMode.valoriIniziali(serie, serie.isCompletata ? null : widget.precedente(es.nome, p.serie));
    _peso.text = v.peso;
    _reps.text = v.reps;
  }

  void _serieFatta() {
    final p = _pos;
    if (p == null) return;
    final es = _scheda.esercizi[p.esercizio];
    final correzione = es.serieAttive[p.serie].isCompletata;
    final secondi = correzione ? 0 : TrainingMode.recupero(es, es.serieAttive[p.serie]);
    final dopo = TrainingMode.segnaFatta(_scheda, p, peso: _peso.text.trim(), reps: _reps.text.trim());
    widget.onModifica();
    _vibra(50);
    setState(() {
      _apri(dopo);
      if (secondi > 0 && dopo != null) _avviaRecupero(secondi);
    });
  }

  void _avviaRecupero(int secondi) {
    _fineRecupero = DateTime.now().add(Duration(seconds: secondi));
    _restanti = secondi;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _aggiornaRecupero());
  }

  void _aggiornaRecupero() {
    final fine = _fineRecupero;
    if (fine == null || !mounted) return;
    final s = fine.difference(DateTime.now()).inSeconds;
    if (s > 0) {
      setState(() => _restanti = s);
      return;
    }
    _fermaRecupero();
    _sveglia();
  }

  void _fermaRecupero() {
    _ticker?.cancel();
    _ticker = null;
    setState(() => _fineRecupero = null);
  }

  /// Fine recupero: suono e vibrazione, tre volte.
  Future<void> _sveglia() async {
    for (var i = 0; i < 3 && mounted; i++) {
      SystemSound.play(SystemSoundType.alert);
      _vibra(800);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
    }
  }

  Future<void> _vibra(int ms) async {
    try {
      if (await Vibration.hasVibrator() == true) await Vibration.vibrate(duration: ms, amplitude: 255);
    } catch (_) {
      // Nessun vibratore (o test): si va avanti.
    }
  }

  String _mmss(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final p = _pos;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Chiudi', onPressed: () => Navigator.pop(context)),
        title: Text(_scheda.nome, style: const TextStyle(fontSize: 16)),
      ),
      body: SafeArea(child: p == null ? _finito() : _esercizio(p)),
    );
  }

  Widget _finito() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.emoji_events, size: 64, color: Colors.amber),
              const SizedBox(height: 12),
              const Text('Allenamento finito', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(context),
                child: const Text('Torna alla scheda'),
              ),
            ],
          ),
        ),
      );

  Widget _esercizio(Posizione p) {
    final es = _scheda.esercizi[p.esercizio];
    final dopo = _prossimoEsercizio(p.esercizio);
    // Durante una correzione il bottone salva; il recupero continua.
    final inRecupero = _fineRecupero != null && !es.serieAttive[p.serie].isCompletata;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(es.nome, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('Esercizio ${p.esercizio + 1} di ${_scheda.esercizi.length}', style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 4),
        Text(_obiettivo(es), style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        for (var j = 0; j < es.serieAttive.length; j++)
          if (j == p.serie) _serieCorrente(es, j) else _serieRiga(es.serieAttive[j], j, p.esercizio),
        if ((es.note ?? '').trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(es.note!, style: const TextStyle(color: Colors.white60, fontStyle: FontStyle.italic)),
          ),
        const SizedBox(height: 20),
        SizedBox(
          height: 64,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: inRecupero ? Colors.blueGrey : Colors.deepOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: inRecupero ? _fermaRecupero : _serieFatta,
            child: Text(
              inRecupero ? 'Recupero ${_mmss(_restanti)}' : 'Serie fatta',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        if (dopo != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('Dopo: ${dopo.nome}', style: const TextStyle(color: Colors.grey)),
          ),
      ],
    );
  }

  String _obiettivo(Esercizio es) {
    final parti = <String>['${es.ripetizioni} rip'];
    if ((es.rirTarget ?? '').isNotEmpty) parti.add('RIR ${es.rirTarget}');
    if (es.recupero.trim().isNotEmpty) parti.add('rec ${Recupero.etichetta(es.recupero)}');
    return parti.join(' · ');
  }

  Esercizio? _prossimoEsercizio(int i) => i + 1 < _scheda.esercizi.length ? _scheda.esercizi[i + 1] : null;

  String _etichetta(Serie s, int j) => s.tipo == 'Avvicinamento' ? 'Avv.' : '${j + 1}ª';

  Widget _serieRiga(Serie s, int j, int esercizio) {
    final fatta = s.isCompletata;
    final testo = fatta
        ? '${s.peso.isEmpty ? '-' : s.peso} kg × ${s.ripetizioniFatte.isEmpty ? '-' : s.ripetizioniFatte}'
        : 'da fare';
    return InkWell(
      onTap: fatta ? () => setState(() => _apri((esercizio: esercizio, serie: j))) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(fatta ? Icons.check_circle : Icons.radio_button_unchecked, size: 18, color: fatta ? Colors.green : Colors.grey),
            const SizedBox(width: 8),
            Text('${_etichetta(s, j)}  $testo', style: TextStyle(color: fatta ? Colors.green : Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _serieCorrente(Esercizio es, int j) {
    final s = es.serieAttive[j];
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.deepOrange),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Serie ${_etichetta(s, j)}', style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _campo(_peso, 'kg', const ValueKey('training_peso'))),
              const SizedBox(width: 16),
              Expanded(child: _campo(_reps, 'rip', const ValueKey('training_reps'))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _campo(TextEditingController c, String unita, Key key) => TextField(
        key: key,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold),
        decoration: InputDecoration(suffixText: unita, hintText: '-', border: InputBorder.none),
      );
}
