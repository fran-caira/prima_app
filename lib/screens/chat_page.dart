import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class ChatPage extends StatefulWidget {
  //prende il receiver id e name
  final String receiverId;
  final String receiverName;

  const ChatPage({
    super.key,
    required this.receiverId,
    required this.receiverName,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final User? currentUser = Auth().currentUser;
  final ImagePicker _picker = ImagePicker();

  //segna come letto appena apro la chat
  @override
  void initState() {
    super.initState();
    _markMessagesAsRead();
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
    };

    await FirebaseFirestore.instance
        .collection('ChatRooms')
        .doc(chatRoomId)
        .collection('Messaggi')
        .add(newMessage);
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

  
  //creazione dell'interfaccia
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: Text(
          widget.receiverName,
          style: const TextStyle(
            color: Color(0xFF2D3748),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF2D3748)),
        centerTitle: true,
      ),
      body: Column(
        children: [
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
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      "Nessun messaggio. Inizia la conversazione! 👋",
                      style: TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  );
                }

                final messagesDocs = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: messagesDocs.length,
                  itemBuilder: (context, index) {
                    final data = messagesDocs[index].data() as Map<String, dynamic>;
                    final bool isMe = data['senderId'] == currentUser!.uid;
                    
                    Timestamp? t = data['timestamp'] as Timestamp?;
                    String timeString = '';
                    if (t != null) {
                      DateTime dt = t.toDate();
                      timeString = "${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
                    }

                    return _buildBubble(
                      message: data['message'] ?? data['messaggio'] ?? '',
                      isMe: isMe,
                      time: timeString,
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
  Widget _buildBubble({required String message, required bool isMe, required String time}) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? const Color.fromARGB(255, 80, 115, 255) : Colors.white, // Bluette pastello
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMe ? 18 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 18),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              style: TextStyle(
                color: isMe ? Colors.white : const Color(0xFF2D3748),
                fontSize: 15,
              ),
            ),
            if (time.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                time,
                style: TextStyle(
                  color: isMe ? Colors.white70 : Colors.grey.shade400,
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
      color: Colors.white,
      child: SafeArea(
        child: Row(
          children: [
            
            IconButton(
              icon: const Icon(Icons.attach_file_rounded, color: Color(0xFF5C6AC4)),
              onPressed: _pickAndSendFile,
              tooltip: 'Allega file',
            ),
            IconButton(
              icon: const Icon(Icons.image_outlined, color: Color(0xFF5C6AC4)),
              onPressed: _pickAndSendPhoto,
              tooltip: 'Invia foto',
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FC),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _messageController,
                  decoration: const InputDecoration(
                    hintText: 'Scrivi un messaggio...',
                    hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              decoration: const BoxDecoration(
                color: Color.fromARGB(255, 119, 167, 249),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                onPressed: _sendMessage,
              ),
            ),
          ],
        ),
      ),
    );
  }
}