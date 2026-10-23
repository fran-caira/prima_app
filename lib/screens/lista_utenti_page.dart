import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/chat_page.dart';

class ListaUtentiPage extends StatefulWidget {
  const ListaUtentiPage({super.key});

  @override
  State<ListaUtentiPage> createState() => _ListaUtentiPageState();
}

class _ListaUtentiPageState extends State<ListaUtentiPage> {
  //gestione del testo nella barra di ricerca
  final TextEditingController _searchController = TextEditingController();
  //focus sulla tastiera
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';

  //per ripulire la memoria ed evitare perdite di risorse si usa dispose
  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
  
  // verifico che ci sia un utente loggato e lo metto in currentUser
  @override
  Widget build(BuildContext context) {
    final User? currentUser = Auth().currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Utente non autenticato.")),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC), // Sfondo pastello chiarissimo
      appBar: AppBar(
        title: const Text(
          'Chat',
          style: TextStyle(
            color: Color(0xFF2D3748),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        //leggo da firebase i dati che mi servono dell'utente corrente 
        future: FirebaseFirestore.instance.collection('Utenti').doc(currentUser.uid).get(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
            return const Center(child: Text('Impossibile caricare il profilo utente.'));
          }
          //prendo il corso di studi per suggerire account dello stesso corso 
          final userData = userSnapshot.data!.data() as Map<String, dynamic>;
          final String mioCorsoStudi = userData['corsoStudi'] ?? '';
          
          //stream di tutti gli utenti registrati per la sezione "altri studenti"
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('Utenti').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final allDocs = snapshot.data?.docs ?? [];
              //stream delle chat attive
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('ChatRooms')
                    .where('participants', arrayContains: currentUser.uid)
                    .snapshots(),
                builder: (context, chatSnapshot) {
                  Set<String> activeChatUserIds = {};
                  if (chatSnapshot.hasData) {
                    for (var chatDoc in chatSnapshot.data!.docs) {
                      final chatData = chatDoc.data() as Map<String, dynamic>;
                      final List<dynamic> participants = chatData['participants'] ?? [];
                      for (var id in participants) {
                        if (id != currentUser.uid) activeChatUserIds.add(id);
                      }
                    }
                  }

                  // ricerca utenti per nomeutente o corso di studi 
                  if (_searchQuery.isNotEmpty) {
                    final filteredDocs = allDocs.where((doc) {
                      if (doc.id == currentUser.uid) return false;
                      final data = doc.data() as Map<String, dynamic>;
                      final nome = (data['nomeUtente'] ?? '').toString().toLowerCase();
                      final corso = (data['corsoStudi'] ?? '').toString().toLowerCase();
                      final query = _searchQuery.toLowerCase();
                      return nome.contains(query) || corso.contains(query);
                    }).toList();

                    return Column(
                      children: [
                        _buildSearchBar(),
                        Expanded(
                          child: filteredDocs.isEmpty
                              ? const Center(child: Text('Nessuno studente trovato.', style: TextStyle(color: Colors.grey)))
                              : ListView.builder(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  itemCount: filteredDocs.length,
                                  itemBuilder: (context, index) {
                                    final doc = filteredDocs[index];
                                    final data = doc.data() as Map<String, dynamic>;
                                    final String corso = data['corsoStudi'] ?? '';
                                    final bool isRecommended = corso == mioCorsoStudi && mioCorsoStudi.isNotEmpty;
                                    return _buildUserCard(context, doc, currentUser.uid, isRecommended: isRecommended);
                                  },
                                ),
                        ),
                      ],
                    );
                  }

                  // gli utenti vengono divisi in tre categorie
                  List<DocumentSnapshot> chatAttive = [];
                  List<DocumentSnapshot> consigliati = [];
                  List<DocumentSnapshot> altriUtenti = [];

                  for (var doc in allDocs) {
                    if (doc.id == currentUser.uid) continue;
                    final data = doc.data() as Map<String, dynamic>;
                    final String corsoUtente = data['corsoStudi'] ?? '';
                    if (activeChatUserIds.contains(doc.id)) {
                      chatAttive.add(doc);
                    } else if (corsoUtente == mioCorsoStudi && mioCorsoStudi.isNotEmpty) {
                      consigliati.add(doc);
                    } else {
                      altriUtenti.add(doc);
                    }
                  }

                  return Column(
                    children: [
                      _buildSearchBar(),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          children: [
                            // 1. Chat Attive
                            if (chatAttive.isNotEmpty) ...[
                              _buildSectionHeader('Chat', const Color(0xFF4A7C59)),
                              const SizedBox(height: 8),
                              ...chatAttive.map((doc) => _buildActiveChatCard(context, doc, currentUser.uid)),
                              const SizedBox(height: 20),
                            ],

                            // 2. Consigliati
                            if (consigliati.isNotEmpty) ...[
                              _buildSectionHeader('Consigliati per te', const Color(0xFF764BA2)),
                              const SizedBox(height: 8),
                              ...consigliati.map((doc) => _buildUserCard(context, doc, currentUser.uid, isRecommended: true)),
                              const SizedBox(height: 20),
                            ],

                            // 3. Altri Studenti
                            if (altriUtenti.isNotEmpty) ...[
                              _buildSectionHeader('Altri Studenti', const Color(0xFF5C6AC4)),
                              const SizedBox(height: 8),
                              ...altriUtenti.map((doc) => _buildUserCard(context, doc, currentUser.uid)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF5C6AC4).withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          textInputAction: TextInputAction.search,
          onSubmitted: (value) {
            setState(() => _searchQuery = value);
            FocusScope.of(context).requestFocus(_searchFocusNode);
          },
          decoration: InputDecoration(
            hintText: 'Cerca per nome o corso...',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, color: Colors.grey, size: 18),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                      });
                      FocusScope.of(context).requestFocus(_searchFocusNode);
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: color,
        letterSpacing: 0.2,
      ),
    );
  }

  Widget _buildActiveChatCard(BuildContext context, DocumentSnapshot doc, String currentUserId) {
    final utenteData = doc.data() as Map<String, dynamic>;
    final String receiverId = doc.id;
    final String nomeUtente = utenteData['nomeUtente'] ?? 'Studente';
    
    List<String> ids = [currentUserId, receiverId];
    ids.sort();
    String chatRoomId = ids.join('_');

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('ChatRooms')
          .doc(chatRoomId)
          .collection('Messaggi')
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, messageSnapshot) {
        String lastMessage = "Tocca per aprire la chat";
        int unreadCount = 0;

        if (messageSnapshot.hasData && messageSnapshot.data!.docs.isNotEmpty) {
          final latestMsg = messageSnapshot.data!.docs.first.data() as Map<String, dynamic>;
          lastMessage = latestMsg['message'] ?? latestMsg['messaggio'] ?? '';
          
          for (var msgDoc in messageSnapshot.data!.docs) {
            final msgData = msgDoc.data() as Map<String, dynamic>;
            if (msgData['senderId'] != currentUserId && msgData['isRead'] == false) {
              unreadCount++;
            }
          }
        }

        final bool hasUnread = unreadCount > 0;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: hasUnread
                ? Border.all(color: const Color(0xFFA8E6CF), width: 1.5)
                : Border.all(color: Colors.transparent),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: hasUnread ? const Color(0xFFDCEDC1) : const Color(0xFFE8F0FE), // Verde o blu pastello chiaro
                child: Icon(
                  hasUnread ? Icons.chat_sharp: Icons.chat_outlined,
                  color: hasUnread ? const Color(0xFF388E3C) : const Color(0xFF5C6AC4),
                  size: 22,
                ),
              ),
              title: Text(
                nomeUtente,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF2D3748),
                ),
              ),
              subtitle: Text(
                lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: hasUnread ? const Color(0xFF2D3748) : Colors.grey.shade500,
                  fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              trailing: hasUnread
                  ? Container(
                      padding: const EdgeInsets.all(7),
                      decoration: const BoxDecoration(
                        color: Color(0xFFA8E6CF), // Badge verde pastello
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$unreadCount',
                        style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    )
                  : Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey.shade300),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      receiverId: receiverId,
                      receiverName: nomeUtente,
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserCard(BuildContext context, DocumentSnapshot doc, String currentUserId, {bool isRecommended = false}) {
    final utenteData = doc.data() as Map<String, dynamic>;
    final String uidUtente = doc.id;
    final String nomeUtente = utenteData['nomeUtente'] ?? 'Studente';
    final String corsoStudi = utenteData['corsoStudi'] ?? 'Corso non specificato';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        // Bordo viola/lilla pastello delicato per i consigliati
        border: isRecommended
            ? Border.all(color: const Color(0xFFD1C4E9), width: 1.5)
            : Border.all(color: Colors.transparent),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: CircleAvatar(
            radius: 24,
            backgroundColor: isRecommended ? const Color(0xFFEDE7F6) : const Color(0xFFF1F3F5),
            child: Icon(
              isRecommended ? Icons.star_rounded : Icons.person,
              color: isRecommended ? const Color(0xFF764BA2) : const Color(0xFF5C6AC4),
              size: 22,
            ),
          ),
          title: Text(
            nomeUtente,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF2D3748),
            ),
          ),
          subtitle: Text(
            corsoStudi,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
          ),
          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey.shade300),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ChatPage(
                  receiverId: uidUtente,
                  receiverName: nomeUtente,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}