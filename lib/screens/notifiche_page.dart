import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/chat_insegnamento_page.dart';

// Funzione di supporto per formattare una data in GG/MM/AAAA.
String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

// Funzione di supporto per formattare un'ora in HH:MM.
String _fmtOra(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

// Un gruppo di insegnamento a cui l'utente partecipa (uno per ogni esame del piano di studi).
class _Gruppo {
  final String chatId;
  final String nome;
  final String corso;
  const _Gruppo({required this.chatId, required this.nome, required this.corso});
}

// Una notifica: un messaggio arrivato in uno dei gruppi, scritto da un altro studente.
class _Notifica {
  final String id;
  final String chatId;
  final String tipo; // info | appunti | file | immagine
  final String senderName;
  final String testo;
  final DateTime quando;
  final DateTime? dataLezione; // solo richieste di appunti
  final String fileUrl;
  final String fileName;
  final int? fileSize;
  final bool inRisposta; // il file risponde a una richiesta
  final bool rispostaAMia; // ...e la richiesta era mia

  const _Notifica({
    required this.id,
    required this.chatId,
    required this.tipo,
    required this.senderName,
    required this.testo,
    required this.quando,
    required this.dataLezione,
    required this.fileUrl,
    required this.fileName,
    required this.fileSize,
    required this.inRisposta,
    required this.rispostaAMia,
  });
}

// Mostra le notifiche dei gruppi degli insegnamenti del piano di studi:
// richieste di info, richieste di appunti, file e immagini condivise dagli altri studenti.
// Le notifiche sono ricavate dai messaggi dei gruppi: nessun messaggio scritto da me conta come notifica.
class NotifichePage extends StatefulWidget {
  const NotifichePage({super.key});

  @override
  State<NotifichePage> createState() => _NotifichePageState();
}

class _NotifichePageState extends State<NotifichePage> {
  // Palette coordinata con home e modifica insegnamenti (toni autunnali)
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _terracotta = Color(0xFFC8694A);
  static const Color _salvia = Color(0xFF6F8F72);
  static const Color _rosa = Color(0xFFA8657A);
  static const Color _ocra = Color(0xFFC98A1B);
  static const Color _bg = Color(0xFFFAF6F0);
  static const Color _textDark = Color(0xFF3A2F2C);
  static const Color _textMuted = Color(0xFF8C7F76);
  static const Color _hairline = Color(0xFFEDE3D6);
  static const Color _ombra = Color(0xFFB08968);

  // Aspetto di ogni tipo di messaggio (stessi tipi della chat di insegnamento)
  static const _tipi = {
    'info': (label: 'Info', icon: Icons.help_outline_rounded, color: _salvia),
    'appunti': (label: 'Appunti', icon: Icons.menu_book_rounded, color: _rosa),
    'file': (label: 'File', icon: Icons.attach_file_rounded, color: _terracotta),
    'immagine': (label: 'Immagine', icon: Icons.image_rounded, color: _ocra),
  };

  // Quanti messaggi recenti si leggono da ogni gruppo
  static const int _messaggiPerGruppo = 25;

  final User? currentUser = Auth().currentUser;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subUtente;
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _subChat = {};

  final Map<String, _Gruppo> _gruppi = {};
  final Map<String, List<_Notifica>> _perChat = {};

  // le notifiche più recenti di questa data sono "nuove".
  // Finché l'utente non ha mai aperto la pagina si considerano gli ultimi 7 giorni.
  DateTime _ultimaLettura = DateTime.now().subtract(const Duration(days: 7));

  bool _caricamento = true;
  int _filtro = 0; // 0 = tutte, 1 = non lette, 2 = per te

  @override
  void initState() {
    super.initState();
    if (currentUser == null) return;
    // ascolto il profilo: da lì ricavo gli insegnamenti del piano di studi
    _subUtente = FirebaseFirestore.instance
        .collection('Utenti')
        .doc(currentUser!.uid)
        .snapshots()
        .listen(_onUtente, onError: (e) {
      debugPrint('Errore lettura profilo (notifiche): $e');
      if (mounted) setState(() => _caricamento = false);
    });
  }

  @override
  void dispose() {
    _subUtente?.cancel();
    for (final s in _subChat.values) {
      s.cancel();
    }
    // uscendo dalla pagina, le notifiche viste risultano lette
    if (currentUser != null) {
      FirebaseFirestore.instance
          .collection('Utenti')
          .doc(currentUser!.uid)
          .set({'notificheLette': Timestamp.now()}, SetOptions(merge: true));
    }
    super.dispose();
  }

  // Aggiorna l'elenco dei gruppi quando cambia il piano di studi e ricava la data dell'ultima lettura.
  void _onUtente(DocumentSnapshot<Map<String, dynamic>> snap) {
    final data = snap.data() ?? {};
    final corso = (data['corsoStudi'] ?? '').toString();
    // stesso calcolo della home, così l'id della chat coincide
    final corsoId = (data['corsoStudiCod'] ?? corso).toString();

    final lette = data['notificheLette'];
    if (lette is Timestamp) _ultimaLettura = lette.toDate();

    final nuovi = <String, _Gruppo>{};
    final raw = data['insegnamenti'];
    if (raw is List) {
      for (final i in raw) {
        if (i is! Map) continue;
        final m = Map<String, dynamic>.from(i);
        final id = idChatInsegnamento(corsoId, m);
        nuovi[id] = _Gruppo(
          chatId: id,
          nome: (m['nome'] ?? '').toString(),
          corso: corso,
        );
      }
    }

    // smetto di ascoltare i gruppi degli insegnamenti rimossi
    for (final id in _subChat.keys.toList()) {
      if (!nuovi.containsKey(id)) {
        _subChat.remove(id)?.cancel();
        _perChat.remove(id);
      }
    }
    // comincio ad ascoltare quelli nuovi
    for (final g in nuovi.values) {
      if (!_subChat.containsKey(g.chatId)) _ascoltaGruppo(g);
    }

    if (!mounted) return;
    setState(() {
      _gruppi
        ..clear()
        ..addAll(nuovi);
      _caricamento = false;
    });
  }

  // Ascolta gli ultimi messaggi di un gruppo e li trasforma in notifiche.
  void _ascoltaGruppo(_Gruppo g) {
    _subChat[g.chatId] = FirebaseFirestore.instance
        .collection('ChatInsegnamenti')
        .doc(g.chatId)
        .collection('Messaggi')
        .orderBy('timestamp', descending: true)
        .limit(_messaggiPerGruppo)
        .snapshots()
        .listen((snap) {
      final mioUid = currentUser!.uid;

      // id dei messaggi scritti da me: servono per capire chi risponde alle mie richieste
      final mieiId = <String>{};
      for (final d in snap.docs) {
        if ((d.data()['senderId'] ?? '').toString() == mioUid) mieiId.add(d.id);
      }

      final lista = <_Notifica>[];
      for (final d in snap.docs) {
        final m = d.data();
        if ((m['senderId'] ?? '').toString() == mioUid) continue;
        final ts = m['timestamp'];
        if (ts is! Timestamp) continue;

        final risposta = (m['rispostaA'] ?? '').toString();
        final lezione = m['dataLezione'];
        lista.add(_Notifica(
          id: d.id,
          chatId: g.chatId,
          tipo: (m['tipo'] ?? 'info').toString(),
          senderName: (m['senderName'] ?? 'Studente').toString(),
          testo: (m['message'] ?? '').toString(),
          quando: ts.toDate(),
          dataLezione: lezione is Timestamp ? lezione.toDate() : null,
          fileUrl: (m['fileUrl'] ?? '').toString(),
          fileName: (m['fileName'] ?? '').toString(),
          fileSize: m['fileSize'] is num ? (m['fileSize'] as num).toInt() : null,
          inRisposta: risposta.isNotEmpty,
          rispostaAMia: risposta.isNotEmpty && mieiId.contains(risposta),
        ));
      }

      if (!mounted) return;
      setState(() => _perChat[g.chatId] = lista);
    }, onError: (e) {
      debugPrint('Errore lettura notifiche (${g.nome}): $e');
    });
  }

  // Apre la chat del gruppo da cui arriva la notifica.
  void _apriGruppo(_Notifica n) {
    final g = _gruppi[n.chatId];
    if (g == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatInsegnamentoPage(
          chatId: g.chatId,
          nomeInsegnamento: g.nome,
          corsoStudi: g.corso,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- helpers

  List<_Notifica> get _tutte {
    final l = _perChat.values.expand((x) => x).toList();
    l.sort((a, b) => b.quando.compareTo(a.quando));
    return l;
  }

  bool _nonLetta(_Notifica n) => n.quando.isAfter(_ultimaLettura);

  String _etichettaGiorno(DateTime d) {
    final oggi = DateTime.now();
    final a = DateTime(oggi.year, oggi.month, oggi.day);
    final b = DateTime(d.year, d.month, d.day);
    final diff = a.difference(b).inDays;
    if (diff == 0) return 'Oggi';
    if (diff == 1) return 'Ieri';
    return _fmtData(d);
  }

  // "12 min fa", "3 h fa": solo per le notifiche delle ultime 24 ore
  String _relativo(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'adesso';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min fa';
    if (diff.inHours < 24) return '${diff.inHours} h fa';
    return '';
  }

  // frase che spiega che cosa è successo nel gruppo
  String _azione(_Notifica n) {
    switch (n.tipo) {
      case 'appunti':
        return 'cerca degli appunti';
      case 'file':
        if (n.rispostaAMia) return 'ha risposto alla tua richiesta con un file';
        if (n.inRisposta) return 'ha risposto a una richiesta con un file';
        return 'ha condiviso un file';
      case 'immagine':
        return "ha condiviso un'immagine";
      default:
        return "ha chiesto un'informazione";
    }
  }

  String _fmtDimensione(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Utente non autenticato.")),
      );
    }

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        toolbarHeight: 78,
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Notifiche'),
              TextSpan(text: '.', style: TextStyle(color: _primary)),
            ],
          ),
          style: TextStyle(
            color: _textDark,
            fontWeight: FontWeight.w900,
            fontSize: 32,
            letterSpacing: -1,
          ),
        ),
        backgroundColor: _bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
      ),
      body: _caricamento
          ? const Center(child: CircularProgressIndicator(color: _primary))
          : _buildCorpo(),
    );
  }

  Widget _buildCorpo() {
    final tutte = _tutte;
    final int nonLette = tutte.where(_nonLetta).length;

    if (_gruppi.isEmpty) {
      return _buildVuoto(
        Icons.menu_book_rounded,
        'Nessun insegnamento nel piano di studi.\nAggiungili dalla Home per ricevere le notifiche dei loro gruppi.',
      );
    }

    List<_Notifica> visibili = tutte;
    if (_filtro == 1) visibili = tutte.where(_nonLetta).toList();

    // inserisco un'intestazione per ogni giorno
    final voci = <Object>[];
    String? ultimoGiorno;
    for (final n in visibili) {
      final giorno = _etichettaGiorno(n.quando);
      if (giorno != ultimoGiorno) {
        voci.add(giorno);
        ultimoGiorno = giorno;
      }
      voci.add(n);
    }

    return Column(
      children: [
        _buildIntestazione(),
        _buildFiltri(tutte.length, nonLette),
        const SizedBox(height: 6),
        Expanded(
          child: voci.isEmpty
              ? _buildVuoto(
                  Icons.notifications_none_rounded,
                  _filtro == 1
                      ? 'Nessuna notifica non letta.'
                      : 'Nessuna notifica per ora.\nQui compariranno richieste, file e appunti dei tuoi gruppi.',
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                  itemCount: voci.length,
                  itemBuilder: (context, index) {
                    final voce = voci[index];
                    if (voce is String) return _buildGiorno(voce);
                    return _buildNotifica(context, voce as _Notifica);
                  },
                ),
        ),
      ],
    );
  }

  // riga sotto il titolo: numero di gruppi
  Widget _buildIntestazione() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _gruppi.length == 1
                  ? 'Dal tuo gruppo di insegnamento'
                  : 'Dai tuoi ${_gruppi.length} gruppi di insegnamento',
              style: const TextStyle(fontSize: 13, color: _textMuted, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  // chip per filtrare: tutte, non lette
  Widget _buildFiltri(int tutte, int nonLette) {
    Widget chip(String label, int indice, int quante) {
      final bool sel = _filtro == indice;
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: () => setState(() => _filtro = indice),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? _primary : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: sel ? _primary : _hairline, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: sel ? Colors.white : _textDark,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: sel ? Colors.white.withValues(alpha: 0.22) : _primary.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$quante',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: sel ? Colors.white : _primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          chip('Tutte', 0, tutte),
          chip('Non lette', 1, nonLette),
        ],
      ),
    );
  }

  Widget _buildGiorno(String testo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
      child: Text(
        testo.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: _textMuted,
        ),
      ),
    );
  }

  Widget _buildVuoto(IconData icona, String testo) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: _hairline, width: 1.5),
              ),
              child: Icon(icona, size: 32, color: _primary),
            ),
            const SizedBox(height: 18),
            Text(
              testo,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _textMuted, fontSize: 14, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  // singola notifica
  Widget _buildNotifica(BuildContext context, _Notifica n) {
    final t = _tipi[n.tipo] ?? _tipi['info']!;
    final g = _gruppi[n.chatId];
    final bool nuova = _nonLetta(n);

    final String relativo = _relativo(n.quando);
    final String orario = relativo.isEmpty ? _fmtOra(n.quando) : '${_fmtOra(n.quando)} · $relativo';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: nuova
            ? Color.alphaBlend(_primary.withValues(alpha: 0.04), Colors.white)
            : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: nuova ? _primary.withValues(alpha: 0.30) : _hairline,
          width: nuova ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _ombra.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _apriGruppo(n),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // icona del tipo di messaggio
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: t.color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(t.icon, color: t.color, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // gruppo di provenienza e orario
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              g?.nome ?? 'Gruppo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: _textDark,
                              ),
                            ),
                          ),
                          if (nuova) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(color: _primary, shape: BoxShape.circle),
                            ),
                          ],
                          const SizedBox(width: 8),
                          Text(
                            orario,
                            style: const TextStyle(fontSize: 11.5, color: _textMuted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      // chi ha fatto che cosa
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: n.senderName,
                              style: const TextStyle(fontWeight: FontWeight.w800, color: _textDark),
                            ),
                            TextSpan(text: ' ${_azione(n)}'),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: _textMuted, height: 1.3),
                      ),
                      const SizedBox(height: 10),
                      _buildAnteprima(n, t.color),
                      const SizedBox(height: 10),
                      // etichette
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _tag(t.label, t.color, icona: t.icon),
                          if (n.rispostaAMia)
                            _tag('Risposta per te', _salvia, icona: Icons.check_circle_rounded),
                          if (nuova) _tag('Nuova', _primary),
                        ],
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

  // anteprima del contenuto in base al tipo di messaggio
  Widget _buildAnteprima(_Notifica n, Color colore) {
    if (n.tipo == 'immagine') {
      if (n.fileUrl.isEmpty) return const SizedBox.shrink();
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(
          n.fileUrl,
          height: 120,
          width: double.infinity,
          fit: BoxFit.cover,
          loadingBuilder: (c, w, p) => p == null
              ? w
              : Container(
                  height: 120,
                  color: colore.withValues(alpha: 0.08),
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                ),
          errorBuilder: (c, e, s) => Container(
            height: 60,
            width: double.infinity,
            color: colore.withValues(alpha: 0.08),
            child: Icon(Icons.broken_image_rounded, color: colore),
          ),
        ),
      );
    }

    if (n.tipo == 'file') {
      final String nome = n.fileName.isNotEmpty ? n.fileName : 'File';
      final String dimensione = n.fileSize != null ? _fmtDimensione(n.fileSize!) : '';
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colore.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.insert_drive_file_rounded, color: colore, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nome,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: _textDark),
                  ),
                  if (dimensione.isNotEmpty)
                    Text(dimensione, style: const TextStyle(fontSize: 11.5, color: _textMuted)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // richieste di info e di appunti: testo del messaggio con barra colorata
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: colore, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            n.testo.isNotEmpty ? n.testo : '—',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, color: _textDark, height: 1.3),
          ),
          if (n.tipo == 'appunti' && n.dataLezione != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.event_rounded, size: 14, color: colore),
                const SizedBox(width: 5),
                Text(
                  'Lezione del ${_fmtData(n.dataLezione!)}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: colore),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _tag(String testo, Color colore, {IconData? icona}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icona != null) ...[
            Icon(icona, size: 12, color: colore),
            const SizedBox(width: 4),
          ],
          Text(
            testo,
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: colore),
          ),
        ],
      ),
    );
  }
}