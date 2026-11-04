import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/chat_page.dart';
import 'package:prima_app/widgets/avatar_widget.dart';


class _Luogo {
  final String id;
  final String nome;
  final String tipo;
  final IconData icona;
  final LatLng posizione;

  const _Luogo({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.icona,
    required this.posizione,
  });
}

//salvo una lista di luoghi predefiniti, non sono modificabili se non da codice
const List<_Luogo> _luoghi = [
  _Luogo(
    id: 'biblioteca_ateneo',
    nome: 'Biblioteca Area Umanistica "F.E. Fagiani"',
    tipo: 'Biblioteca',
    icona: Icons.local_library_rounded,
    posizione: LatLng(39.36198133359974, 16.22577845912416), 
  ),
  _Luogo(
    id: 'biblioteca_economia',
    nome: 'Biblioteca "E. Tarantelli"',
    tipo: 'Biblioteca',
    icona: Icons.menu_book_rounded,
    posizione: LatLng(39.36181716389396, 16.224923043401418), 
  ),
  _Luogo(
    id: 'bar_cascina',
    nome: 'Bar Cascina',
    tipo: 'Bar',
    icona: Icons.local_cafe_rounded,
    posizione: LatLng(39.36170557835813, 16.225959767016104), 
  ),
  _Luogo(
    id: 'bar_cubo',
    nome: 'Bar Cubo',
    tipo: 'Bar',
    icona: Icons.coffee_rounded,
    posizione: LatLng(39.35783476490328, 16.22580949400322), 
  ),
];

// campi della sessione di studio programmata da un utente
class _Sessione {
  final String id;
  final String uid;
  final String luogoId;
  final DateTime inizio;
  final DateTime fine;
  final bool pubblica;
  final String nome;
  final Map<String, dynamic>? avatar;

  _Sessione({
    required this.id,
    required this.uid,
    required this.luogoId,
    required this.inizio,
    required this.fine,
    required this.pubblica,
    required this.nome,
    required this.avatar,
  });

  factory _Sessione.fromDoc(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return _Sessione(
      id: doc.id,
      uid: d['uid'] ?? '',
      luogoId: d['luogoId'] ?? '',
      inizio: (d['inizio'] as Timestamp).toDate(),
      fine: (d['fine'] as Timestamp).toDate(),
      pubblica: d['visibilita'] == 'pubblica',
      nome: d['nomeUtente'] ?? 'Studente',
      avatar: d['avatar'] as Map<String, dynamic>?,
    );
  }
}

class MappaPage extends StatefulWidget {
  const MappaPage({super.key});

  @override
  State<MappaPage> createState() => _MappaPageState();
}

class _MappaPageState extends State<MappaPage> {
  
  static const Color _paper = Color(0xFFF7F5F0);
  static const Color _ink = Color(0xFF14181F);
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _gold = Color(0xFFB8862B);
  static const Color _muted = Color(0xFF80857E);
  static const Color _hairline = Color(0xFFE4E1D8);

  // centro dell'unical
  static const LatLng _centroCampus = LatLng(39.36361, 16.22639);

  // altezza della barra di navigazione in modo da vedere bene la mappa
  static const double _altezzaNav = 80;

  final User? currentUser = Auth().currentUser;

  // separo le sessioni private dalle pubbliche con due query
  late final Stream<QuerySnapshot> _streamPubbliche;
  late final Stream<QuerySnapshot> _streamMie;


  //inizializzazione
  @override
  void initState() {
    super.initState();
    final Timestamp adesso = Timestamp.now();
    _streamPubbliche = FirebaseFirestore.instance
        .collection('SessioniStudio')
        .where('visibilita', isEqualTo: 'pubblica')
        .where('fine', isGreaterThan: adesso)
        .snapshots();
    if (currentUser != null) {
      _streamMie = FirebaseFirestore.instance
          .collection('SessioniStudio')
          .where('uid', isEqualTo: currentUser!.uid)
          .where('fine', isGreaterThan: adesso)
          .snapshots();
    } else {
      _streamMie = const Stream.empty();
    }
  }

  

  static const List<String> _giorni = ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'];
  static const List<String> _mesi = [
    'gen', 'feb', 'mar', 'apr', 'mag', 'giu', 'lug', 'ago', 'set', 'ott', 'nov', 'dic'
  ];

  //formatto l'ora
  String _fmtOra(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  //formatto il giorno in modo da dare "oggi", "domani" e poi partire con i giorni in numero
  String _fmtGiorno(DateTime d) {
    final DateTime oggi = DateTime.now();
    final DateTime solo = DateTime(d.year, d.month, d.day);
    final DateTime soloOggi = DateTime(oggi.year, oggi.month, oggi.day);
    final int diff = solo.difference(soloOggi).inDays;
    if (diff == 0) return 'Oggi';
    if (diff == 1) return 'Domani';
    return '${_giorni[d.weekday - 1]} ${d.day} ${_mesi[d.month - 1]}';
  }

  _Luogo _luogoById(String id) =>
      _luoghi.firstWhere((l) => l.id == id, orElse: () => _luoghi.first);

  // unisce le due query, toglie i duplicati e le sessioni già finite
  List<_Sessione> _unisci(AsyncSnapshot<QuerySnapshot> a, AsyncSnapshot<QuerySnapshot> b) {
    final Map<String, _Sessione> mappa = {};
    for (final snap in [a, b]) {
      if (snap.hasError) debugPrint('Errore lettura sessioni: ${snap.error}');
      if (!snap.hasData) continue;
      for (final doc in snap.data!.docs) {
        try {
          final s = _Sessione.fromDoc(doc);
          mappa[s.id] = s;
        } catch (_) {
          // documento malformato: lo ignoro
        }
      }
    }
    final DateTime adesso = DateTime.now();
    final lista = mappa.values.where((s) => s.fine.isAfter(adesso)).toList();
    lista.sort((x, y) => x.inizio.compareTo(y.inizio));
    return lista;
  }

  //se l'utente non ha avatar , restituisce un cerchio con l'iniziale
  Widget _buildMonogram(String nome, {double radius = 22}) {
    final String iniziale = nome.isNotEmpty ? nome[0].toUpperCase() : '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: _ink.withValues(alpha: 0.08),
      child: Text(
        iniziale,
        style: TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: radius * 0.8),
      ),
    );
  }

  //uso i colori scelti all'inizio

  Widget _themed(BuildContext context, Widget? child) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: const ColorScheme.light(primary: _primary, onPrimary: Colors.white, onSurface: _ink),
      ),
      child: child!,
    );
  }

  
  @override
  Widget build(BuildContext context) {
    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Utente non autenticato.")),
      );
    }
    //ho due stream per le sessioni private e pubbliche
    return Scaffold(
      backgroundColor: _paper,
      body: StreamBuilder<QuerySnapshot>(
        stream: _streamPubbliche,
        builder: (context, snapPubbliche) {
          return StreamBuilder<QuerySnapshot>(
            stream: _streamMie,
            builder: (context, snapMie) {
              final List<_Sessione> sessioni = _unisci(snapPubbliche, snapMie);
              return _buildMappa(context, sessioni);
            },
          );
        },
      ),
    );
  }

  //costruisco la mappa
  Widget _buildMappa(BuildContext context, List<_Sessione> sessioni) {
    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: _centroCampus,
            initialZoom: 16,
            minZoom: 14,
            maxZoom: 19,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
            ),
          ),
          //uso openStreetMap
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.prima_app',
            ),
            MarkerLayer(
              markers: _luoghi.map((luogo) {
                final delLuogo = sessioni.where((s) => s.luogoId == luogo.id).toList();
                final bool haMia = delLuogo.any((s) => s.uid == currentUser!.uid);
                return Marker(
                  point: luogo.posizione,
                  width: 110,
                  height: 74,
                  child: GestureDetector(
                    onTap: () => _apriLuogo(luogo, delLuogo),
                    child: _buildPin(luogo, delLuogo.length, haMia),
                  ),
                );
              }).toList(),
            ),
          ],
        ),

        //intestazione della pagina
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _hairline),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Mappa'),
                          TextSpan(text: '.', style: TextStyle(color: _primary)),
                        ],
                      ),
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 24,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    
                    const Spacer(),
                    IconButton(
                      tooltip: 'Le mie sessioni',
                      icon: const Icon(Icons.event_note_rounded, color: _ink),
                      onPressed: () => _apriMieSessioni(
                        sessioni.where((s) => s.uid == currentUser!.uid).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // crediti della mappa 
        Positioned(
          left: 12,
          bottom: _altezzaNav + 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 9.5, color: _muted),
            ),
          ),
        ),

        // pulsante per programmare una sessione
        Positioned(
          right: 16,
          bottom: _altezzaNav + 26,
          child: Material(
            color: _primary,
            borderRadius: BorderRadius.circular(30),
            elevation: 4,
            shadowColor: _primary.withValues(alpha: 0.4),
            child: InkWell(
              borderRadius: BorderRadius.circular(30),
              onTap: () => _apriNuovaSessione(),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Programma sessione',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // segnaposto di un luogo
  Widget _buildPin(_Luogo luogo, int conteggio, bool haMia) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  //avrà bordo dorato se c'è una mia sessione, bordeaux se ce ne sono di altri, griga altrimenti
                  color: haMia ? _gold : (conteggio > 0 ? _primary : _hairline),
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(luogo.icona, size: 20, color: _ink),
            ),
            if (conteggio > 0)
              Positioned(
                top: -4,
                right: -6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    '$conteggio',
                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            luogo.nome,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _ink),
          ),
        ),
      ],
    );
  }


  Future<void> _mostraSheet(Widget Function(BuildContext) builder) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: builder,
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        margin: const EdgeInsets.only(top: 10, bottom: 14),
        decoration: BoxDecoration(color: _hairline, borderRadius: BorderRadius.circular(4)),
      ),
    );
  }

  // scheda di un luogo con le sessioni organizzate in quel luogo
  void _apriLuogo(_Luogo luogo, List<_Sessione> sessioni) {
    _mostraSheet((sheetContext) {
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _handle(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _primary.withValues(alpha: 0.10),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(luogo.icona, color: _primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            luogo.nome,
                            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.3),
                          ),
                          Text(luogo.tipo, style: const TextStyle(fontSize: 13, color: _muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _apriNuovaSessione(preselezionato: luogo);
                    },
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Programma qui una sessione'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
                child: Text(
                  'PRESENZE PROGRAMMATE',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    color: _ink.withValues(alpha: 0.7),
                  ),
                ),
              ),
              if (sessioni.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Text(
                    'Nessuno ha ancora programmato una sessione qui.',
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: sessioni.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 20, endIndent: 20, color: _hairline),
                    itemBuilder: (context, i) => _buildSessioneRow(sheetContext, sessioni[i], mostraLuogo: false),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  // le sessioni dell'utente corrente, per poterle cancellare
  void _apriMieSessioni(List<_Sessione> mie) {
    _mostraSheet((sheetContext) {
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _handle(),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Le mie sessioni',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.4),
                ),
              ),
              const SizedBox(height: 10),
              if (mie.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: Text(
                    'Non hai sessioni in programma.',
                    style: TextStyle(color: _muted, fontSize: 14),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: mie.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 20, endIndent: 20, color: _hairline),
                    itemBuilder: (context, i) => _buildSessioneRow(sheetContext, mie[i], mostraLuogo: true),
                  ),
                ),
            ],
          ),
        ),
      );
    });
  }

  //vedo la riga delle sessioni che ho programmato io o che hanno programmato gli altri utenti 
  // e sono pubbliche
  Widget _buildSessioneRow(BuildContext sheetContext, _Sessione s, {required bool mostraLuogo}) {
    final bool mia = s.uid == currentUser!.uid;
    final _Luogo luogo = _luogoById(s.luogoId);

    AvatarConfig? avatarConfig;
    if (s.avatar != null) {
      avatarConfig = AvatarConfig.fromJson(s.avatar!);
    }

    final String quando = '${_fmtGiorno(s.inizio)} · ${_fmtOra(s.inizio)} – ${_fmtOra(s.fine)}';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: SizedBox(
        width: 44,
        height: 44,
        child: avatarConfig != null
            ? AvatarView(config: avatarConfig, size: 44, circular: true)
            : _buildMonogram(s.nome),
      ),
      title: Text(
        mia ? 'Tu' : s.nome,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: _ink),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mostraLuogo)
              Text(
                luogo.nome,
                style: const TextStyle(fontSize: 12.5, color: _ink, fontWeight: FontWeight.w600),
              ),
            Row(
              children: [
                Flexible(
                  child: Text(quando, style: const TextStyle(fontSize: 12.5, color: _muted)),
                ),
                if (mia) ...[
                  const SizedBox(width: 8),
                  Icon(
                    s.pubblica ? Icons.public_rounded : Icons.lock_outline_rounded,
                    size: 13,
                    color: s.pubblica ? _primary : _gold,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    s.pubblica ? 'Pubblica' : 'Privata',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: s.pubblica ? _primary : _gold,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      trailing: mia
          ? IconButton(
              tooltip: 'Elimina sessione',
              icon: const Icon(Icons.delete_outline_rounded, color: _muted),
              onPressed: () async {
                await FirebaseFirestore.instance.collection('SessioniStudio').doc(s.id).delete();
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            )
          : OutlinedButton(
              onPressed: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatPage(
                      receiverId: s.uid,
                      receiverName: s.nome,
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary, width: 1.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: const Text('Scrivi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
            ),
    );
  }

  
  //programmo una nuova sessione
  void _apriNuovaSessione({_Luogo? preselezionato}) {
    _Luogo luogo = preselezionato ?? _luoghi.first;

    // parte di default con giorno e ora attuale
    // se sfora la fascia oraria 8-19 parte dalle 8
    final DateTime adesso = DateTime.now();
    DateTime giorno = DateTime(adesso.year, adesso.month, adesso.day);
    
    int oraIniziale = adesso.hour + 1;
    if (oraIniziale < 8) oraIniziale = 8;
    if (oraIniziale > 18) oraIniziale = 8;

    TimeOfDay inizio = TimeOfDay(hour: oraIniziale, minute: 0);
    TimeOfDay fine = TimeOfDay(hour: (oraIniziale + 2).clamp(8, 19), minute: 0);
    
    bool pubblica = false; // di default solo io la vedo
    bool salvataggio = false;
    String? errore;

    _mostraSheet((sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheet) {
          Widget campo({required IconData icona, required String etichetta, required String valore, required VoidCallback onTap}) {
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icona, size: 14, color: _muted),
                          const SizedBox(width: 6),
                          Text(etichetta, style: const TextStyle(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(valore, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
                    ],
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _handle(),
                  const Text(
                    'Programma una sessione',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: _ink, letterSpacing: -0.4),
                  ),
                  const SizedBox(height: 18),

                  // luogo
                  const Text('Dove', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _muted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _luoghi.map((l) {
                      final bool sel = l.id == luogo.id;
                      return GestureDetector(
                        onTap: () => setSheet(() => luogo = l),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            color: sel ? _primary : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: sel ? _primary : _hairline),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(l.icona, size: 15, color: sel ? Colors.white : _ink),
                              const SizedBox(width: 6),
                              Text(
                                l.nome,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: sel ? Colors.white : _ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // giorno
                  Row(
                    children: [
                      campo(
                        icona: Icons.calendar_today_rounded,
                        etichetta: 'Giorno',
                        valore: _fmtGiorno(giorno),
                        onTap: () async {
                          final DateTime oggi = DateTime.now();
                          final DateTime? scelto = await showDatePicker(
                            context: context,
                            initialDate: giorno,
                            firstDate: DateTime(oggi.year, oggi.month, oggi.day),
                            lastDate: oggi.add(const Duration(days: 60)),
                            builder: _themed,
                          );
                          if (scelto != null) setSheet(() => giorno = scelto);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // orari (limitati tra le 8 e le 19)
                  Row(
                    children: [
                      campo(
                        icona: Icons.schedule_rounded,
                        etichetta: 'Dalle (08:00 - 19:00)',
                        valore: inizio.format(context),
                        onTap: () async {
                          final TimeOfDay? scelto = await showTimePicker(
                            context: context,
                            initialTime: inizio,
                            builder: _themed,
                          );
                          if (scelto != null) {
                            if (scelto.hour < 8 || scelto.hour > 19 || (scelto.hour == 19 && scelto.minute > 0)) {
                              setSheet(() => errore = "L'orario deve essere compreso tra le 08:00 e le 19:00.");
                            } else {
                              setSheet(() {
                                inizio = scelto;
                                errore = null;
                              });
                            }
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                      campo(
                        icona: Icons.schedule_rounded,
                        etichetta: 'Alle (08:00 - 19:00)',
                        valore: fine.format(context),
                        onTap: () async {
                          final TimeOfDay? scelto = await showTimePicker(
                            context: context,
                            initialTime: fine,
                            builder: _themed,
                          );
                          if (scelto != null) {
                            if (scelto.hour < 8 || scelto.hour > 19 || (scelto.hour == 19 && scelto.minute > 0)) {
                              setSheet(() => errore = "L'orario deve essere compreso tra le 08:00 e le 19:00.");
                            } else {
                              setSheet(() {
                                fine = scelto;
                                errore = null;
                              });
                            }
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // visibilità
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _hairline),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          pubblica ? Icons.public_rounded : Icons.lock_outline_rounded,
                          color: pubblica ? _primary : _gold,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pubblica ? 'Visibile agli altri utenti' : 'Solo io la vedo',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: _ink),
                              ),
                              Text(
                                pubblica
                                    ? 'Gli altri potranno vedere che hai una sessione di studio in programma qui e potranno scriverti.'
                                    : 'Resta nel tuo calendario, nessun altro la vede.',
                                style: const TextStyle(fontSize: 12, color: _muted, height: 1.3),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: pubblica,
                          activeThumbColor: _primary,
                          onChanged: (v) => setSheet(() => pubblica = v),
                        ),
                      ],
                    ),
                  ),

                  if (errore != null) ...[
                    const SizedBox(height: 12),
                    Text(errore!, style: const TextStyle(color: Color(0xFFB3261E), fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: salvataggio
                          ? null
                          : () async {
                              final DateTime dInizio = DateTime(giorno.year, giorno.month, giorno.day, inizio.hour, inizio.minute);
                              final DateTime dFine = DateTime(giorno.year, giorno.month, giorno.day, fine.hour, fine.minute);

                              if (inizio.hour < 8 || fine.hour > 19 || (fine.hour == 19 && fine.minute > 0)) {
                                setSheet(() => errore = "Le sessioni possono essere programmate solo tra le 08:00 e le 19:00.");
                                return;
                              }
                              if (!dFine.isAfter(dInizio)) {
                                setSheet(() => errore = "L'orario di fine deve essere dopo quello di inizio.");
                                return;
                              }
                              if (!dFine.isAfter(DateTime.now())) {
                                setSheet(() => errore = 'Questa fascia oraria è già passata.');
                                return;
                              }

                              setSheet(() {
                                errore = null;
                                salvataggio = true;
                              });

                              final bool ok = await _salvaSessione(
                                luogo: luogo,
                                inizio: dInizio,
                                fine: dFine,
                                pubblica: pubblica,
                              );

                              if (ok) {
                                if (sheetContext.mounted) Navigator.pop(sheetContext);
                              } else {
                                setSheet(() {
                                  salvataggio = false;
                                  errore = 'Non sono riuscito a salvare la sessione. Riprova.';
                                });
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: _primary.withValues(alpha: 0.5),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
                      child: salvataggio
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                            )
                          : const Text('Salva sessione'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    });
  }

  // salva la sessione su Firestore; restituisce true se è andata a buon fine
  Future<bool> _salvaSessione({
    required _Luogo luogo,
    required DateTime inizio,
    required DateTime fine,
    required bool pubblica,
  }) async {
    try {
      final userDoc = await FirebaseFirestore.instance.collection('Utenti').doc(currentUser!.uid).get();
      final Map<String, dynamic> userData = userDoc.data() ?? {};

      await FirebaseFirestore.instance.collection('SessioniStudio').add({
        'uid': currentUser!.uid,
        'luogoId': luogo.id,
        'inizio': Timestamp.fromDate(inizio),
        'fine': Timestamp.fromDate(fine),
        'visibilita': pubblica ? 'pubblica' : 'privata',
        'nomeUtente': userData['nomeUtente'] ?? 'Studente',
        if (userData['avatar'] != null) 'avatar': userData['avatar'],
        'creataIl': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      debugPrint('Errore salvataggio sessione: $e');
      return false;
    }
  }
}