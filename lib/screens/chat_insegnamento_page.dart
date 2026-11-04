import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
// "show" necessario: supabase_flutter esporta anche una classe User
// che andrebbe in conflitto con quella di firebase_auth
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, StorageException;
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/chat_page.dart';

// Funzione per generare un ID univoco della chat di insegnamento
// basato sul corso di studi e sul codice o nome dell'insegnamento (ripulito da caratteri speciali).
// id della chat condivisa: uguale per tutti gli studenti dello stesso corso
// che hanno scelto lo stesso insegnamento. Usa il nome del corso e il codice
// dell'insegnamento (il nome dell'insegnamento solo se manca il codice)
String idChatInsegnamento(String corso, Map<String, dynamic> insegnamento) {
  final codice = (insegnamento['codice'] ?? '').toString().trim();
  final chiave =
      codice.isNotEmpty ? codice : (insegnamento['nome'] ?? '').toString();
  return '${corso}_$chiave'
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}

// unzione di supporto per formattare un oggetto DateTime in stringa di data leggibile (GG/MM/AAAA).
String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

// Funzione di supporto per formattare un oggetto DateTime in stringa di ora leggibile (HH:MM).
String _fmtOra(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

// Widget principale della schermata della chat di insegnamento.
// Chat condivisa tra tutti gli studenti che hanno scelto lo stesso insegnamento.
// Messaggi consentiti:
//  - richiesta appunti
//  - richiesta info
//  - file / immagine: materiale condiviso, apribile da tutti e conservato nella chat
class ChatInsegnamentoPage extends StatefulWidget {
  //id della chat (uguale per tutti gli studenti dello stesso insegnamento)
  final String chatId;
  final String nomeInsegnamento;
  final String corsoStudi;

  const ChatInsegnamentoPage({
    super.key,
    required this.chatId,
    required this.nomeInsegnamento,
    required this.corsoStudi,
  });

  @override
  State<ChatInsegnamentoPage> createState() => _ChatInsegnamentoPageState();
}

class _ChatInsegnamentoPageState extends State<ChatInsegnamentoPage> {
  
  static const Color _primaryColor = Color(0xFF7A2E3A);
  static const Color _cyan = Color(0xFF1B2A41);
  static const Color _violet = Color(0xFF2E1B41);
  static const Color _amber = Color(0xFFFFA726);
  static const Color _backgroundColor = Color(0xFFFAF6F0);
  static const Color _rose = Color(0xFF4D1C30);
  static const Color _green = Color(0xFF173D22);
  static const Color _textDark = Color(0xFF1F2A44);
  static const Color _textMuted = Color(0xFF7A869F);
  

  // Colori per gli utenti
  static const List<Color> _coloriMittenti = [
    _primaryColor,
    _violet,
    _cyan,
    _amber,
    _rose,
  ];

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_primaryColor, Color(0xFF561C1A), Color(0xFFC35959)],
  );

  // tinta bordeaux chiarissima: si distingue sia dallo sfondo crema
  // sia dalle bolle bianche degli altri utenti
  static const LinearGradient _bubbleGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF6E7E8), Color(0xFFEBD3D6)],
  );

  // Dimensione massima degli allegati
  static const int _maxBytes = 20 * 1024 * 1024; // 20 MB

  // Configurazione dei servizi di archiviazione
  // (sostituisci i valori con i tuoi)
  static const String _bucketFile = 'chat-files'; // bucket pubblico di Supabase
  static const String _cloudName = 'hmlyqrdf'; // Cloudinary
  static const String _uploadPreset = 'chat_unsigned'; // preset unsigned

  // client Cloudinary per l'upload delle immagini
  final CloudinaryPublic _cloudinary =
      CloudinaryPublic(_cloudName, _uploadPreset, cache: false);

  // I 4 tipi di messaggio consentiti
  static const _tipi = {
    'file': (
      label: 'File',
      icon: Icons.attach_file_rounded,
      color: Color(0xFF154C1D)
    ),
    'immagine': (
      label: 'Immagine',
      icon: Icons.image_rounded,
      color: Color(0xFF742043)
    ),
    'info': (
      label: 'Info',
      icon: Icons.help_outline_rounded,
      color: Color(0xFF3B52C4)
    ),
    'appunti': (
      label: 'Appunti',
      icon: Icons.menu_book_rounded,
      color: Color(0xFF8543B4)
    ),
  };

  final User? currentUser = Auth().currentUser;
  String _mioNome = '';
  bool _uploading = false;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _unisciti();
  }

  //Metodo per registrare l'utente corrente tra i membri della chat di insegnamento su Firestore.
  //recupera il mio nome e mi registra tra i membri della chat dell'insegnamento
  Future<void> _unisciti() async {
    if (currentUser == null) return;

    final userDoc = await FirebaseFirestore.instance
        .collection('Utenti')
        .doc(currentUser!.uid)
        .get();
    _mioNome = (userDoc.data()?['nomeUtente'] ?? '').toString();

    await FirebaseFirestore.instance
        .collection('ChatInsegnamenti')
        .doc(widget.chatId)
        .set({
      'nome': widget.nomeInsegnamento,
      'corsoStudi': widget.corsoStudi,
      'membri': FieldValue.arrayUnion([currentUser!.uid]),
    }, SetOptions(merge: true));
  }

  // Mostra un messaggio di feedback rapido (SnackBar) sullo schermo.
  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  // Metodo unificato per l'invio di messaggi, richieste o allegati nella chat e su Firestore.
  // Invio unico per tutti i tipi di messaggio
  Future<void> _pubblica({
    required String tipo,
    String testo = '',
    Timestamp? dataLezione, // solo richieste di appunti
    String? rispostaA, // id della richiesta a cui risponde un file
    String? fileUrl,
    String? fileName,
    int? fileSize,
  }) async {
    if (currentUser == null) return;
    final ts = Timestamp.now(); // giorno e ora attuali della richiesta

    // anteprima che si vedrà nella lista delle chat
    final anteprima = switch (tipo) {
      'file' => '📎 ${fileName ?? 'File'}',
      'immagine' => '🖼️ Immagine',
      'info' => '❓ $testo',
      'appunti' => '📚 $testo',
      _ => testo,
    };
    
    //salviamo i dati del messaggio su firestore
    final chatRef = FirebaseFirestore.instance
        .collection('ChatInsegnamenti')
        .doc(widget.chatId);

    await chatRef.set({
      'nome': widget.nomeInsegnamento,
      'corsoStudi': widget.corsoStudi,
      'membri': FieldValue.arrayUnion([currentUser!.uid]),
      'lastMessage': anteprima,
      'lastTimestamp': ts,
    }, SetOptions(merge: true));

    await chatRef.collection('Messaggi').add({
      'tipo': tipo,
      'senderId': currentUser!.uid,
      'senderName': _mioNome.isNotEmpty ? _mioNome : 'Studente',
      'message': testo,
      'dataLezione': ?dataLezione,
      'rispostaA': ?rispostaA,
      'fileUrl': ?fileUrl,
      'fileName': ?fileName,
      'fileSize': ?fileSize,
      'timestamp': ts,
    });
  }

  // Apre il pannello inferiore (BottomSheet) per inserire una nuova richiesta di informazioni o appunti.
  // Nuova richiesta (info o appunti) tramite bottom sheet
  Future<void> _nuovaRichiesta(String tipo) async {
    final r = await showModalBottomSheet<_RichiestaData>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => _RichiestaSheet(tipo: tipo),
    );
    if (r == null) return;

    try {
      await _pubblica(
        tipo: tipo,
        testo: r.testo,
        dataLezione: r.giorno == null
            ? null
            : Timestamp.fromDate(
                DateTime(r.giorno!.year, r.giorno!.month, r.giorno!.day)),
      );
    } catch (e) {
      _snack('Errore durante l\'invio: $e');
    }
  }

  // Gestisce le azioni di risposta a un messaggio esistente (apertura chat privata o invio file di risposta).
  // Risposta a una richiesta
  Future<void> _rispondi(String id, Map<String, dynamic> richiesta) async {
    final tipo = (richiesta['tipo'] ?? 'info').toString();

    // le richieste di info si possono solo risolvere in privato
    if (tipo != 'appunti') {
      _apriPrivata(richiesta);
      return;
    }

    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(
                  'Come vuoi rispondere?',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: _textDark),
                ),
              ),
              _opzioneRisposta(
                ctx,
                icon: Icons.attach_file_rounded,
                colore: _primaryColor,
                titolo: 'Con un file',
                sottotitolo: 'Visibile a tutti e conservato nella chat',
                valore: 'file',
              ),
              _opzioneRisposta(
                ctx,
                icon: Icons.chat_bubble_outline_rounded,
                colore: _cyan,
                titolo: 'In chat privata',
                sottotitolo: 'Solo tra te e chi ha fatto la richiesta',
                valore: 'privata',
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || scelta == null) return;
    if (scelta == 'file') {
      await _inviaFile(rispostaA: id);
    } else {
      _apriPrivata(richiesta);
    }
  }

  // Widget helper per costruire una singola opzione di selezione nel menu di risposta.
  Widget _opzioneRisposta(
    BuildContext ctx, {
    required IconData icon,
    required Color colore,
    required String titolo,
    required String sottotitolo,
    required String valore,
  }) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: colore.withValues(alpha: 0.12), shape: BoxShape.circle),
        child: Icon(icon, color: colore, size: 22),
      ),
      title: Text(titolo,
          style: const TextStyle(
              fontWeight: FontWeight.w800, color: _textDark, fontSize: 15)),
      subtitle: Text(sottotitolo,
          style: const TextStyle(color: _textMuted, fontSize: 12.5)),
      onTap: () => Navigator.pop(ctx, valore),
    );
  }

  // Apre la schermata della chat privata con l'utente autore della richiesta.
  // Se i due hanno già una conversazione, si entra direttamente in quella.
  void _apriPrivata(Map<String, dynamic> richiesta) {
    final altroUid = (richiesta['senderId'] ?? '').toString();
    if (altroUid.isEmpty || altroUid == currentUser?.uid) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatPage(
          receiverId: altroUid,
          receiverName: (richiesta['senderName'] ?? 'Studente').toString(),
          contesto: _descriviRichiesta(richiesta),
        ),
      ),
    );
  }

  // Crea una descrizione testuale dettagliata della richiesta da passare come contesto alla chat privata.
  // testo che spiega alla persona a quale richiesta si sta rispondendo
  String _descriviRichiesta(Map<String, dynamic> r) {
    final tipo = (r['tipo'] ?? 'info').toString();
    final testo = (r['message'] ?? '').toString();
    final giorno = (r['dataLezione'] as Timestamp?)?.toDate();
    final base = tipo == 'appunti' ? 'Appunti' : 'Info';
    final lezione = giorno != null ? ' · lezione del ${_fmtData(giorno)}' : '';
    return '$base · ${widget.nomeInsegnamento}$lezione\n“$testo”';
  }

  // Genera una sintesi testuale breve della richiesta da visualizzare sopra i file inviati in risposta.
  // sintesi breve della richiesta, mostrata sui file inviati in risposta
  String _sintesiRichiesta(Map<String, dynamic>? r) {
    if (r == null) return 'una richiesta';
    final testo = (r['message'] ?? '').toString();
    final tipo = (r['tipo'] ?? 'info').toString();
    final giorno = (r['dataLezione'] as Timestamp?)?.toDate();
    final breve = testo.length > 70 ? '${testo.substring(0, 70)}…' : testo;
    final lezione = giorno != null ? ' (lezione del ${_fmtData(giorno)})' : '';
    return '${tipo == 'appunti' ? 'Appunti' : 'Info'}: $breve$lezione';
  }

  // Apre il selettore di file di sistema, verifica la dimensione massima e avvia l'upload.
  // Invio di un file (pdf, word, ecc.), eventualmente in risposta a una richiesta
  Future<void> _inviaFile({String? rispostaA}) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'pdf',
        'doc',
        'docx',
        'ppt',
        'pptx',
        'xls',
        'xlsx',
        'txt',
        'zip',
        'jpg',
        'jpeg',
        'png'
      ],
    );
    final f = result?.files.single;
    if (f == null || f.path == null) return;
    if (f.size > _maxBytes) {
      _snack('File troppo grande (max 20 MB)');
      return;
    }
    await _caricaEPubblica(File(f.path!), f.name, 'file', f.size,
        rispostaA: rispostaA);
  }

  // Apre la galleria per selezionare un'immagine, verifica la dimensione e avvia l'upload.
  // Invio di un'immagine dalla galleria
  Future<void> _inviaImmagine() async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
    if (x == null) return;
    final file = File(x.path);
    final size = await file.length();
    if (size > _maxBytes) {
      _snack('Immagine troppo grande (max 20 MB)');
      return;
    }
    await _caricaEPubblica(file, x.name, 'immagine', size);
  }

  // I file (pdf, word, ecc.) vanno su Supabase Storage.
  // Restituisce l'URL pubblico del file caricato.
  Future<String> _caricaSuSupabase(File file, String nome) async {
    final nomeSicuro = nome.replaceAll(RegExp(r'[^\w.\-]+'), '_');
    final percorso =
        '${widget.chatId}/${DateTime.now().millisecondsSinceEpoch}_$nomeSicuro';
    final storage = Supabase.instance.client.storage.from(_bucketFile);

    await storage.upload(percorso, file).timeout(const Duration(seconds: 60));
    return storage.getPublicUrl(percorso);
  }

  // Le immagini vanno su Cloudinary, con barra di progresso.
  // Restituisce l'URL https dell'immagine.
  Future<String> _caricaSuCloudinary(File file) async {
    final res = await _cloudinary.uploadFile(
      CloudinaryFile.fromFile(
        file.path,
        resourceType: CloudinaryResourceType.Image,
        folder: 'chat_insegnamenti/${widget.chatId}',
      ),
      onProgress: (count, total) {
        if (total > 0 && mounted) {
          setState(() => _progress = count / total);
        }
      },
    );
    return res.secureUrl;
  }

  // Gestisce l'upload effettivo (Supabase per i file, Cloudinary per le immagini)
  // e poi salva su Firestore solo l'URL e i metadati.
  Future<void> _caricaEPubblica(File file, String nome, String tipo, int size,
      {String? rispostaA}) async {
    setState(() {
      _uploading = true;
      _progress = null;
    });
    try {
      final String url = tipo == 'immagine'
          ? await _caricaSuCloudinary(file)
          : await _caricaSuSupabase(file, nome);
      debugPrint('UPLOAD ok ($tipo), ora scrivo su Firestore');

      await _pubblica(
        tipo: tipo,
        fileUrl: url,
        fileName: nome,
        fileSize: size,
        rispostaA: rispostaA,
      );
      debugPrint('UPLOAD completato');
    } on TimeoutException {
      _snack('Timeout: il servizio di archiviazione non risponde');
    } on StorageException catch (e) {
      debugPrint('UPLOAD StorageException: ${e.message}');
      _snack('Errore archiviazione: ${e.message}');
    } on CloudinaryException catch (e) {
      debugPrint('UPLOAD CloudinaryException: ${e.message}');
      _snack('Errore immagine: ${e.message}');
    } catch (e) {
      debugPrint('UPLOAD errore: $e');
      _snack('Errore durante l\'invio: $e');
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _progress = null;
        });
      }
    }
  }

  // Apre un URL esterno (per visualizzare o scaricare file condivisi).
  Future<void> _apriUrl(dynamic url) async {
    if (url == null) return;
    try {
      final ok = await launchUrl(Uri.parse(url.toString()),
          mode: LaunchMode.externalApplication);
      if (!ok) _snack('Impossibile aprire il file');
    } catch (_) {
      _snack('Impossibile aprire il file');
    }
  }

  //creazione dell'interfaccia
  @override
  Widget build(BuildContext context) {
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Utente non autenticato.")),
      );
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.nomeInsegnamento,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 2),
            // numero di studenti iscritti alla chat
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('ChatInsegnamenti')
                  .doc(widget.chatId)
                  .snapshots(),
              builder: (context, snapshot) {
                final List<dynamic> membri =
                    snapshot.data?.data()?['membri'] ?? [];
                final int n = membri.length;
                return Text(
                  n == 1 ? '1 studente' : '$n studenti',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ],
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
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('ChatInsegnamenti')
                  .doc(widget.chatId)
                  .collection('Messaggi')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator(color: _primaryColor));
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        "Nessun messaggio.\nChiedi info, appunti o condividi materiale! 👋",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: _textMuted,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            height: 1.5),
                      ),
                    ),
                  );
                }

                final messagesDocs = snapshot.data!.docs;

                // indice dei messaggi per id e raggruppamento dei file
                // inviati in risposta a una richiesta 
                final perId = <String, Map<String, dynamic>>{};
                final risposte = <String, int>{};
                for (final d in messagesDocs) {
                  final m = d.data() as Map<String, dynamic>;
                  perId[d.id] = m;
                  final r = m['rispostaA'];
                  if (r is String && r.isNotEmpty) {
                    risposte[r] = (risposte[r] ?? 0) + 1;
                  }
                }

                return ListView.builder(
                  reverse: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  itemCount: messagesDocs.length,
                  itemBuilder: (context, index) {
                    final doc = messagesDocs[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final String senderId = (data['senderId'] ?? '').toString();
                    final bool isMe = senderId == currentUser!.uid;

                    Timestamp? t = data['timestamp'] as Timestamp?;
                    String timeString = '';
                    if (t != null) timeString = _fmtOra(t.toDate());

                    return _buildBubble(
                      id: doc.id,
                      data: data,
                      perId: perId,
                      nRisposte: risposte[doc.id] ?? 0,
                      isMe: isMe,
                      time: timeString,
                      senderName: (data['senderName'] ?? 'Studente').toString(),
                      senderColor: _coloriMittenti[
                          senderId.hashCode.abs() % _coloriMittenti.length],
                    );
                  },
                );
              },
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  // riga con icona e testo
  Widget _riga(IconData icon, String testo, Color colore,
      {bool bold = false, double size = 12.5}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: size + 2.5, color: colore),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            testo,
            style: TextStyle(
              fontSize: size,
              color: colore,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // Widget per mostrare la citazione della richiesta originale sopra i file di risposta.
  // citazione della richiesta, mostrata sopra i file inviati in risposta
  Widget _citazione(String testo, bool isMe) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.6)
            : _violet.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(color: isMe ? _primaryColor : _violet, width: 3),
        ),
      ),
      child: Text(
        'In risposta a · $testo',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          height: 1.3,
          color: _textDark,
        ),
      ),
    );
  }

  // Widget pulsante utilizzato all'interno dei messaggi.
  Widget _pulsante(String label, IconData icon, Color colore, VoidCallback onTap) {
    return Material(
      color: colore.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: colore),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: colore),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //Costruisce graficamente la singola bolla di messaggio adattando il contenuto in base al tipo (file, immagine, info, appunti).
  //widget per i messaggi (il contenuto cambia in base al tipo)
  Widget _buildBubble({
    required String id,
    required Map<String, dynamic> data,
    required Map<String, Map<String, dynamic>> perId,
    required int nRisposte,
    required bool isMe,
    required String time,
    required String senderName,
    required Color senderColor,
  }) {
    // i messaggi vecchi, senza tipo, vengono trattati come "info"
    final tipo = (data['tipo'] ?? 'info').toString();
    final t = _tipi[tipo] ?? _tipi['info']!;
    final isRichiesta = tipo == 'info' || tipo == 'appunti';
    final testo = (data['message'] ?? '').toString();
    final testoColor = isMe ? _textDark : _textDark;
    final mutedColor = isMe ? _textMuted : _textMuted;
    final DateTime? dt = (data['timestamp'] as Timestamp?)?.toDate();

    Widget contenuto;
    if (tipo == 'immagine') {
      contenuto = GestureDetector(
        onTap: () => _apriUrl(data['fileUrl']),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            (data['fileUrl'] ?? '').toString(),
            width: 220,
            fit: BoxFit.cover,
            loadingBuilder: (c, w, p) => p == null
                ? w
                : const SizedBox(
                    width: 220,
                    height: 140,
                    child: Center(child: CircularProgressIndicator()),
                  ),
            errorBuilder: (c, e, s) => Icon(Icons.broken_image_rounded,
                color: testoColor, size: 40),
          ),
        ),
      );
    } else if (tipo == 'file') {
      final size = data['fileSize'] is int
          ? '${((data['fileSize'] as int) / 1024 / 1024).toStringAsFixed(1)} MB'
          : '';
      final rispostaA = data['rispostaA']?.toString() ?? '';
      contenuto = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rispostaA.isNotEmpty)
            _citazione(_sintesiRichiesta(perId[rispostaA]), isMe),
          InkWell(
            onTap: () => _apriUrl(data['fileUrl']),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.insert_drive_file_rounded,
                    color: testoColor, size: 30),
                const SizedBox(width: 8),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (data['fileName'] ?? 'File').toString(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: testoColor, fontWeight: FontWeight.w700),
                      ),
                      if (size.isNotEmpty)
                        Text(
                          size,
                          style: TextStyle(color: mutedColor, fontSize: 11),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      // richiesta di info o di appunti
      final giorno = (data['dataLezione'] as Timestamp?)?.toDate();
      final puoiRispondere = !isMe;

      contenuto = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // giorno e ora in cui è stata fatta la richiesta
          if (dt != null)
            _riga(Icons.schedule_rounded,
                'Richiesta del ${_fmtData(dt)} alle ${_fmtOra(dt)}', mutedColor,
                size: 11.5),
          const SizedBox(height: 8),
          if (tipo == 'appunti')
            Text('Appunti cercati',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: mutedColor)),
          Text(testo, style: TextStyle(color: testoColor, fontSize: 15)),
          // giorno della lezione di cui servono gli appunti
          if (tipo == 'appunti' && giorno != null) ...[
            const SizedBox(height: 8),
            _riga(Icons.event_rounded, 'Lezione del ${_fmtData(giorno)}',
                testoColor,
                bold: true, size: 13),
          ],
          if (nRisposte > 0 || puoiRispondere) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (nRisposte > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: isMe
                          ? Colors.white.withValues(alpha: 0.7)
                          : _green.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _riga(
                      Icons.check_circle_rounded,
                      nRisposte == 1
                          ? '1 risposta con file'
                          : '$nRisposte risposte con file',
                      _green,
                      bold: true,
                      size: 11,
                    ),
                  ),
                if (puoiRispondere)
                  _pulsante(
                    tipo == 'appunti' ? 'Rispondi' : 'Rispondi in privato',
                    tipo == 'appunti'
                        ? Icons.reply_rounded
                        : Icons.chat_bubble_outline_rounded,
                    t.color,
                    () => _rispondi(id, data),
                  ),
              ],
            ),
          ],
        ],
      );
    }

    // larghezza uguale per tutte le bolle (80% dello schermo)
    final double larghezza = MediaQuery.of(context).size.width * 0.8;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        // tutte le bolle hanno la stessa larghezza; le richieste (info/appunti)
        // hanno anche la stessa altezza minima, così appaiono uniformi
        constraints: BoxConstraints(
          minWidth: larghezza,
          maxWidth: larghezza,
          minHeight: isRichiesta ? 100 : 0,
        ),
        decoration: BoxDecoration(
          gradient: isMe ? _bubbleGradient : null,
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
                  .withValues(alpha: isMe ? 0.12 : 0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // il nome di chi scrive si mostra solo sui messaggi degli altri
            if (!isMe) ...[
              Text(
                senderName,
                style: TextStyle(
                  color: senderColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
            ],
            // etichetta del tipo di messaggio
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.white.withValues(alpha: 0.75)
                    : t.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(t.icon, size: 12, color: t.color),
                  const SizedBox(width: 4),
                  Text(
                    t.label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: t.color,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            contenuto,
            // per le richieste l'orario è già nella riga "Richiesta del..."
            if (!isRichiesta && time.isNotEmpty) ...[
              const SizedBox(height: 3),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  time,
                  style: TextStyle(
                    color: mutedColor,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // singola azione della barra in basso
  Widget _azione(String tipo, VoidCallback onTap) {
    final t = _tipi[tipo]!;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _uploading ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: t.color.withValues(alpha: _uploading ? 0.06 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(t.icon,
                    color: _uploading ? t.color.withValues(alpha: 0.4) : t.color,
                    size: 22),
              ),
              const SizedBox(height: 4),
              Text(
                t.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _uploading ? t.color.withValues(alpha: 0.4) : t.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //Costruisce la barra inferiore fissa con le 4 azioni rapide al posto della casella di testo classica.
  //barra in basso con le 4 azioni (al posto della casella di testo libera)
  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_uploading)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  value: (_progress ?? 0) > 0 ? _progress : null,
                ),
              ),
            Row(
              children: [
                _azione('info', () => _nuovaRichiesta('info')),
                _azione('appunti', () => _nuovaRichiesta('appunti')),
                _azione('file', () => _inviaFile()),
                _azione('immagine', _inviaImmagine),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

//Classe di supporto per trasportare i dati inseriti nel bottom sheet della richiesta.
// Dati restituiti dal bottom sheet della richiesta
class _RichiestaData {
  final String testo;
  final DateTime? giorno; // solo per gli appunti
  const _RichiestaData(this.testo, this.giorno);
}

// Widget Stateful del pannello inferiore (BottomSheet) per la creazione di una nuova richiesta.
// Bottom sheet per una nuova richiesta. Il controller vive e muore insieme
// al widget, così non viene mai distrutto mentre il sheet si sta chiudendo.
class _RichiestaSheet extends StatefulWidget {
  final String tipo; // 'info' | 'appunti'
  const _RichiestaSheet({required this.tipo});

  @override
  State<_RichiestaSheet> createState() => _RichiestaSheetState();
}

class _RichiestaSheetState extends State<_RichiestaSheet> {
  static const Color _primary = Color(0xFF2F5BEA);
  static const Color _violet = Color(0xFF7C5CFC);
  static const Color _bg = Color(0xFFF4F7FF);
  static const Color _textDark = Color(0xFF1F2A44);
  static const Color _textMuted = Color(0xFF7A869F);
  static const Color _danger = Color(0xFFEF4444);

  final TextEditingController _controller = TextEditingController();
  final DateTime _adesso = DateTime.now();
  DateTime? _giorno;
  bool _mostraErrore = false;

  bool get _isAppunti => widget.tipo == 'appunti';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Apre il selettore di data (DatePicker) per scegliere il giorno della lezione (per le richieste di appunti).
  Future<void> _scegliGiorno() async {
    FocusScope.of(context).unfocus();
    final oggi = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _giorno ?? oggi,
      firstDate: DateTime(oggi.year - 1, oggi.month, oggi.day),
      lastDate: oggi,
      helpText: 'Giorno della lezione',
    );
    if (d != null && mounted) setState(() => _giorno = d);
  }

  // Valida l'input inserito e chiude il BottomSheet restituendo i dati della richiesta.
  void _invia() {
    final t = _controller.text.trim();
    if (t.isEmpty || (_isAppunti && _giorno == null)) {
      setState(() => _mostraErrore = true);
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.pop(context, _RichiestaData(t, _giorno));
  }

  @override
  Widget build(BuildContext context) {
    final colore = _isAppunti ? _violet : const Color(0xFF14B8D4);
    final hint = _isAppunti
        ? 'Quali appunti cerchi? (es. argomento, esercizi...)'
        : 'Che informazione ti serve? (es. date esame, ricevimento...)';

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isAppunti ? 'Richiesta di appunti' : 'Richiesta di info',
            style: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: _textDark),
          ),
          const SizedBox(height: 6),
          // giorno e ora attuali della richiesta
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: colore),
              const SizedBox(width: 6),
              Text(
                '${_fmtData(_adesso)} · ${_fmtOra(_adesso)}',
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _textMuted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 4,
            minLines: 2,
            maxLength: 300,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: _textMuted, fontSize: 14),
              errorText: _mostraErrore && _controller.text.trim().isEmpty
                  ? 'Scrivi la richiesta'
                  : null,
              filled: true,
              fillColor: _bg,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
            ),
          ),
          // giorno della lezione (solo appunti)
          if (_isAppunti) ...[
            const SizedBox(height: 6),
            const Text('Di che giorno vuoi gli appunti?',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _textMuted)),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _scegliGiorno,
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _mostraErrore && _giorno == null
                        ? _danger
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.event_rounded, size: 20, color: colore),
                    const SizedBox(width: 10),
                    Text(
                      _giorno == null
                          ? 'Seleziona il giorno della lezione'
                          : _fmtData(_giorno!),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            _giorno == null ? FontWeight.normal : FontWeight.w800,
                        color: _giorno == null ? _textMuted : _textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_mostraErrore && _giorno == null)
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text('Seleziona il giorno',
                    style: TextStyle(fontSize: 12, color: _danger)),
              ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: _invia,
              child: const Text('Invia richiesta',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}