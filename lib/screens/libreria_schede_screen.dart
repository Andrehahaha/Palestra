import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/scheda.dart';
import '../services/libreria_coach.dart';
import 'crea_scheda.dart';

class LibreriaSchedeScreen extends StatefulWidget {
  const LibreriaSchedeScreen({super.key});

  @override
  State<LibreriaSchedeScreen> createState() => _LibreriaSchedeScreenState();
}

class _LibreriaSchedeScreenState extends State<LibreriaSchedeScreen> {
  final LibreriaCoach _libreria = LibreriaCoach.instance;
  bool _isLoading = true;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  List<Scheda> get libreriaLocale => _libreria.schede;

  @override
  void initState() {
    super.initState();
    _caricaSchedeInMemoria().then((_) => _sincronizzaCloud(silenzioso: true));
  }

  // 👇 1. CARICA VELOCEMENTE DAL LOCALE
  Future<void> _caricaSchedeInMemoria() async {
    await _libreria.carica();
    if (mounted) setState(() => _isLoading = false);
  }

  // 👇 2. SINCRONIZZAZIONE LOCALE <--> CLOUD
  Future<void> _sincronizzaCloud({bool silenzioso = false}) async {
    if (currentUser == null) return;

    if (!silenzioso) {
      showDialog(
        context: context, 
        barrierDismissible: false, 
        builder: (c) => const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
      );
    }

    try {
      await _libreria.sincronizza();
      if (mounted) {
        setState(() {});
        if (!silenzioso) {
          Navigator.pop(context); // Chiude la rotella
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Sincronizzazione completata! ☁️🔄'), backgroundColor: Colors.green)
          );
        }
      }
    } catch (e) {
      if (mounted) {
        if (!silenzioso) Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore Sync: $e'), backgroundColor: Colors.red)
        );
      }
    }
  }

  // 👇 3. ELIMINA DA LOCALE E DA CLOUD
  Future<void> _eliminaScheda(int index) async {
    if (currentUser == null) return;
    final future = _libreria.elimina(libreriaLocale[index]);
    setState(() {});
    await future;
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Scheda eliminata 🗑️')));
    }
  }

  Future<void> _salva(Scheda scheda) async {
    await _libreria.salva(scheda);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Libreria Schede 📚', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blueAccent.withValues(alpha: 0.2),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_sync, color: Colors.blueAccent),
            onPressed: () => _sincronizzaCloud(silenzioso: false),
          )
        ],
      ),
      
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.blueAccent,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("Crea Nuova", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        onPressed: () async {
          // 👇 SBLOCCATO: Ora puoi creare nuove schede master
          final nuovaScheda = await Navigator.push(
            context, 
            MaterialPageRoute(builder: (context) => const CreaSchedaScreen())
          );
          
          if (nuovaScheda != null && nuovaScheda is Scheda) {
            await _salva(nuovaScheda);
          }
        },
      ),
      
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Colors.blueAccent))
        : libreriaLocale.isEmpty
            ? const Center(
                child: Text(
                  "Nessuna scheda master.\nPremi 'Crea Nuova' per iniziare!", 
                  textAlign: TextAlign.center, 
                  style: TextStyle(color: Colors.grey, fontSize: 16)
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 80),
                itemCount: libreriaLocale.length,
                itemBuilder: (context, index) {
                  final scheda = libreriaLocale[index];
                  String nomeScheda = scheda.nome;
                  String categoria = scheda.categoria;
                  int numeroEsercizi = scheda.esercizi.length;

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12), 
                      side: BorderSide(color: Colors.blueAccent.withValues(alpha: 0.3))
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: const CircleAvatar(
                        backgroundColor: Colors.blueAccent, 
                        child: Icon(Icons.fitness_center, color: Colors.white)
                      ),
                      title: Text(nomeScheda, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      subtitle: Text("$numeroEsercizi esercizi • $categoria"),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () => _eliminaScheda(index),
                      ),
                      onTap: () async {
                        // 👇 MODIFICA SCHEDA ESISTENTE
                        Scheda schedaOriginale = scheda;

                        final schedaModificata = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CreaSchedaScreen(schedaDaModificare: schedaOriginale), 
                          ),
                        );

                        if (schedaModificata != null && schedaModificata is Scheda) {
                          if (!mounted) return;
                          await _salva(schedaModificata);
                        }
                      },
                    ),
                  );
                },
              ),
    );
  }
}