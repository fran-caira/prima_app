import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/auth_page.dart'; 

class ProfilePage extends StatefulWidget { 
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final Color _primaryColor = const Color(0xFF5C6AC4);

  Future<DocumentSnapshot> _getUserFuture() {
    final User? currentUser = Auth().currentUser;
    if (currentUser != null) {
      return FirebaseFirestore.instance
          .collection('Utenti')
          .doc(currentUser.uid)
          .get(const GetOptions(source: Source.server));
    }
    throw Exception("Nessun utente loggato");
  }

  @override
  Widget build(BuildContext context) {
    final User? currentUser = Auth().currentUser;
    final Color backgroundColor = const Color(0xFFF7F9FC);
    final Color containerBg = const Color(0xFFE8F0FE);

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Nessun utente loggato.")),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Profilo Studente',
          style: TextStyle(
            color: Color(0xFF2D3748),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF2D3748)),
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: _getUserFuture(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text("Impossibile caricare i dati del profilo.", style: TextStyle(color: Colors.grey)),
            );
          }

          final userData = snapshot.data!.data() as Map<String, dynamic>;
          
          final dynamic rawIdProg = userData['id_progressivo'] ?? 0;
          final int idProgressivo = rawIdProg is int ? rawIdProg : int.tryParse(rawIdProg.toString()) ?? 0;

          final String nome = userData['nomeUtente'] ?? 'Non disponibile';
          final String nomeDipartimento = userData['dipartimento'] ?? 'Non specificato';
          final String corsoStudi = userData['corsoStudi'] ?? 'Non specificato';
          final String annoCorso = userData['annoCorso'] ?? 'Non specificato';

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(), // Sblocca lo scorrimento fluido
            padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 100.0), // Spazio extra in basso per evitare tagli
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Center(
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 48,
                        backgroundColor: containerBg,
                        child: Icon(Icons.person, size: 48, color: _primaryColor),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _primaryColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            '#$idProgressivo',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  nome,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748),
                  ),
                ),
                const SizedBox(height: 28),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Informazioni Accademiche',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(Icons.business_rounded, 'Dipartimento', nomeDipartimento, containerBg),
                      const SizedBox(height: 16),
                      _buildInfoRow(Icons.school_rounded, 'Corso di Studi', corsoStudi, containerBg),
                      const SizedBox(height: 16),
                      _buildInfoRow(Icons.calendar_today_rounded, 'Anno di Corso', annoCorso, containerBg),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Abitudini di Studio',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      const Divider(height: 24),
                      _buildInfoRow(Icons.lightbulb_outline_rounded, 'Preferenza', 'Sessioni serali & Lavoro in team', containerBg),
                      const SizedBox(height: 16),
                      _buildInfoRow(Icons.devices_rounded, 'Setup / Tool', 'VS Code • Flutter • Git', containerBg),
                    ],
                  ),
                ),
                const SizedBox(height: 36),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFE57373), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      foregroundColor: const Color(0xFFD32F2F),
                    ),
                    onPressed: () async {
                      await Auth().signOut();
                      if (context.mounted) {
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (context) => const AuthPage()),
                          (route) => false,
                        );
                      }
                    },
                    child: const Text(
                      'Esci dall\'account',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color iconBgColor) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconBgColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: _primaryColor),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2D3748),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}