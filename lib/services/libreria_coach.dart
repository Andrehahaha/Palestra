import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/scheda.dart';

/// Un documento della libreria nel cloud: id del documento e suoi dati.
typedef DocumentoLibreria = ({String id, Map<String, dynamic> dati});

/// Dove la libreria del coach vive nel cloud.
abstract interface class LibreriaCoachCloud {
  /// Tutti i documenti. Lancia se il cloud non risponde.
  Future<List<DocumentoLibreria>> leggiTutte();
  Future<void> scrivi(String id, Map<String, dynamic> dati);
  Future<void> elimina(String id);
}

/// `libreria_coach/{uid}/schede/{id}`. Senza utente: lista vuota, nessuna scrittura.
class FirestoreLibreriaCoachCloud implements LibreriaCoachCloud {
  FirestoreLibreriaCoachCloud({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore,
        _auth = auth;

  final FirebaseFirestore? _firestore;
  final FirebaseAuth? _auth;

  CollectionReference<Map<String, dynamic>>? get _schede {
    final uid = (_auth ?? FirebaseAuth.instance).currentUser?.uid;
    if (uid == null) return null;
    return (_firestore ?? FirebaseFirestore.instance)
        .collection('libreria_coach')
        .doc(uid)
        .collection('schede');
  }

  @override
  Future<List<DocumentoLibreria>> leggiTutte() async {
    final ref = _schede;
    if (ref == null) return [];
    final snap = await ref.get();
    return [for (final d in snap.docs) (id: d.id, dati: d.data())];
  }

  @override
  Future<void> scrivi(String id, Map<String, dynamic> dati) async {
    await _schede?.doc(id).set(dati);
  }

  @override
  Future<void> elimina(String id) async {
    await _schede?.doc(id).delete();
  }
}

/// Le schede master del coach, da inviare agli atleti. In locale sotto
/// `libreria_coach_v1`, nel cloud un documento per id della scheda.
class LibreriaCoach {
  LibreriaCoach({LibreriaCoachCloud? cloud}) : _cloud = cloud ?? FirestoreLibreriaCoachCloud();

  /// Istanza usata dall'app.
  static final LibreriaCoach instance = LibreriaCoach();

  static const String _kLocale = 'libreria_coach_v1';

  final LibreriaCoachCloud _cloud;

  List<Scheda> schede = [];

  /// Legge le schede salvate sul telefono.
  Future<void> carica() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLocale);
    if (raw == null) {
      schede = [];
      return;
    }
    schede = (jsonDecode(raw) as List)
        .map((e) => Scheda.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Invia le schede locali, migra i documenti vecchi (per nome o senza id)
  /// e tiene quello che c'è nel cloud. Lancia se il cloud non risponde.
  Future<void> sincronizza() async {
    for (final s in schede) {
      await _cloud.scrivi(s.id, s.toJson());
    }
    final docs = await _cloud.leggiTutte();
    final dalCloud = <String, Scheda>{};
    for (final doc in docs) {
      final idDati = doc.dati['id']?.toString() ?? '';
      // Senza id: uno ricavato dal documento, uguale anche se la migrazione
      // si interrompe e riparte.
      final scheda = Scheda.fromJson({...doc.dati, 'id': idDati.isNotEmpty ? idDati : 'lib_${doc.id}'});
      final doppione = dalCloud.containsKey(scheda.id);
      if (doc.id != scheda.id) {
        if (!doppione) await _cloud.scrivi(scheda.id, scheda.toJson());
        await _cloud.elimina(doc.id);
      }
      dalCloud.putIfAbsent(scheda.id, () => scheda);
    }
    schede = dalCloud.values.toList();
    await _salvaLocale();
  }

  /// Crea o modifica (per id). Il cloud è un tentativo in sottofondo:
  /// offline resta in locale.
  Future<void> salva(Scheda s) async {
    final i = schede.indexWhere((e) => e.id == s.id);
    if (i >= 0) {
      schede[i] = s;
    } else {
      schede.add(s);
    }
    await _salvaLocale();
    // Senza await: offline Firestore completa solo quando torna la rete.
    unawaited(_cloud.scrivi(s.id, s.toJson()).catchError(
        (Object e) => debugPrint('LibreriaCoach.salva: cloud non raggiungibile ($e)')));
  }

  /// Toglie la scheda (per id). Il cloud è un tentativo.
  Future<void> elimina(Scheda s) async {
    schede.removeWhere((e) => e.id == s.id);
    await _salvaLocale();
    unawaited(_cloud.elimina(s.id).catchError(
        (Object e) => debugPrint('LibreriaCoach.elimina: cloud non raggiungibile ($e)')));
  }

  /// Svuota la memoria (cambio account).
  void reimposta() => schede = [];

  Future<void> _salvaLocale() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocale, jsonEncode(schede.map((s) => s.toJson()).toList()));
  }
}
