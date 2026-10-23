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
      //Esegue la registrazione su Firebase Auth
      await Auth().createUserWithEmailAndPassword(
        email: widget.email, 
        password: widget.password,
      );

      User? user = Auth().currentUser;

      if (user != null) {
        String uid = user.uid;

        // salva le info dell'utente in Utenti
        await FirebaseFirestore.instance.collection('Utenti').doc(uid).set({
          'nomeUtente' : widget.nomeUtente,
          'email': widget.email,
          'dipartimento': _nomeDipartimento, 
          'corsoStudi': _selectedCorso,
          'annoCorso': _selectedAnno,
          'hasCompletedSetup': true,
          'createdAt': Timestamp.now(),
        });

        // va alla home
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
      backgroundColor: const Color(0xFFF7F9FC), // Sfondo pastello coordinato
      appBar: AppBar(
        title: const Text(
          'Profilo',
          style: TextStyle(
            color: Color(0xFF2D3748),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF2D3748)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Il tuo profilo',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Inserisci le tue info accademiche',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
              ),
              const SizedBox(height: 30),

              // Form Container Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. SELETTORE DIPARTIMENTO
                    const Text('Dipartimento', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2D3748), fontSize: 13)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance.collection('Dipartimenti').snapshots(),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Padding(
                              padding: EdgeInsets.all(14.0),
                              child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF5C6AC4))),
                            );
                          }

                          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.all(14.0),
                              child: Text('Nessun dipartimento trovato', style: TextStyle(color: Colors.grey, fontSize: 13)),
                            );
                          }

                          final dipartimentiDocs = snapshot.data!.docs;

                          return DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedDipartimentoId,
                              hint: Text('Seleziona dipartimento...', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                              isExpanded: true,
                              dropdownColor: Colors.white, 
                              borderRadius: BorderRadius.circular(16), 
                              icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade400),
                              items: dipartimentiDocs.map((doc) {
                                final data = doc.data() as Map<String, dynamic>;
                                final idDipartimento = doc.id;
                                final nomeDipartimento = data['nome'] ?? 'Senza nome';

                                return DropdownMenuItem<String>(
                                  value: idDipartimento,
                                  child: Text(
                                    nomeDipartimento,
                                    style: const TextStyle(fontSize: 13, color: Color(0xFF2D3748)),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (String? newValue) {
                                setState(() {
                                  _selectedDipartimentoId = newValue;
                                  _selectedCorso = null; 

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
                    const SizedBox(height: 20),

                    // selettore del corso di studi 
                    const Text('Corso di Studi', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2D3748), fontSize: 13)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: _selectedDipartimentoId == null
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16.0),
                              child: Text('Prima seleziona un dipartimento', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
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
                                    child: Center(child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF5C6AC4))),
                                  );
                                }

                                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 16.0),
                                    child: Text('Nessun corso disponibile per questo dipartimento', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                                  );
                                }

                                final corsiDocs = snapshot.data!.docs;

                                return DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedCorso,
                                    hint: Text('Seleziona corso...', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                                    isExpanded: true,
                                    dropdownColor: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade400),
                                    items: corsiDocs.map((doc) {
                                      final data = doc.data() as Map<String, dynamic>;
                                      final nomeCorso = data['nome'] ?? 'Corso';

                                      return DropdownMenuItem<String>(
                                        value: nomeCorso,
                                        child: Text(
                                          nomeCorso,
                                          style: const TextStyle(fontSize: 13, color: Color(0xFF2D3748)),
                                          overflow: TextOverflow.ellipsis,
                                        ),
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
                    const SizedBox(height: 20),

                    // selettore anno di corso 
                    const Text('Anno di Corso', style: TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF2D3748), fontSize: 13)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedAnno,
                          hint: Text('Seleziona anno...', style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                          isExpanded: true,
                          dropdownColor: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade400),
                          items: _anniCorso.map((String anno) {
                            return DropdownMenuItem<String>(
                              value: anno,
                              child: Text(anno, style: const TextStyle(fontSize: 13, color: Color(0xFF2D3748))),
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
                    const SizedBox(height: 32),

                    // Pulsante di conferma
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5C6AC4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _completaRegistrazione,
                        child: const Text(
                          'Completa Registrazione',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}