import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:prima_app/screens/profilo_utente_page.dart';


class ChatPage extends StatefulWidget {
  //prende il receiver id e name
  final String receiverId;
  final String receiverName;
  // descrizione della richiesta (info/appunti) a cui si sta rispondendo,
  // presente solo quando la chat viene aperta dalla chat di un insegnamento
  final String? contesto;

  const ChatPage({
    super.key,
    required this.receiverId,
    required this.receiverName,
    this.contesto,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  // Palette coordinata con la pagina profilo
  static const Color _primaryColor = Color(0xFF7A2E3A);
  static const Color _cyan = Color(0xFF1B2A41);
  static const Color _violet = Color(0xFF2E1B41);
  static const Color _backgroundColor = Color(0xFFFAF6F0);
  static const Color _textDark = Color(0xFF1F2A44);
  static const Color _textMuted = Color(0xFF7A869F);

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_primaryColor, Color(0xFF854751),Color(0xFFAE7981)],
  );

  static const LinearGradient _bubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFF4E2),Color(0xFFFFEDD1),Color(0xFFFFEBCE)],
  );

  final TextEditingController _messageController = TextEditingController();
  final User? currentUser = Auth().currentUser;
  final ImagePicker _picker = ImagePicker();

  // il contesto viene allegato solo al primo messaggio che invio
  bool _contestoInviato = false;

  //segna come letto appena apro la chat
  @override
  void initState() {
    super.initState();
    _markMessagesAsRead();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  //l'id della chat sarà currentid_receiverid
  String _getChatRoomId() {
    final String currentId = currentUser!.uid;
    List<String> ids = [currentId, widget.receiverId];
    ids.sort();
    return ids.join('_');
  }

  void _markMessagesAsRead() async {
    if (currentUser == null) return;
    final String chatRoomId = _getChatRoomId();

    //i messaggi non letti (in false) passano a true
    final unreadMessagesQuery = await FirebaseFirestore.instance
        .collection('ChatRooms')
        .doc(chatRoomId)
        .collection('Messaggi')
        .where('senderId', isEqualTo: widget.receiverId)
        .where('isRead', isEqualTo: false)
        .get();

    for (var doc in unreadMessagesQuery.docs) {
      doc.reference.update({'isRead': true});
    }
  }

  void _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;

    final String messageText = _messageController.text.trim();
    _messageController.clear();

    final String chatRoomId = _getChatRoomId();
    final Timestamp timestamp = Timestamp.now();

    //aggiorna il last message che si vedrà come anteprima della chat
    await FirebaseFirestore.instance
        .collection('ChatRooms')
        .doc(chatRoomId)
        .set({
      'participants': [currentUser!.uid, widget.receiverId],
      'lastMessage': messageText,
      'lastTimestamp': timestamp,
    }, SetOptions(merge: true));

    Map<String, dynamic> newMessage = {
      'senderId': currentUser!.uid,
      'senderEmail': currentUser!.email,
      'receiverId': widget.receiverId,
      'message': messageText,
      'timestamp': timestamp,
      'isRead': false,
      // richiesta a cui si sta rispondendo (solo sul primo messaggio)
      if (!_contestoInviato && widget.contesto != null)
        'contesto': widget.contesto,
    };

    await FirebaseFirestore.instance
        .collection('ChatRooms')
        .doc(chatRoomId)
        .collection('Messaggi')
        .add(newMessage);

    _contestoInviato = true;
  }

  // selettore di foto
  void _pickAndSendPhoto() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Foto selezionata: ${image.name}')),
      );
    }
  }

  //selettore file
  void _pickAndSendFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles();

    if (result != null && result.files.single.path != null) {
      String fileName = result.files.single.name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('File selezionato: $fileName')),
      );
    }
  }

  // banner con la richiesta a cui si sta rispondendo
  Widget _buildContestoBanner(String contesto) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _violet.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _violet.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.reply_rounded, size: 18, color: _violet),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              contesto,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5, color: _textDark, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }

  //creazione dell'interfaccia
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfiloUtentePage(
                uid: widget.receiverId,
                nomeFallback: widget.receiverName,
                // sei già nella chat con questa persona
                mostraMessaggio: false,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  widget.receiverName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.info_outline_rounded,
                  size: 17, color: Colors.white70),
            ],
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: _headerGradient,
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: _primaryColor.withValues(alpha: 0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (widget.contesto != null) _buildContestoBanner(widget.contesto!),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('ChatRooms')
                  .doc(_getChatRoomId())
                  .collection('Messaggi')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                  _markMessagesAsRead();
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(color: _primaryColor));
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "Nessun messaggio. Inizia la conversazione! 👋",
                      style: TextStyle(
                          color: _textMuted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                  );
                }

                final messagesDocs = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  itemCount: messagesDocs.length,
                  itemBuilder: (context, index) {
                    final data =
                        messagesDocs[index].data() as Map<String, dynamic>;
                    final bool isMe = data['senderId'] == currentUser!.uid;

                    Timestamp? t = data['timestamp'] as Timestamp?;
                    String timeString = '';
                    if (t != null) {
                      DateTime dt = t.toDate();
                      timeString =
                          "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
                    }

                    return _buildBubble(
                      message: data['message'] ?? data['messaggio'] ?? '',
                      isMe: isMe,
                      time: timeString,
                      contesto: (data['contesto'] ?? '').toString(),
                    );
                  },
                );
              },
            ),
          ),
          _buildRichMessageInput(),
        ],
      ),
    );
  }

  //widget per i messaggi
  Widget _buildBubble({
    required String message,
    required bool isMe,
    required String time,
    String contesto = '',
  }) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          gradient: isMe
              ? _bubbleGradient
              : null, // Blu brillante per i miei messaggi
          color: isMe ? null : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isMe ? 20 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 20),
          ),
          boxShadow: [
            BoxShadow(
              color: (isMe ? _primaryColor : Colors.black)
                  .withValues(alpha: isMe ? 0.22 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            // citazione della richiesta, presente solo sul primo messaggio
            if (contesto.isNotEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: isMe
                      ? Colors.white.withValues(alpha: 0.18)
                      : _violet.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(
                        color: isMe ? Colors.white : _violet, width: 3),
                  ),
                ),
                child: Text(
                  contesto,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.3,
                    color: isMe ? _textDark : _textDark,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message,
                style: TextStyle(
                  color: isMe ? _textDark : _textDark,
                  fontSize: 15,
                ),
              ),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                time,
                style: TextStyle(
                  color: isMe ? _textMuted : _textMuted,
                  fontSize: 10,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  //widget per l'inserimento di messaggi
  Widget _buildRichMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(
              icon:
                  const Icon(Icons.attach_file_rounded, color: _primaryColor),
              onPressed: _pickAndSendFile,
              tooltip: 'Allega file',
            ),
            IconButton(
              icon: const Icon(Icons.image_outlined, color: _cyan),
              onPressed: _pickAndSendPhoto,
              tooltip: 'Invia foto',
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: _backgroundColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFE1E9FF)),
                ),
                child: TextField(
                  controller: _messageController,
                  decoration: const InputDecoration(
                    hintText: 'Scrivi un messaggio...',
                    hintStyle: TextStyle(color: _textMuted, fontSize: 14),
                    border: InputBorder.none,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: BoxDecoration(
                gradient: _bubbleGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withValues(alpha: 0.30),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.send_rounded,
                    color: Color(0xFF3E3E3E), size: 18),
                onPressed: _sendMessage,
              ),
            ),
          ],
        ),
      ),
    );
  }
}