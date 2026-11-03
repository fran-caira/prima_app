import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:prima_app/services/unical_api_service.dart';
import 'package:prima_app/screens/chat_insegnamento_page.dart';

// Pagina per aggiungere o rimuovere insegnamenti dopo la registrazione
class ModificaInsegnamentiPage extends StatefulWidget {
  final String uid;
  //codice del corso di studi (serve per ricavare l'id delle chat condivise)
  final String corsoId;
  final CorsoStudi corso;
  final List<Map<String, dynamic>> insegnamentiAttuali;

  const ModificaInsegnamentiPage({
    super.key,
    required this.uid,
    required this.corsoId,
    required this.corso,
    required this.insegnamentiAttuali,
  });

  @override
  State<ModificaInsegnamentiPage> createState() =>
      _ModificaInsegnamentiPageState();
}

class _ModificaInsegnamentiPageState extends State<ModificaInsegnamentiPage> {
  // Palette coordinata con le altre pagine
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _terracotta = Color(0xFF793F2B);
  static const Color _green = Color(0xFF4B664E); // salvia
  static const Color _blunavy = Color(0xFF102759); // ocra
  static const Color _violet = Color(0xFFA8657A); // rosa antico
  static const Color _bg = Color(0xFFFAF6F0);
  static const Color _danger = Color(0xFFEF4444);
  static const Color _textDark = Color(0xFF3A2F2C);
  static const Color _textMuted = Color(0xFF8C7F76);
  static const Color _hairline = Color(0xFFEDE3D6);
  static const Color _ombra = Color(0xFFB08968);

  // Colori per anno 
  static const List<Color> _coloriAnno = [_terracotta, _blunavy, _green];

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_primary, Color(0xFFB84646), Color(0xFFF99797)],
  );

  static const LinearGradient _buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_primary, Color(0xFFB84646)],
  );

  bool _loading = true;
  bool _saving = false;

  List<Map<String, dynamic>> _tutti = [];
  final Set<String> _selezionati = {};
  final Set<String> _iniziali = {};

  String _query = '';
  int? _annoFiltro; // null = tutti gli anni

  @override
  void initState() {
    super.initState();
    _carica();
  }

  // stessa chiave usata in fase di registrazione
  String _chiave(Map<String, dynamic> i) {
    final cod = (i['codice'] ?? '').toString();
    return cod.isNotEmpty ? cod : (i['nome'] ?? '').toString();
  }

  Color _colorePerAnno(int? anno) {
    if (anno == null || anno < 1) return _terracotta;
    return _coloriAnno[(anno - 1) % _coloriAnno.length];
  }

  Future<void> _carica() async {
    setState(() => _loading = true);

    List<Map<String, dynamic>> lista = [];
    try {
      // uso la versione più recente del corso (stesso codice): l'id usato
      // dall'API cambia a ogni anno accademico
      CorsoStudi corso = widget.corso;
      if (widget.corso.codice.isNotEmpty) {
        final corsi = await UnicalApiService.fetchCorsi();
        for (final c in corsi) {
          if (c.codice == widget.corso.codice) {
            corso = c;
            break;
          }
        }
      }
      lista = await UnicalApiService.fetchInsegnamenti(corso);
    } catch (_) {}

    // aggiungo gli insegnamenti già scelti che non compaiono più nell'elenco
    final chiaviElenco = lista.map(_chiave).toSet();
    final extra = widget.insegnamentiAttuali
        .where((i) => !chiaviElenco.contains(_chiave(i)));
    final tutti = <Map<String, dynamic>>[...lista, ...extra];
    tutti.sort((a, b) {
      final ya = int.tryParse(a['anno']?.toString() ?? '') ?? 99;
      final yb = int.tryParse(b['anno']?.toString() ?? '') ?? 99;
      if (ya != yb) return ya.compareTo(yb);
      return (a['nome'] ?? '').toString().compareTo((b['nome'] ?? '').toString());
    });

    if (!mounted) return;
    setState(() {
      _tutti = tutti;
      _iniziali
        ..clear()
        ..addAll(widget.insegnamentiAttuali.map(_chiave));
      _selezionati
        ..clear()
        ..addAll(_iniziali);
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

  int get _numAggiunti =>
      _selezionati.where((k) => !_iniziali.contains(k)).length;
  int get _numRimossi =>
      _iniziali.where((k) => !_selezionati.contains(k)).length;
  bool get _haModifiche => _numAggiunti > 0 || _numRimossi > 0;

  String _fmtCfu(dynamic cfu) {
    if (cfu is num) {
      return cfu == cfu.roundToDouble() ? '${cfu.toInt()} CFU' : '$cfu CFU';
    }
    return '';
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  Future<bool?> _confermaRimozione(int quanti) {
    return showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEBEE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.delete_outline_rounded,
                    color: _danger, size: 30),
              ),
              const SizedBox(height: 16),
              Text(
                quanti == 1
                    ? 'Rimuovere 1 insegnamento?'
                    : 'Rimuovere $quanti insegnamenti?',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Uscirai anche dalle loro chat condivise.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: _textMuted, height: 1.4),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annulla',
                  style: TextStyle(
                      color: _textMuted, fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _danger,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Rimuovi',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _salva() async {
    final rimossi = widget.insegnamentiAttuali
        .where((i) => !_selezionati.contains(_chiave(i)))
        .toList();

    if (rimossi.isNotEmpty) {
      final conferma = await _confermaRimozione(rimossi.length);
      if (conferma != true) return;
    }

    setState(() => _saving = true);

    try {
      final scelti =
          _tutti.where((i) => _selezionati.contains(_chiave(i))).toList();

      await FirebaseFirestore.instance
          .collection('Utenti')
          .doc(widget.uid)
          .update({'insegnamenti': scelti});

      // esco dalle chat condivise degli insegnamenti rimossi
      for (final i in rimossi) {
        try {
          await FirebaseFirestore.instance
              .collection('ChatInsegnamenti')
              .doc(idChatInsegnamento(widget.corsoId, i))
              .update({
            'membri': FieldValue.arrayRemove([widget.uid]),
          });
        } catch (_) {}
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      _snack('Errore durante il salvataggio: $e');
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text(
          'Modifica insegnamenti',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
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
                color: _primary.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _primary))
            : Column(
                children: [
                  _buildFiltri(),
                  Expanded(child: _buildLista()),
                  _buildBottomBar(),
                ],
              ),
      ),
    );
  }

  // Barra di ricerca + filtro per anno
  Widget _buildFiltri() {
    final anni = _anniDisponibili;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: _hairline),
              boxShadow: [
                BoxShadow(
                  color: _ombra.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(fontSize: 14, color: _textDark),
              decoration: const InputDecoration(
                hintText: 'Cerca insegnamento...',
                hintStyle: TextStyle(color: _textMuted, fontSize: 14),
                prefixIcon: Icon(Icons.search_rounded, color: _primary),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              ),
            ),
          ),
          if (anni.isNotEmpty) ...[
            const SizedBox(height: 12),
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
    );
  }

  Widget _chipAnno(String label, int? anno) {
    final selected = _annoFiltro == anno;
    final Color colore = anno == null ? _primary : _colorePerAnno(anno);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _annoFiltro = anno),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colore : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? colore : colore.withValues(alpha: 0.30),
              width: 1.2,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : colore,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLista() {
    if (_tutti.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Non sono riuscito a caricare gli insegnamenti di questo corso.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _textMuted),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _carica,
                style: TextButton.styleFrom(foregroundColor: _primary),
                child: const Text('Riprova',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      );
    }

    final lista = _filtrati;
    if (lista.isEmpty) {
      return const Center(
        child: Text('Nessun risultato', style: TextStyle(color: _textMuted)),
      );
    }

    final widgets = <Widget>[];
    int? ultimoAnno = -1;
    for (final i in lista) {
      final anno = i['anno'] as int?;
      final colore = _colorePerAnno(anno);
      if (anno != ultimoAnno) {
        ultimoAnno = anno;
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colore.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: 
                    Icon(Icons.school_sharp, size: 16, color: colore),
              ),
              const SizedBox(width: 10),
              Text(
                anno != null ? 'Insegnamenti' : 'Altri insegnamenti',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
            ],
          ),
        ));
      }
      widgets.add(_buildCard(i, colore));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: widgets,
    );
  }

  Widget _buildCard(Map<String, dynamic> i, Color colore) {
    final key = _chiave(i);
    final selected = _selezionati.contains(key);
    final eraSelezionato = _iniziali.contains(key);

    final dettagli = <String>[
      if (_fmtCfu(i['cfu']).isNotEmpty) _fmtCfu(i['cfu']),
      if (i['semestre'] != null) i['semestre'].toString(),
    ].join(' · ');
    final obbligatorio = i['obbligatorio'] == true;

    // etichetta che mostra cosa succederà al salvataggio
    String? stato;
    Color statoColore = _green;
    if (selected && !eraSelezionato) {
      stato = 'Nuovo';
      statoColore = _green;
    } else if (!selected && eraSelezionato) {
      stato = 'Verrà rimosso';
      statoColore = _danger;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          // una tinta chiara e piena del colore dell'anno, non un fondo scuro
          color: selected
              ? Color.alphaBlend(colore.withValues(alpha: 0.10), Colors.white)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? colore.withValues(alpha: 0.55) : _hairline,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (selected ? colore : _ombra).withValues(alpha: 0.10),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => setState(() {
              selected ? _selezionati.remove(key) : _selezionati.add(key);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? colore : Colors.transparent,
                      border: Border.all(
                        color: selected ? colore : const Color(0xFFE0D2C0),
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
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _textDark,
                          ),
                        ),
                        if (dettagli.isNotEmpty ||
                            obbligatorio ||
                            stato != null) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (dettagli.isNotEmpty)
                                Text(
                                  dettagli,
                                  style: const TextStyle(
                                      fontSize: 11.5, color: _textMuted),
                                ),
                              if (obbligatorio)
                                _tag('Obbligatorio', _terracotta),
                              if (stato != null) _tag(stato, statoColore),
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
      ),
    );
  }

  Widget _tag(String testo, Color colore) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        testo,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: colore,
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final bool attivo = _haModifiche && !_saving;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: _ombra.withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // riepilogo delle modifiche in corso
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _haModifiche
                  ? 'Aggiunti: $_numAggiunti  ·  Rimossi: $_numRimossi'
                  : '${_selezionati.length} insegnamenti selezionati',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _textMuted,
              ),
            ),
          ),
          Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              gradient: attivo ? _buttonGradient : null,
              color: attivo ? null : const Color(0xFFE6D9CA),
              borderRadius: BorderRadius.circular(26),
              boxShadow: attivo
                  ? [
                      BoxShadow(
                        color: _primary.withValues(alpha: 0.20),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : [],
            ),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                disabledBackgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26)),
              ),
              onPressed: attivo ? _salva : null,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      'Salva modifiche',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}