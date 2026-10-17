import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:prima_app/auth.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/widgets/custom_bottom_nav.dart';

class CorsoStudiPage extends StatefulWidget {
  final String email;
  final String password;
  final String nomeUtente;

  const CorsoStudiPage({super.key, required this.email, required this.password, required this.nomeUtente});

  @override
  State<CorsoStudiPage> createState() => _CorsoStudiPageState();
}
class _CorsoStudiPageState extends State<CorsoStudiPage> {
  String? _selectedDipartimentoId;
  String? _selectedCorso;
  String? _selectedAnno;
  String? _nomeDipartimento;

  final List<String> _anniCorso = [
    '1° Anno',
    '2° Anno',
    '3° Anno',
    'Fuori Corso',
  ];

  void _completaRegistrazione() async {
    if (_selectedDipartimentoId == null || _selectedCorso == null || _selectedAnno == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Seleziona dipartimento, corso di studi e anno."),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    try {
      // 1. Esegue la registrazione su Firebase Auth
      await Auth().createUserWithEmailAndPassword(
        email: widget.email, 
        password: widget.password,
      );

      User? user = Auth().currentUser;

      if (user != null) {
        String uid = user.uid;

        
        // 2. Salva il NOME del dipartimento su Firestore nella raccolta Utenti
        await FirebaseFirestore.instance.collection('Utenti').doc(uid).set({
          'nomeUtente' : widget.nomeUtente,
          'email': widget.email,
          'dipartimento': _nomeDipartimento, 
          'corsoStudi': _selectedCorso,
          'annoCorso': _selectedAnno,
          'hasCompletedSetup': true,
          'createdAt': Timestamp.now(),
        });

        // 3. Reindirizza alla Home
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const CustomBottomNav()),
            (route) => false,
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Errore durante la registrazione: $e"),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Il tuo profilo',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Seleziona il tuo dipartimento, corso e anno accademico.',
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 35),

              // 1. SELETTORE DIPARTIMENTO
              const Text('Dipartimento', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF334155))),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('Dipartimenti').snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.all(14.0),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      );
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(14.0),
                        child: Text('Nessun dipartimento trovato', style: TextStyle(color: Colors.grey, fontSize: 14)),
                      );
                    }

                    final dipartimentiDocs = snapshot.data!.docs;

                    return DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedDipartimentoId,
                        hint: const Text('Seleziona dipartimento...', style: TextStyle(color: Colors.grey, fontSize: 14)),
                        isExpanded: true,
                        items: dipartimentiDocs.map((doc) {
                          final data = doc.data() as Map<String, dynamic>;
                          final idDipartimento = doc.id;
                          final nomeDipartimento = data['nome'] ?? 'Senza nome';

                          return DropdownMenuItem<String>(
                            value: idDipartimento,
                            child: Text(nomeDipartimento, style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B))),
                          );
                        }).toList(),
                        onChanged: (String? newValue) {
                          setState(() {
                            _selectedDipartimentoId = newValue;
                            _selectedCorso = null; // Resetta il corso se cambia dipartimento

                            // Trova e memorizza anche il nome testuale corrispondente all'ID scelto
                            final selectedDoc = dipartimentiDocs.firstWhere((doc) => doc.id == newValue);
                            final data = selectedDoc.data() as Map<String, dynamic>;
                            _nomeDipartimento = data['nome'];
                          });
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // 2. SELETTORE CORSO DI STUDI (Filtrato)
              const Text('Corso di Studi', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF334155))),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _selectedDipartimentoId == null
                    ? const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text('Prima seleziona un dipartimento', style: TextStyle(color: Colors.grey, fontSize: 14)),
                      )
                    : StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('Corsi')
                            .where('dipartimentoId', isEqualTo: _selectedDipartimentoId)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.all(14.0),
                              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                            );
                          }

                          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Text('Nessun corso disponibile per questo dipartimento', style: TextStyle(color: Colors.grey, fontSize: 14)),
                            );
                          }

                          final corsiDocs = snapshot.data!.docs;

                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedCorso,
                              hint: const Text('Seleziona corso...', style: TextStyle(color: Colors.grey, fontSize: 14)),
                              isExpanded: true,
                              items: corsiDocs.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                final nomeCorso = data['nome'] ?? 'Corso';

                                return DropdownMenuItem<String>(
                                  value: nomeCorso,
                                  child: Text(nomeCorso, style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B))),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                setState(() {
                                  _selectedCorso = newValue;
                                });
                              },
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 24),

              // 3. SELETTORE ANNO DI CORSO
              const Text('Anno di Corso', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF334155))),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedAnno,
                    hint: const Text('Seleziona anno...', style: TextStyle(color: Colors.grey, fontSize: 14)),
                    isExpanded: true,
                    items: _anniCorso.map((String anno) {
                      return DropdownMenuItem<String>(
                        value: anno,
                        child: Text(anno, style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B))),
                      );
                    }).toList(),
                    onChanged: (String? newValue) {
                      setState(() {
                        _selectedAnno = newValue;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 40),

              // Pulsante di conferma
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  onPressed: _completaRegistrazione,
                  child: const Text(
                    'Completa Registrazione',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}