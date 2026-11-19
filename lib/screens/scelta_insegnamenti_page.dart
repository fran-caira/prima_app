import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/widgets/custom_bottom_nav.dart';
import 'package:prima_app/services/unical_api_service.dart';


// Permette allo studente di filtrare, cercare e selezionare gli insegnamenti del proprio corso,
// preselezionando in automatico quelli obbligatori dell'anno di corso scelto, per poi completare
// la registrazione su Firebase.
class SceltaInsegnamentiPage extends StatefulWidget {

  final String email;
  final String password;
  final String nomeUtente;
  final Map<String, dynamic>? avatar;
  final CorsoStudi corso;
  final String annoCorso; // es. "2° Anno"
  final Future<List<Map<String, dynamic>>> insegnamentiFuture;

  const SceltaInsegnamentiPage({
    super.key,
    required this.email,
    required this.password,
    required this.nomeUtente,
    this.avatar,
    required this.corso,
    required this.annoCorso,
    required this.insegnamentiFuture,
  });

  @override
  State<SceltaInsegnamentiPage> createState() => _SceltaInsegnamentiPageState();

}

class _SceltaInsegnamentiPageState extends State<SceltaInsegnamentiPage> {
  static const _primary = Color(0xFF7A2E3A);
  static const _secondary=Color(0xFF7A2E50);
  static const _fondoLilla = Color.fromARGB(255, 249, 251, 253);
  static const _fondoCampo = Color(0xFFFAF8F6);
  static const _accentoBadge = Color(0xFFDFE6EF); 
  static const _testoBadge = Color(0xFF3A0913);   
  static const _textDark = Color(0xFF2D3748);

  bool _loading = true;
  bool _saving = false;

  List<Map<String, dynamic>> _tutti = [];
  final Set<String> _selezionati = {};

  String _query = '';
  int? _annoFiltro; // null = tutti gli anni
  int? _annoUtente;

  @override
  void initState() {
    super.initState();
    _annoUtente = int.tryParse(
      RegExp(r'\d').firstMatch(widget.annoCorso)?.group(0) ?? '',
    );
    _carica();
  }

  String _chiave(Map<String, dynamic> i) {
    final cod = (i['codice'] ?? '').toString();
    return cod.isNotEmpty ? cod : (i['nome'] ?? '').toString();
  }

  Future<void> _carica() async {
    setState(() => _loading = true);

    List<Map<String, dynamic>> lista = [];
    try {
      lista = await widget.insegnamentiFuture;
    } catch (_) {}

    // Preselezione: obbligatori dell'anno dell'utente (modificabile)
    final pre = <String>{};
    if (_annoUtente != null) {
      for (final i in lista) {
        if (i['anno'] == _annoUtente && i['obbligatorio'] == true) {
          pre.add(_chiave(i));
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _tutti = lista;
      _selezionati
        ..clear()
        ..addAll(pre);
      _annoFiltro = lista.any((i) => i['anno'] == _annoUtente) ? _annoUtente : null;
      _loading = false;
    });
  }

  List<int> get _anniDisponibili {
    final s = <int>{};
    for (final i in _tutti) {
      final a = i['anno'];
      if (a is int) s.add(a);
    }
    return s.toList()..sort();
  }

  List<Map<String, dynamic>> get _filtrati {
    final q = _query.trim().toLowerCase();
    return _tutti.where((i) {
      if (_annoFiltro != null && i['anno'] != _annoFiltro) return false;
      if (q.isNotEmpty &&
          !(i['nome'] ?? '').toString().toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Converte il valore numerico dei CFU in una stringa leggibile (es. "6 CFU").
  String _fmtCfu(dynamic cfu) {
    if (cfu is num) {
      return cfu == cfu.roundToDouble() ? '${cfu.toInt()} CFU' : '$cfu CFU';
    }
    return '';
  }

  /// Mostra un messaggio di errore rapido in basso allo schermo.
  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  /// Crea l'account utente su Firebase Auth e salva tutte le informazioni del profilo,
  /// incluse le scelte accademiche e gli insegnamenti selezionati, all'interno di Cloud Firestore.
  // [MEMO - COMPLETAMENTO REGISTRAZIONE CON VERIFICA EMAIL UNICAL]:
// Verifica che l'email sia quella istituzionale, crea l'account, invia il link di verifica
// alla webmail Outlook dello studente e salva i dati su Firestore.
Future<void> _completaRegistrazione() async {
  // 1. Controllo preliminare sul dominio dell'email universitaria
  if (!widget.email.toLowerCase().endsWith('@studenti.unical.it')) {
    _snack('Devi utilizzare l\'email istituzionale dell\'università (@studenti.unical.it)');
    return;
  }

  setState(() => _saving = true);

  try {
    final scelti =
        _tutti.where((i) => _selezionati.contains(_chiave(i))).toList();

    // 2. Creazione dell'utente su Firebase Auth
    await Auth().createUserWithEmailAndPassword(
      email: widget.email,
      password: widget.password,
    );

    final User? user = Auth().currentUser;
    if (user == null) throw Exception('Utente non creato');

    // 3. Invio dell'email di verifica (arriverà su Outlook)
    await user.sendEmailVerification();

    // 4. Salvataggio dei dati anagrafici e accademici su Firestore
    await FirebaseFirestore.instance.collection('Utenti').doc(user.uid).set({
      'nomeUtente': widget.nomeUtente,
      'email': widget.email,
      'dipartimento': widget.corso.dipartimentoNome,
      'dipartimentoId': widget.corso.dipartimentoId,
      'corsoStudi': widget.corso.nome,
      'corsoStudiCod': widget.corso.codice,
      'cdsId': widget.corso.cdsId,
      'tipoCorso': widget.corso.tipo,
      'annoCorso': widget.annoCorso,
      'insegnamenti': scelti,
      'avatar': widget.avatar,
      'hasCompletedSetup': true,
      'createdAt': Timestamp.now(),
    });

    if (!mounted) return;

    // 5. Mostriamo un avviso chiaro per ricordare allo studente di controllare Outlook
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        title: const Text(
          'Controlla la tua posta Outlook',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        content: const Text(
          'Ti abbiamo inviato un link di verifica all\'indirizzo della tua email universitaria. '
          'Aprila su Outlook e clicca sul link per confermare il tuo account!',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
            onPressed: () {
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const CustomBottomNav()),
                (route) => false,
              );
            },
            child: const Text('Ho capito, procedi', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  } catch (e) {
    _snack('Errore durante la registrazione: $e');
    if (mounted) setState(() => _saving = false);
  }
}

  /// Struttura la pagina gestendo lo stato di caricamento e componendo l'header di ricerca,
  /// la lista degli insegnamenti filtrati e la barra inferiore di conferma.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text(
          'Insegnamenti',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: _primary,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : Column(
                children: [
                  _buildHeader(),
                  Expanded(child: _buildLista()),
                  _buildBottomBar(),
                ],
              ),
      ),
    );
  }

  /// Costruisce la testata colorata con cerchi decorativi, campo di ricerca 
  /// e la barra orizzontale dei chip per filtrare gli insegnamenti per anno.
  Widget _buildHeader() {
    final anni = _anniDisponibili;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
      child: Container(
        width: double.infinity,
        color: _primary,
        child: Stack(
          children: [
            Positioned(
              top: -50,
              right: -30,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              bottom: -60,
              left: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.corso.nome,
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.3),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Seleziona gli insegnamenti a cui vuoi partecipare',
                    style: TextStyle(
                        fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: const TextStyle(fontSize: 14, color: _textDark),
                    decoration: InputDecoration(
                      hintText: 'Cerca insegnamento...',
                      hintStyle:
                          TextStyle(color: Colors.grey.shade400, fontSize: 14),
                      prefixIcon:
                          const Icon(Icons.search, color: _secondary),
                      filled: true,
                      fillColor: _fondoCampo,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(color: Colors.grey.shade200, width: 1),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: BorderSide(color: Colors.grey.shade200, width: 1),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(26),
                        borderSide: const BorderSide(color: _secondary, width: 1.5),
                      ),
                    ),
                  ),
                  if (anni.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _chipAnno('Tutti', null),
                          ...anni.map((a) => _chipAnno('$a° Anno', a)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Genera un singolo chip di selezione rapida per filtrare i corsi in base all'anno accademico.
  Widget _chipAnno(String label, int? anno) {
    final selected = _annoFiltro == anno;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _annoFiltro = anno),
        selectedColor: const Color(0xFF174175),
        backgroundColor: selected ? const Color(0xFFEFF6FF) : Colors.white.withValues(alpha: 0.22),
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: selected ? const Color(0xFFEFF6FF) : _primary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide.none,
        showCheckmark: false,
      ),
    );
  }

  /// Costruisce la lista scorrevole suddividendo gli insegnamenti per anno di corso con le proprie intestazioni.
  Widget _buildLista() {
    if (_tutti.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Non sono riuscito a caricare gli insegnamenti di questo corso.\n'
                'Puoi completare la registrazione e aggiungerli più tardi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textDark),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _carica,
                style: TextButton.styleFrom(foregroundColor: _primary),
                child: const Text('Riprova'),
              ),
            ],
          ),
        ),
      );
    }

    final lista = _filtrati;
    if (lista.isEmpty) {
      return Center(
        child: Text('Nessun risultato',
            style: TextStyle(color: Colors.grey.shade500)),
      );
    }

    final widgets = <Widget>[];
    int? ultimoAnno = -1;
    for (final i in lista) {
      final anno = i['anno'] as int?;
      if (anno != ultimoAnno) {
        ultimoAnno = anno;
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  color: _primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                anno != null ? '$anno° Anno' : 'Altri insegnamenti',
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.bold, color: _primary),
              ),
            ],
          ),
        ));
      }
      widgets.add(_buildCard(i));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      children: widgets,
    );
  }

  /// Disegna la card interattiva per ciascun insegnamento, mostrando lo stato di selezione (checkbox circolare),
  /// i CFU, il semestre e l'eventuale badge "Obbligatorio".
  Widget _buildCard(Map<String, dynamic> i) {
    final key = _chiave(i);
    final selected = _selezionati.contains(key);

    final dettagli = <String>[
      if (_fmtCfu(i['cfu']).isNotEmpty) _fmtCfu(i['cfu']),
      if (i['semestre'] != null) i['semestre'].toString(),
    ].join(' · ');
    final obbligatorio = i['obbligatorio'] == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? _fondoLilla : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(() {
            selected ? _selezionati.remove(key) : _selezionati.add(key);
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? _secondary : Colors.grey.shade200,
                width: 1.2,
              ),
              boxShadow: selected
                  ? []
                  : [
                      BoxShadow(
                        color: _primary.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? _primary : Colors.transparent,
                    border: Border.all(
                      color: selected ? _primary : Colors.grey.shade300,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (i['nome'] ?? '').toString(),
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: _textDark),
                      ),
                      if (dettagli.isNotEmpty || obbligatorio) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (dettagli.isNotEmpty)
                              Text(
                                dettagli,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade500),
                              ),
                            if (obbligatorio)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _accentoBadge,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                
                              ),
                          ],
                        ),
                      ],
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

  /// Mostra il pulsante principale per completare la registrazione e il badge con il conteggio degli insegnamenti selezionati.
  Widget _buildBottomBar() {
    final n = _selezionati.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            disabledBackgroundColor: _primary.withValues(alpha: 0.6),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(26)),
            elevation: 0,
          ),
          onPressed: _saving ? null : _completaRegistrazione,
          child: _saving
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Completa registrazione',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.3),
                    ),
                    if (n > 0) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$n',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: _primary),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}