import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/chat_page.dart';
import 'package:prima_app/widgets/avatar_widget.dart';

class ListaUtentiPage extends StatefulWidget {
  const ListaUtentiPage({super.key});

  @override
  State<ListaUtentiPage> createState() => _ListaUtentiPageState();
}

class _ListaUtentiPageState extends State<ListaUtentiPage> {
  // Palette blu coordinata con il resto dell'app
  static const Color _primaryColor = Color(0xFF7A2E3A);
  static const Color _cyan = Color(0xFF1B2A41);
  static const Color _amber = Color(0xFF321F03);
  static const Color _violet = Color(0xFF2E1B41);
  static const Color _backgroundColor = Color(0xFFFAF6F0);
  static const Color _textDark = Color(0xFF2D3748);
  static const Color _textMuted = Color(0xFF7A869F);
  static const Color _hairline = Color(0xFFE2E8F0);

  // Gestione del testo nella barra di ricerca
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    final User? currentUser = Auth().currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Utente non autenticato.")),
      );
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        toolbarHeight: 78,
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Chat'),
              TextSpan(text: '.', style: TextStyle(color: _cyan)),
            ],
          ),
          style: TextStyle(
            color: _textDark,
            fontWeight: FontWeight.w900,
            fontSize: 34,
            letterSpacing: -1.2,
          ),
        ),
        backgroundColor: _backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        iconTheme: const IconThemeData(color: _textDark),
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('Utenti').doc(currentUser.uid).get(),
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _primaryColor));
          }

          if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
            return const Center(child: Text('Impossibile caricare il profilo utente.', style: TextStyle(color: _textMuted)));
          }

          final userData = userSnapshot.data!.data() as Map<String, dynamic>;
          final String mioCorsoStudi = userData['corsoStudi'] ?? '';
          
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('Utenti').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: _primaryColor));
              }

              final allDocs = snapshot.data?.docs ?? [];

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

                  // Ricerca utenti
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
                              ? const Center(child: Text('Nessuno studente trovato.', style: TextStyle(color: _textMuted)))
                              : ListView.builder(
                                  padding: const EdgeInsets.only(top: 4, bottom: 24),
                                  itemCount: filteredDocs.length,
                                  itemBuilder: (context, index) {
                                    final doc = filteredDocs[index];
                                    final data = doc.data() as Map<String, dynamic>;
                                    final String corso = data['corsoStudi'] ?? '';
                                    final bool isRecommended = corso == mioCorsoStudi && mioCorsoStudi.isNotEmpty;
                                    return _buildUserCard(
                                      context,
                                      doc,
                                      currentUser.uid,
                                      isRecommended: isRecommended,
                                      isLast: index == filteredDocs.length - 1,
                                    );
                                  },
                                ),
                        ),
                      ],
                    );
                  }

                  List<DocumentSnapshot> chatAttive = [];
                  List<DocumentSnapshot> consigliati = [];

                  for (var doc in allDocs) {
                    if (doc.id == currentUser.uid) continue;
                    final data = doc.data() as Map<String, dynamic>;
                    final String corsoUtente = data['corsoStudi'] ?? '';
                    if (activeChatUserIds.contains(doc.id)) {
                      chatAttive.add(doc);
                    } else if (corsoUtente == mioCorsoStudi && mioCorsoStudi.isNotEmpty) {
                      consigliati.add(doc);
                    }
                  }

                  return Column(
                    children: [
                      _buildSearchBar(),
                      Expanded(
                        child: (chatAttive.isEmpty && consigliati.isEmpty)
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 32),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 76,
                                        height: 76,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(color: _hairline, width: 1.5),
                                          color: Colors.white,
                                        ),
                                        child: const Icon(Icons.forum_outlined, size: 32, color: _primaryColor),
                                      ),
                                      const SizedBox(height: 20),
                                      const Text(
                                        'Nessuna chat per ora.\nCerca uno studente per iniziare! 👋',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: _textMuted, fontSize: 14, height: 1.5),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(0, 0, 0, 100),
                                children: [
                                  // 1. Chat Attive
                                  if (chatAttive.isNotEmpty) ...[
                                    _buildSectionHeader('Chat', chatAttive.length),
                                    for (int i = 0; i < chatAttive.length; i++)
                                      _buildActiveChatCard(
                                        context,
                                        chatAttive[i],
                                        currentUser.uid,
                                        isLast: i == chatAttive.length - 1,
                                      ),
                                    const SizedBox(height: 12),
                                  ],

                                  // 2. Consigliati
                                  if (consigliati.isNotEmpty) ...[
                                    _buildSectionHeader('Consigliati per te', consigliati.length),
                                    SizedBox(
                                      height: 218,
                                      child: ListView(
                                        scrollDirection: Axis.horizontal,
                                        physics: const BouncingScrollPhysics(),
                                        padding: const EdgeInsets.symmetric(horizontal: 20),
                                        children: consigliati
                                            .map((doc) => _buildSuggestionCard(context, doc))
                                            .toList(),
                                      ),
                                    ),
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

  Widget _buildMonogram(String nome, Color tint, {double radius = 24}) {
    final String iniziale = nome.isNotEmpty ? nome[0].toUpperCase() : '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: tint.withValues(alpha: 0.12),
      child: Text(
        iniziale,
        style: TextStyle(
          color: tint,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _hairline),
          boxShadow: [
            BoxShadow(
              color: _primaryColor.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          textInputAction: TextInputAction.search,
          cursorColor: _primaryColor,
          style: const TextStyle(color: _textDark, fontSize: 15),
          onSubmitted: (value) {
            setState(() => _searchQuery = value);
            FocusScope.of(context).requestFocus(_searchFocusNode);
          },
          decoration: InputDecoration(
            hintText: 'Cerca per nome o corso...',
            hintStyle: const TextStyle(color: _textMuted, fontSize: 14),
            prefixIcon: const Icon(Icons.search_rounded, color: _textMuted),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: _textMuted, size: 18),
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

  Widget _buildSectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _textDark,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionCard(BuildContext context, DocumentSnapshot doc) {
    final utenteData = doc.data() as Map<String, dynamic>;
    final String uidUtente = doc.id;
    final String nomeUtente = utenteData['nomeUtente'] ?? 'Studente';
    final String corsoStudi = utenteData['corsoStudi'] ?? 'Corso non specificato';

    AvatarConfig? avatarConfig;
    if (utenteData.containsKey('avatar') && utenteData['avatar'] != null) {
      avatarConfig = AvatarConfig.fromJson(utenteData['avatar'] as Map<String, dynamic>);
    }

    return Container(
      width: 158,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _hairline),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _amber.withValues(alpha: 0.6), width: 1.6),
                  ),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: avatarConfig != null
                        ? AvatarView(config: avatarConfig, size: 64, circular: true)
                        : _buildMonogram(nomeUtente, _amber, radius: 32),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  nomeUtente,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  corsoStudi,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: _textMuted, height: 1.3),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _primaryColor, width: 1.2),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.chat_bubble_outline_rounded, size: 13, color: _primaryColor),
                      SizedBox(width: 6),
                      Text(
                        'Scrivi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveChatCard(BuildContext context, DocumentSnapshot doc, String currentUserId, {bool isLast = false}) {
    final utenteData = doc.data() as Map<String, dynamic>;
    final String receiverId = doc.id;
    final String nomeUtente = utenteData['nomeUtente'] ?? 'Studente';
    
    AvatarConfig? avatarConfig;
    if (utenteData.containsKey('avatar') && utenteData['avatar'] != null) {
      avatarConfig = AvatarConfig.fromJson(utenteData['avatar'] as Map<String, dynamic>);
    }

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

        return Column(
          children: [
            Container(
              color: Colors.white,
              child: Material(
                color: Colors.transparent,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  leading: Container(
                    width: 56,
                    height: 56,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hasUnread ? _primaryColor : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: avatarConfig != null
                        ? AvatarView(config: avatarConfig, size: 48, circular: true)
                        : _buildMonogram(nomeUtente, hasUnread ? _primaryColor : _textDark),
                  ),
                  title: Text(
                    nomeUtente,
                    style: TextStyle(
                      fontWeight: hasUnread ? FontWeight.w800 : FontWeight.w700,
                      fontSize: 16,
                      color: _textDark,
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: hasUnread ? _textDark : _textMuted,
                        fontWeight: hasUnread ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasUnread)
                        Container(
                          constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: _primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$unreadCount',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                          ),
                        ),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right_rounded, size: 22, color: Color(0xFFC3C0B4)),
                    ],
                  ),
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
            ),
            if (!isLast)
              const Divider(height: 1, thickness: 1, indent: 96, endIndent: 20, color: _hairline),
          ],
        );
      },
    );
  }

  Widget _buildUserCard(BuildContext context, DocumentSnapshot doc, String currentUserId, {bool isRecommended = false, bool isLast = false}) {
    final utenteData = doc.data() as Map<String, dynamic>;
    final String uidUtente = doc.id;
    final String nomeUtente = utenteData['nomeUtente'] ?? 'Studente';
    final String corsoStudi = utenteData['corsoStudi'] ?? 'Corso non specificato';

    AvatarConfig? avatarConfig;
    if (utenteData.containsKey('avatar') && utenteData['avatar'] != null) {
      avatarConfig = AvatarConfig.fromJson(utenteData['avatar'] as Map<String, dynamic>);
    }

    return Column(
      children: [
        Container(
          color: Colors.white,
          child: Material(
            color: Colors.transparent,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              leading: Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isRecommended ? _amber.withValues(alpha: 0.6) : Colors.transparent,
                    width: 1.6,
                  ),
                ),
                child: avatarConfig != null
                    ? AvatarView(config: avatarConfig, size: 48, circular: true)
                    : _buildMonogram(nomeUtente, isRecommended ? _amber : _textDark),
              ),
              title: Text(
                nomeUtente,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: _textDark,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  corsoStudi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, color: _textMuted),
                ),
              ),
              trailing: isRecommended
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Stesso corso',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: _amber,
                        ),
                      ),
                    )
                  : const Icon(Icons.chevron_right_rounded, size: 22, color: Color(0xFFC3C0B4)),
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
        ),
        if (!isLast)
          const Divider(height: 1, thickness: 1, indent: 96, endIndent: 20, color: _hairline),
      ],
    );
  }
}